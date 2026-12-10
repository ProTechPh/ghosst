import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart' show monoStyle;
import '../services/apk_download.dart';
import '../services/distribution.dart';
import '../services/download_service.dart';
import '../services/mediafire.dart';
import '../social_shell.dart';
import '../theme.dart';
import 'package:cached_network_image/cached_network_image.dart'
    hide DownloadProgress;

enum _State { idle, running, done, failed }

/// In-app download manager for store purchases.
///
/// Resolves the MediaFire link, streams the file with a live progress bar,
/// then offers **Install** (APK) / **Open** (other files). No share/URL
/// export — the raw link never leaves this screen. A secondary button is
/// always on screen to hand the share page to the browser instead.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({
    super.key,
    required this.url,
    required this.title,
    this.kind = 'file',
    this.version = '',
    this.fileSize = '',
    this.preferredName = '',
    this.imageUrl = '',
    this.youtubeUrl = '',
    this.sha256,
  });

  /// MediaFire share page (or a direct link).
  final String url;
  final String title;

  /// Product cover art (same file the store / details screens show).
  final String imageUrl;

  /// `'apk'` | `'file'`.
  final String kind;

  final String version;
  final String fileSize;
  final String preferredName;

  /// Product's YouTube tutorial (optional) — offers a "Watch tutorial"
  /// button on the downloaded state so buyers can learn the app after install.
  final String youtubeUrl;

  /// Expected lowercase hex SHA-256 of the file. Null for legacy MediaFire
  /// links — those downloads stay unverified (today's behaviour).
  final String? sha256;

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  _State _state = _State.idle;
  DownloadProgress? _progress;
  DownloadTask? _task;

  /// 1-second repaint so the speed counter keeps moving between chunks.
  Timer? _uiTick;
  Timer? _publicDownloadPoll;
  int _publicDownloadId = 0;
  bool _checkingPublicDownload = false;
  int _publicLastReceived = 0;
  DateTime _publicLastTick = DateTime.now();
  File? _file;
  String _savedName = '';
  int _savedBytes = 0;
  String _error = '';

  bool get _isApk => widget.kind == 'apk';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _task?.cancel();
    _uiTick?.cancel();
    _publicDownloadPoll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    // A retry must not stack another repaint timer on the old one.
    _uiTick?.cancel();
    _uiTick = null;
    if (_isApk && Distribution.isPlay) {
      await _startPublicApkDownload();
      return;
    }
    setState(() {
      _state = _State.running;
      _error = '';
      _progress = null;
      _file = null;
      _savedName = '';
      _savedBytes = 0;
    });
    final name = widget.preferredName.trim().isEmpty
        ? null
        : widget.preferredName.trim();

    _task = DownloadService.start(
      pageUrl: widget.url,
      preferredName: name,
      sha256: widget.sha256,
      onProgress: (p) {
        if (!mounted) return;
        setState(() => _progress = p);
      },
      onDone: (file) {
        if (!mounted) return;
        setState(() {
          _file = file;
          _state = _State.done;
        });
      },
      onError: (e) {
        if (!mounted) return;
        final cancelled =
            e is DownloadException && e.message.toLowerCase() == 'cancelled';
        setState(() {
          if (cancelled) {
            _state = _State.idle;
            _progress = null;
          } else {
            _state = _State.failed;
            _error = e is MediaFireException || e is DownloadException
                ? e.toString()
                : 'Download failed: $e';
          }
        });
      },
    );

    // Cheap UI tick so the speed counter keeps moving between chunks.
    if (!mounted) return;
    _uiTick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _state != _State.running) {
        t.cancel();
        return;
      }
      setState(() {});
    });
  }

  /// Play builds may download APK products, but never invoke Android's package
  /// installer. DownloadManager owns the transfer and saves it to the public
  /// Downloads folder for the user to install later from Files/My Files.
  ///
  /// shortcut: Android's DownloadManager bytes never pass through the app, so
  /// [DownloadScreen.sha256] cannot be checked on this path; verify in-app
  /// before relying on the digest for Play builds.
  Future<void> _startPublicApkDownload() async {
    _publicDownloadPoll?.cancel();
    final rawName = widget.preferredName.trim().isEmpty
        ? '${widget.title}.apk'
        : widget.preferredName.trim();
    final safeName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    setState(() {
      _state = _State.running;
      _error = '';
      _progress = null;
      _file = null;
      _savedName = safeName;
      _savedBytes = 0;
      _publicLastReceived = 0;
      _publicLastTick = DateTime.now();
    });
    try {
      final direct = await MediaFire.resolveDirectUrl(widget.url);
      _publicDownloadId = await OfficialApk.start(url: direct, name: safeName);
      if (!mounted) return;
      _publicDownloadPoll = Timer.periodic(
        const Duration(milliseconds: 400),
        (_) => _checkPublicApkDownload(),
      );
      await _checkPublicApkDownload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _State.failed;
        _error = e.toString();
      });
    }
  }

  Future<void> _checkPublicApkDownload() async {
    if (_publicDownloadId == 0 || _checkingPublicDownload) return;
    _checkingPublicDownload = true;
    try {
      final status = await OfficialApk.status(_publicDownloadId);
      if (!mounted) return;
      final now = DateTime.now();
      final elapsed = now.difference(_publicLastTick).inMilliseconds;
      final delta = status.received - _publicLastReceived;
      final speed = elapsed > 0 && delta > 0 ? (delta * 1000) ~/ elapsed : 0;
      _publicLastReceived = status.received;
      _publicLastTick = now;
      if (status.done) {
        _publicDownloadPoll?.cancel();
        setState(() {
          _savedBytes = status.received;
          _progress = DownloadProgress(
            received: status.received,
            total: status.total > 0 ? status.total : status.received,
            speed: 0,
            label: _savedName,
          );
          _state = _State.done;
        });
      } else if (status.failed) {
        _publicDownloadPoll?.cancel();
        setState(() {
          _state = _State.failed;
          _error = status.message.isEmpty
              ? 'Download failed. Please try again.'
              : status.message;
        });
      } else {
        setState(() {
          _progress = DownloadProgress(
            received: status.received,
            total: status.total,
            speed: speed,
            label: _savedName,
          );
        });
      }
    } catch (e) {
      _publicDownloadPoll?.cancel();
      if (!mounted) return;
      setState(() {
        _state = _State.failed;
        _error = e.toString();
      });
    } finally {
      _checkingPublicDownload = false;
    }
  }

  void _cancel() {
    _task?.cancel();
    _publicDownloadPoll?.cancel();
    if (_publicDownloadId != 0) {
      unawaited(OfficialApk.cancel(_publicDownloadId));
      _publicDownloadId = 0;
    }
    setState(() => _state = _State.idle);
  }

  /// Last-resort escape hatch when the in-app transfer fails: open the
  /// product's share page in the browser so the buyer isn't stuck. Same
  /// pattern as the installer fallback in `tamper_screen.dart`.
  Future<void> _openMediaFire() async {
    final opened = await launchUrl(
      Uri.parse(widget.url),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the link in a browser.')),
    );
  }

  Future<void> _openFile() async {
    final f = _file;
    if (f == null) return;
    try {
      final type = _isApk ? 'application/vnd.android.package-archive' : null;
      final r = await OpenFilex.open(f.path, type: type);
      if (r.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open: ${r.message}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _progress;
    final pct = p?.fraction;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: SocialAppBar(title: _isApk ? 'Install app' : 'Download file'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          32,
        ),
        children: [
          // ---- product header ------------------------------------------
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                _cover(),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _MetaPill(
                            icon: _isApk
                                ? Icons.android_rounded
                                : Icons.insert_drive_file_outlined,
                            label: _isApk ? 'APK' : 'FILE',
                            color: AppColors.primary,
                          ),
                          if (widget.version.isNotEmpty)
                            _MetaPill(
                              icon: Icons.tag_rounded,
                              label: widget.version,
                              color: AppColors.textDim,
                            ),
                          if (widget.fileSize.isNotEmpty)
                            _MetaPill(
                              icon: Icons.data_usage_rounded,
                              label: widget.fileSize,
                              color: AppColors.gold,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ---- progress / result ---------------------------------------
          if (_state == _State.idle) _idleView(),
          if (_state == _State.running) _progressView(p, pct),
          if (_state == _State.done) _doneView(),
          if (_state == _State.failed) _failedView(),

          // ---- browser fallback, available in every state --------------
          const SizedBox(height: 10),
          _browserFallback(),

          // ---- why a download still fails (carrier/DNS, not the app) ---
          if (_state == _State.failed) ...[
            const SizedBox(height: 14),
            const Text(
              'Still not working? Turn off VPN or Private DNS, then try '
              'again — or switch to mobile data.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textDim,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Escape hatch for a transfer that never starts or dies mid-way: hand the
  /// product's share page to the browser. Always visible so the buyer has a
  /// second path before anything fails. Same pattern as the installer
  /// fallback in `tamper_screen.dart`.
  Widget _browserFallback() => SizedBox(
    height: 46,
    child: OutlinedButton.icon(
      onPressed: _openMediaFire,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
      icon: const Icon(Icons.open_in_browser_rounded, size: 18),
      label: Text(
        MediaFire.needsResolve(widget.url)
            ? 'Download from MediaFire'
            : 'Open download link in browser',
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
    ),
  );

  // ---- states ----------------------------------------------------------

  /// Product cover — the same art shown on the store card and the details
  /// screen. Falls back to the gradient icon when the product has no image
  /// or the file fails to load.
  Widget _cover() {
    final url = widget.imageUrl.trim();
    if (url.isEmpty) return _coverFallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: Semantics(
        label: widget.title,
        image: true,
        child: CachedNetworkImage(
          imageUrl: url,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          // 52px slot at 2x.
          memCacheWidth: 104,
          memCacheHeight: 104,
          errorWidget: (_, _, _) => _coverFallback(),
        ),
      ),
    );
  }

  Widget _coverFallback() => Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(
      color: AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(AppRadius.input),
    ),
    child: Icon(
      _isApk ? Icons.android_rounded : Icons.download_rounded,
      color: AppColors.cyan,
      size: 26,
    ),
  );

  Widget _idleView() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Download paused.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textDim, fontSize: 14),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _start,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              icon: const Icon(CupertinoIcons.download_circle, size: 18),
              label: const Text(
                'Start download',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressView(DownloadProgress? p, double? pct) {
    final total = p?.total ?? 0;
    final received = p?.received ?? 0;
    final resolving = p == null || (received == 0 && total == 0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                resolving ? 'RESOLVING LINK' : 'DOWNLOADING',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.textDim,
                ),
              ),
              if (!resolving && pct != null)
                Text(
                  '${(pct * 100).toStringAsFixed(0)}%',
                  style: monoStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: AppColors.surfaceHigh,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 16),
          if (!resolving)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_fmt(received)}${total > 0 ? ' / ${_fmt(total)}' : ''}',
                  style: monoStyle(fontSize: 13, color: AppColors.textDim),
                ),
                Text(
                  p.speed > 0 ? '${_fmt(p.speed)}/s' : '—',
                  style: monoStyle(fontSize: 13, color: AppColors.text),
                ),
              ],
            )
          else
            Text(
              p?.label ?? '',
              style: const TextStyle(color: AppColors.textDim, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 20),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _cancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.text,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              icon: const Icon(CupertinoIcons.xmark_circle, size: 18),
              label: const Text(
                'Cancel',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Opens the product's tutorial on YouTube (external app) — the download
  /// screen stays put so the user can come back and install afterwards.
  Future<void> _openTutorial() async {
    final url = widget.youtubeUrl.trim();
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // Never block the screen on a missing browser / YouTube app.
    }
  }

  Widget _doneView() {
    final manualApkInstall = _isApk && Distribution.isPlay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.green,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'DOWNLOADED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _file?.path.split(Platform.pathSeparator).last ?? _savedName,
                style: monoStyle(fontSize: 13.5, color: AppColors.text),
              ),
              const SizedBox(height: 6),
              Text(
                _file != null
                    ? _fmt(_file!.lengthSync())
                    : (_savedBytes > 0 ? _fmt(_savedBytes) : ''),
                style: monoStyle(fontSize: 12.5, color: AppColors.textDim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (manualApkInstall)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              'Saved to Downloads. Open Files or My Files, select the APK, '
              'then follow Android’s installation steps.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textDim,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          )
        else
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _openFile,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              icon: Icon(
                _isApk ? Icons.android_rounded : Icons.open_in_new_rounded,
                size: 18,
              ),
              label: Text(
                _isApk ? 'Install' : 'Open file',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            onPressed: _start,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            icon: const Icon(CupertinoIcons.arrow_clockwise, size: 17),
            label: const Text(
              'Download',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (widget.youtubeUrl.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _openTutorial,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.text,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
              label: const Text(
                'Watch tutorial',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Center(
          child: Text(
            manualApkInstall
                ? 'SAVED TO DEVICE DOWNLOADS · INSTALL MANUALLY'
                : 'SAVED TO APP DOWNLOADS · FIND IT ANY TIME IN MY KEYS',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppColors.textDim,
            ),
          ),
        ),
      ],
    );
  }

  Widget _failedView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.red,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'DOWNLOAD FAILED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.red,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _error,
                style: const TextStyle(
                  color: AppColors.red,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _start,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            icon: const Icon(CupertinoIcons.arrow_clockwise, size: 18),
            label: const Text(
              'Try again',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  static String _fmt(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    final s = v >= 100 || i == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '$s ${units[i]}';
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

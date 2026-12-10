import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_dialogs.dart';
import '../premium.dart';
import '../services/worker_backend.dart';
import '../services/distribution.dart';
import '../social_shell.dart';
import '../theme.dart';
import 'download_screen.dart';

class MyKeysScreen extends StatefulWidget {
  const MyKeysScreen({super.key, this.active = true, this.onGoToStore});

  /// Whether this tab is the currently visible one (see didUpdateWidget).
  final bool active;

  /// Optional jump to the Store tab, used by the empty state.
  final VoidCallback? onGoToStore;

  @override
  State<MyKeysScreen> createState() => _MyKeysScreenState();
}

class _MyKeysScreenState extends State<MyKeysScreen> {
  List<Claim> claims = [];
  bool loading = true;
  String error = '';

  /// productId -> cover image URL. Best-effort: rows keep their gradient
  /// tile whenever art is missing (deleted product, no image, offline).
  Map<String, String> productArt = {};

  /// productId -> YouTube tutorial URL (optional), same best-effort rules.
  Map<String, String> productYt = {};

  /// First-load flag: first activation must show skeleton/error, later
  /// activations just refresh silently. Combines with the active-gate below
  /// so opening the app does not fire claims+art fetches for a hidden tab.
  bool _hasLoaded = false;
  String _tab = 'All';
  String _query = '';
  final Set<String> _revealed = {};
  String? _copiedId;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // IndexedStack mounts every tab at once — loading here spends network
    // (claims + one product request per unique id) on tabs the user may
    // never open. Load only when this tab is the visible one.
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant MyKeysScreen old) {
    super.didUpdateWidget(old);
    // IndexedStack keeps this tab's data forever — re-read whenever the tab
    // becomes visible again, so a key claimed after sign-in shows up.
    if (widget.active && !old.active) _load(silent: _hasLoaded);
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        loading = true;
        error = '';
      });
    }
    try {
      final allClaims = await Backend.myClaims();
      final c = !Distribution.showsDownloadStore
          ? allClaims.where((claim) => !claim.isDownload).toList()
          : allClaims;

      // Cover art per product — cosmetic, never blocks the list.
      final art = <String, String>{};
      final ytMap = <String, String>{};
      try {
        final ids = c.map((x) => x.productId).toSet().toList();
        final prods = await Future.wait(
          ids.map((id) => Backend.product(id).catchError((_) => null)),
        );
        for (var i = 0; i < ids.length; i++) {
          final p = prods[i];
          if (p == null) continue;
          final url = Backend.productThumbUrl(p.imageIds);
          if (url.isNotEmpty) art[ids[i]] = url;
          final yt = p.youtubeUrl.trim();
          if (yt.isNotEmpty) ytMap[ids[i]] = yt;
        }
      } catch (_) {
        // Art is cosmetic — keep the list without it.
      }

      if (!mounted) return;
      _hasLoaded = true;
      setState(() {
        claims = c;
        productArt = art;
        productYt = ytMap;
        loading = false;
      });
    } catch (e) {
      // A silent refresh failure keeps showing the last good list.
      if (silent || !mounted) return;
      setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  /// Downloads kept for a purchase — the MediaFire link was stored on the
  /// `claims` doc (readable by its owner only).
  Future<void> _openDownload(Claim c) async {
    if (c.downloadUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Download link unavailable — contact support'),
        ),
      );
      return;
    }
    final isApk = c.keyText == 'apk';
    // Recover the cover art so the download screen matches the details page.
    var thumb = productArt[c.productId] ?? '';
    var yt = productYt[c.productId] ?? '';
    if (thumb.isEmpty || yt.isEmpty) {
      try {
        final prod = await Backend.product(c.productId);
        if (thumb.isEmpty) {
          thumb = Backend.productThumbUrl(prod?.imageIds ?? const []);
        }
        if (yt.isEmpty) yt = prod?.youtubeUrl.trim() ?? '';
      } catch (_) {
        // Art is cosmetic — never block a download on it.
      }
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DownloadScreen(
          url: c.downloadUrl,
          title: c.productName,
          kind: isApk ? 'apk' : 'file',
          preferredName: isApk ? '${c.productName}.apk' : '',
          imageUrl: thumb,
          youtubeUrl: yt,
          sha256: c.sha256,
        ),
      ),
    );
    if (mounted) _load();
  }

  void _copyKey(Claim c) {
    if (c.keyText.isEmpty) return;
    HapticFeedback.lightImpact().ignore();
    Clipboard.setData(ClipboardData(text: c.keyText));
    showAppToast(context, 'Key copied');
  }

  void _showKey(Claim c) {
    showAppStatusDialog(
      context: context,
      kind: AppDialogKind.success,
      title: c.productName.isEmpty ? 'Your key' : c.productName,
      message:
          '${_date(c.createdAt)} · ${c.cost} coins'
          '${c.duration.isEmpty ? '' : ' · ${c.duration}'}',
      codeLabel: 'Your License Key',
      codeValue: c.keyText,
      primaryLabel: 'Copy Key',
      secondaryLabel: 'Done',
      onPrimary: () {
        Clipboard.setData(ClipboardData(text: c.keyText));
        showAppToast(context, 'Key copied');
      },
    );
  }

  /// 48px cover — product art when we have it, gradient tile otherwise.
  /// APP / KEY category tag so the list reads like a purchase history.
  Widget _catBadge(Claim c) {
    final color = c.isDownload ? AppColors.primary : AppColors.cyan;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Text(
        c.isDownload ? 'APP' : 'KEY',
        style: AppText.label.copyWith(
          fontSize: 9.5,
          letterSpacing: 1.4,
          color: color,
        ),
      ),
    );
  }

  Widget _scaffold(Widget body) => Scaffold(
    backgroundColor: AppColors.bg,
    appBar: const SocialAppBar(title: 'My Vault'),
    body: body,
  );

  List<Claim> get _filteredClaims {
    final q = _query.trim().toLowerCase();
    return claims.where((c) {
      if (_tab == 'Keys' && c.isDownload) return false;
      if (_tab == 'APKs' && !c.isDownload) return false;
      if (q.isNotEmpty &&
          !c.productName.toLowerCase().contains(q) &&
          !c.keyText.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return _scaffold(_skeleton());
    if (error.isNotEmpty) {
      return _scaffold(
        EmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Could not load purchases',
          message: error,
          action: NeonButton(
            dense: true,
            onPressed: _load,
            child: const Text('Retry'),
          ),
        ),
      );
    }

    final filtered = _filteredClaims;
    final keyCount = claims.where((c) => !c.isDownload).length;
    final apkCount = claims.where((c) => c.isDownload).length;
    final totalCoins = claims.fold<int>(0, (sum, c) => sum + c.cost);

    return _scaffold(
      Column(
        children: [
          // Search bar + All | Keys | APKs underline tabs
          Container(
            color: Colors.black,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    AppSpace.sm,
                  ),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          size: 16,
                          color: AppColors.textDim,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            style: AppText.body.copyWith(fontSize: 13),
                            decoration: const InputDecoration(
                              hintText: 'Search keys, APKs, or dates...',
                              hintStyle: TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12.5,
                              ),
                              isDense: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final t in const ['All', 'Keys', 'APKs'])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _tab = t),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  t,
                                  style: TextStyle(
                                    color: _tab == t
                                        ? Colors.white
                                        : AppColors.textDim,
                                    fontSize: 13,
                                    fontWeight: _tab == t
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                width: 40,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: _tab == t
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 1, color: AppColors.border),
                // Compact Library Summary Strip
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$keyCount Active Keys · $apkCount APKs',
                        style: AppText.caption.copyWith(
                          color: AppColors.text,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${groupDigits(totalCoins)} coins total',
                        style: AppText.figure.copyWith(
                          color: AppColors.gold,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.md,
                  AppSpace.md,
                  AppSpace.md,
                  AppSpace.huge,
                ),
                children: [
                  if (filtered.isEmpty)
                    EmptyState(
                      icon: Icons.key_outlined,
                      title: claims.isEmpty
                          ? 'No purchases yet'
                          : 'No matching items',
                      message: claims.isEmpty
                          ? 'Watch ads to earn coins, then claim your first key or app in the Shop.'
                          : 'Try another filter or search term.',
                      action: widget.onGoToStore == null || claims.isNotEmpty
                          ? null
                          : NeonButton(
                              dense: true,
                              onPressed: widget.onGoToStore,
                              child: const Text('Browse the Shop'),
                            ),
                    )
                  else
                    for (final c in filtered) _row(c),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _skeleton() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.huge,
      ),
      children: [
        const Skeleton(width: 190, height: 28),
        const SizedBox(height: AppSpace.xl),
        for (var i = 0; i < 5; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.md),
            child: Row(
              children: [
                Skeleton(width: 44, height: 44, radius: AppRadius.input),
                SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(width: 170, height: 15),
                      SizedBox(height: AppSpace.sm),
                      Skeleton(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _row(Claim c) {
    final name = c.productName.isEmpty
        ? (c.isDownload ? 'Download' : 'License key')
        : c.productName;
    final date = _date(c.createdAt);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm + 2),
      child: Pressable(
        onTap: () => c.isDownload ? _openDownload(c) : _showKey(c),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.095),
                Colors.white.withValues(alpha: 0.03),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title.copyWith(fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  _catBadge(c),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              _dottedDivider(),
              const SizedBox(height: AppSpace.xs),
              _receiptLine('Date', date),
              if (c.duration.isNotEmpty) _receiptLine('Duration', c.duration),
              if (c.isDownload)
                _receiptLine('Type', c.keyText == 'apk' ? 'APK' : 'FILE'),
              _receiptLine('Cost', '${c.cost} coins'),
              const SizedBox(height: AppSpace.xs),
              _dottedDivider(),
              const SizedBox(height: AppSpace.xs),
              if (c.isDownload)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Ready to download',
                      style: AppText.caption.copyWith(color: AppColors.textDim),
                    ),
                    FilledButton(
                      onPressed: () => _openDownload(c),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 32),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Download',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                )
              else ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.sm + 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LICENSE KEY',
                              style: AppText.label.copyWith(
                                fontSize: 9.5,
                                letterSpacing: 1.4,
                                color: AppColors.textDim,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _revealed.contains(c.id) || c.keyText.length <= 4
                                  ? c.keyText
                                  : '••••-••••-${c.keyText.substring(c.keyText.length - 4)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: monoStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                color: AppColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      GestureDetector(
                        onTap: () => setState(() {
                          if (!_revealed.remove(c.id)) _revealed.add(c.id);
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceHigh,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            _revealed.contains(c.id) ? 'Hide' : 'Show',
                            style: AppText.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDim,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () {
                      _copyKey(c);
                      setState(() => _copiedId = c.id);
                      Future<void>.delayed(
                        const Duration(milliseconds: 1500),
                        () {
                          if (mounted && _copiedId == c.id) {
                            setState(() => _copiedId = null);
                          }
                        },
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _copiedId == c.id
                          ? AppColors.green
                          : const Color(0xFFEFF3F4),
                      foregroundColor: _copiedId == c.id
                          ? Colors.white
                          : const Color(0xFF0F1419),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 32),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      _copiedId == c.id ? 'Copied ✓' : 'Copy Key',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dottedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 6).floor().clamp(4, 60);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: 3, height: 1, color: AppColors.border),
          ),
        );
      },
    );
  }

  Widget _receiptLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Text(label, style: AppText.caption.copyWith(fontSize: 11)),
          const Spacer(),
          Text(
            value,
            style: AppText.caption.copyWith(
              fontSize: 11,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }

  String _date(String iso) {
    if (iso.length < 10) return iso;
    return iso.substring(0, 10);
  }
}

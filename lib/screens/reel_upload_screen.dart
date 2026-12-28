import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_exception.dart';
import '../premium.dart' show Pressable, kMotionFast, kPremiumCurve;
import '../services/models.dart';
import '../services/reel_upload_service.dart';
import '../theme.dart';

/// Instagram layout language rendered in Ghosst's own palette: black canvas,
/// tonal surfaces, hairline borders and the shared neon accent gradient.
class _Ig {
  _Ig._();

  static const Color bg = AppColors.bg;
  static const Color ink = AppColors.text;
  static const Color muted = AppColors.textDim;
  static const Color surface = AppColors.surface;
  static const Color stroke = AppColors.border;

  static const Gradient gradient = kNeonGradient;

  static const TextStyle label = TextStyle(
    fontFamily: 'SpaceGrotesk',
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    color: muted,
  );
}

class ReelUploadScreen extends StatefulWidget {
  const ReelUploadScreen({
    super.key,
    this.prepareUpload,
    this.submitUpload,
    this.picker,
  });

  final Future<ReelUploadTicket> Function(ReelUploadDraft draft)? prepareUpload;
  final Future<void> Function(
    ReelUploadDraft draft,
    ReelUploadTicket ticket,
  )?
  submitUpload;
  final FilePicker? picker;

  @override
  State<ReelUploadScreen> createState() => _ReelUploadScreenState();
}

class _ReelUploadScreenState extends State<ReelUploadScreen> {
  final _caption = TextEditingController();
  final _pages = PageController();
  List<ReelDraftImage> _images = const [];
  String? _error;
  bool _picking = false;
  bool _uploading = false;
  int _done = 0;
  int _previewIndex = 0;

  @override
  void dispose() {
    _caption.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _pick({bool append = false}) async {
    if (_picking || _uploading) return;
    final existing = append ? _images : const <ReelDraftImage>[];
    HapticFeedback.selectionClick().ignore();
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await (widget.picker ?? FilePicker.platform).pickFiles(
        type: FileType.image,
        allowMultiple: true,
      );
      final files = result?.files ?? const <PlatformFile>[];
      if (!mounted || files.isEmpty) {
        if (mounted) setState(() => _picking = false);
        return;
      }
      if (existing.length + files.length > ReelUploadService.maxImages) {
        setState(() {
          _picking = false;
          _error = 'Upload 1 to 5 images.';
          if (!append) _images = const [];
        });
        return;
      }
      final picked = <ReelDraftImage>[];
      for (final file in files) {
        final path = file.path;
        if (path == null || path.isEmpty) {
          setState(() {
            _picking = false;
            _error = 'This file has no readable local path.';
            if (!append) _images = const [];
          });
          return;
        }
        final name = file.name;
        final ext = name.toLowerCase().split('.').last;
        final mime = switch (ext) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => '',
        };
        picked.add(
          ReelDraftImage(
            path: path,
            fileName: name,
            sizeBytes: file.size,
            sha256: '0' * 64,
            mimeType: mime,
          ),
        );
      }
      // Shape check (count, type, size) before hashing the selected files.
      final shapeError = ReelUploadService.validateImages([
        ...existing,
        for (final image in picked) image.copyWith(sha256: 'a' * 64),
      ]);
      if (shapeError != null) {
        if (mounted) {
          setState(() {
            _picking = false;
            _error = shapeError;
            if (!append) _images = const [];
          });
        }
        return;
      }
      final hashed = <ReelDraftImage>[];
      for (final image in picked) {
        final sha = await ReelUploadService.sha256File(image.path);
        hashed.add(image.copyWith(sha256: sha));
      }
      final combined = [...existing, ...hashed];
      final error = ReelUploadService.validateImages(combined);
      if (!mounted) return;
      setState(() {
        _picking = false;
        _error = error;
        if (error == null) {
          _images = combined;
          _previewIndex = append && hashed.isNotEmpty
              ? existing.length
              : _previewIndex.clamp(0, combined.length - 1).toInt();
        } else if (!append) {
          _images = const [];
        }
      });
      if (error == null) _syncPreviewPage();
    } catch (_) {
      if (mounted) {
        setState(() {
          _picking = false;
          _error = 'Could not read those images. Try again.';
          if (!append) _images = const [];
        });
      }
    }
  }

  void _syncPreviewPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      _pages.jumpToPage(_previewIndex);
    });
  }

  void _selectImage(int index) {
    if (index == _previewIndex || index < 0 || index >= _images.length) return;
    HapticFeedback.selectionClick().ignore();
    setState(() => _previewIndex = index);
    if (_pages.hasClients) {
      _pages.animateToPage(
        index,
        duration: kMotionStandard,
        curve: kPremiumCurve,
      );
    }
  }

  void _removeImage(int index) {
    if (_uploading || index < 0 || index >= _images.length) return;
    HapticFeedback.selectionClick().ignore();
    final next = [..._images]..removeAt(index);
    var preview = _previewIndex;
    if (index < preview) preview--;
    final clamped = preview
        .clamp(0, next.isEmpty ? 0 : next.length - 1)
        .toInt();
    preview = math.max(0, clamped);
    setState(() {
      _images = next;
      _previewIndex = preview;
      _error = null;
    });
    if (next.isNotEmpty) _syncPreviewPage();
  }

  Future<void> _submit() async {
    if (_uploading || _images.isEmpty) return;
    final prepare = widget.prepareUpload;
    final submit = widget.submitUpload;
    if (prepare == null || submit == null) {
      setState(() => _error = 'Reels uploads are unavailable.');
      return;
    }
    HapticFeedback.lightImpact().ignore();
    final draft = ReelUploadDraft(
      caption: _caption.text.trim(),
      images: _images,
      idempotencyBase: 'reel-${DateTime.now().microsecondsSinceEpoch}',
      onProgress: (done, total) {
        if (mounted) setState(() => _done = done);
      },
    );
    setState(() {
      _uploading = true;
      _error = null;
      _done = 0;
    });
    try {
      final ticket = await prepare(draft);
      await submit(draft, ticket);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Upload failed. Try again.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPost = _images.isNotEmpty && !_uploading;
    final previewHeight = (MediaQuery.sizeOf(context).height * 0.34).clamp(
      210.0,
      340.0,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _Ig.bg,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _Ig.bg,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(context, canPost),
              SizedBox(
                height: 2,
                child: AnimatedOpacity(
                  opacity: _picking || _uploading ? 1 : 0,
                  duration: kMotionFast,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(gradient: _Ig.gradient),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                  children: [
                    AnimatedSwitcher(
                      duration: kMotionStandard,
                      switchInCurve: kPremiumCurve,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.97,
                            end: 1,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: _images.isEmpty
                          ? _EmptyStage(
                              key: const ValueKey('reel-empty-stage'),
                              onPick: _pick,
                            )
                          : _buildPreview(previewHeight),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    _CaptionCard(
                      controller: _caption,
                      enabled: !_uploading,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpace.md),
                      _ErrorBanner(message: _error!, key: const ValueKey('reel-error')),
                    ],
                  ],
                ),
              ),
              if (_uploading)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: _UploadProgress(
                    done: _done,
                    total: _images.length,
                  ),
                ),
              _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool canPost) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _GlassIconButton(
                icon: Icons.close_rounded,
                size: 42,
                semanticLabel: 'Cancel',
                onTap: _uploading ? null : () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'New reel',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    color: _Ig.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _Ig.gradient,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _images.isEmpty
                          ? 'Reel · 1 to 5 photos'
                          : '${_images.length} of 5 selected',
                      style: _Ig.label,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            width: 78,
            child: Align(
              alignment: Alignment.centerRight,
              child: _PostPill(
                enabled: canPost,
                busy: _uploading,
                onTap: _submit,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(double height) {
    return Column(
      key: const ValueKey('reel-preview'),
      children: [
        SizedBox(
          height: height,
          child: _GradientFrame(
            radius: 26,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pages,
                  itemCount: _images.length,
                  onPageChanged: (index) {
                    if (mounted) setState(() => _previewIndex = index);
                  },
                  itemBuilder: (context, index) =>
                      _ReelImage(path: _images[index].path),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.bg.withValues(alpha: 0.65),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: _CountBadge(
                    label: '${_previewIndex + 1}/${_images.length}',
                  ),
                ),
                if (!_uploading)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _GlassIconButton(
                      icon: Icons.delete_outline_rounded,
                      size: 36,
                      iconSize: 18,
                      semanticLabel: 'Remove photo ${_previewIndex + 1}',
                      onTap: () => _removeImage(_previewIndex),
                    ),
                  ),
                if (_images.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: Center(
                      child: SizedBox(
                        width: 170,
                        height: 24,
                        child: _ScrubDots(
                          count: _images.length,
                          index: _previewIndex,
                          onSelected: _selectImage,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_images.length > 1 ||
            _images.length < ReelUploadService.maxImages) ...[
          const SizedBox(height: 14),
          _Filmstrip(
            images: _images,
            selected: _previewIndex,
            uploading: _uploading,
            onSelect: _selectImage,
            onRemove: _removeImage,
            onAdd: _uploading || _images.length >= ReelUploadService.maxImages
                ? null
                : () => _pick(append: true),
          ),
        ],
      ],
    );
  }

  Widget _buildBottomBar() {
    final length = _caption.text.length;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg,
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Flexible(
              child: Opacity(
                opacity: _picking || _uploading ? 0.5 : 1,
                child: Pressable(
                  onTap: _picking || _uploading ? null : _pick,
                  semanticLabel: _images.isEmpty
                      ? 'Add photos, 1 to 5'
                      : '${_images.length} of 5 photos selected',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _Ig.surface,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: _Ig.stroke),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                          color: _Ig.ink,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _images.isEmpty
                                ? 'Add photos (1–5)'
                                : '${_images.length}/5 photos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              color: _Ig.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$length/300',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontFeatures: const [FontFeature.tabularFigures()],
                color: length > 280 ? AppColors.gold : _Ig.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Upload stage (empty state)
// ---------------------------------------------------------------------------

class _EmptyStage extends StatelessWidget {
  const _EmptyStage({super.key, required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onPick,
      scale: 0.985,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surfaceHigh, AppColors.bgSoft],
          ),
          border: Border.all(color: _Ig.stroke),
        ),
        child: Column(
          children: [
            // Story ring around the add glyph.
            Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: _Ig.gradient,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _Ig.bg,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surfaceHigh,
                  ),
                  child: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 30,
                    color: _Ig.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Add your photos',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: _Ig.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pick 1 to 5 stills to build your reel',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: _Ig.muted,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _FormatChip('JPG'),
                _FormatChip('PNG'),
                _FormatChip('WebP'),
                _FormatChip('10 MB each'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _Ig.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: _Ig.stroke),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          color: _Ig.muted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Media preview
// ---------------------------------------------------------------------------

class _GradientFrame extends StatelessWidget {
  const _GradientFrame({required this.child, this.radius = 24});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(1.6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: _Ig.gradient,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 1.6),
        child: ColoredBox(color: _Ig.bg, child: child),
      ),
    );
  }
}

class _ReelImage extends StatelessWidget {
  const _ReelImage({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: _Ig.surface,
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_outlined, color: _Ig.muted, size: 30),
            SizedBox(height: 8),
            Text('Preview unavailable', style: _Ig.label),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bg.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: _Ig.stroke),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          color: _Ig.ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Hold-and-drag pagination dots — scrub the preview directly.
class _ScrubDots extends StatelessWidget {
  const _ScrubDots({
    required this.count,
    required this.index,
    required this.onSelected,
  });

  final int count;
  final int index;
  final ValueChanged<int> onSelected;

  void _scrub(double dx, double width) {
    if (count <= 1 || width <= 0) return;
    final fraction = (dx / width).clamp(0.0, 0.9999);
    final target = (fraction * count).floor().clamp(0, count - 1);
    if (target != index) onSelected(target);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _scrub(d.localPosition.dx, width),
          onHorizontalDragStart: (d) => _scrub(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _scrub(d.localPosition.dx, width),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  duration: kMotionFast,
                  curve: kPremiumCurve,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == index ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    gradient: i == index ? _Ig.gradient : null,
                    color: i == index
                        ? null
                        : AppColors.textDim.withValues(alpha: 0.55),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Filmstrip extends StatelessWidget {
  const _Filmstrip({
    required this.images,
    required this.selected,
    required this.uploading,
    required this.onSelect,
    required this.onRemove,
    this.onAdd,
  });

  final List<ReelDraftImage> images;
  final int selected;
  final bool uploading;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onRemove;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final count = images.length + (onAdd == null ? 0 : 1);
    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == images.length) {
            return Center(child: _AddTile(onTap: onAdd!));
          }
          final active = index == selected;
          return Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(index),
              child: AnimatedContainer(
                duration: kMotionFast,
                curve: kPremiumCurve,
                width: active ? 78 : 68,
                height: active ? 78 : 68,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: active ? _Ig.gradient : null,
                  border: active
                      ? null
                      : Border.all(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _ReelImage(path: images[index].path),
                      if (!uploading)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onRemove(index),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.bg.withValues(alpha: 0.78),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: _Ig.ink,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add more photos',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: _Ig.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _Ig.stroke),
          ),
          child: const Icon(Icons.add_rounded, size: 26, color: _Ig.ink),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Caption + status
// ---------------------------------------------------------------------------

class _CaptionCard extends StatelessWidget {
  const _CaptionCard({
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: _Ig.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _Ig.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _Ig.gradient,
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _Ig.bg,
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    size: 13,
                    color: _Ig.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Caption',
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  color: _Ig.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
              const Spacer(),
              const Text('Optional', style: _Ig.label),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLength: 300,
            maxLines: null,
            minLines: 3,
            enabled: enabled,
            cursorColor: AppColors.primary,
            onChanged: onChanged,
            style: const TextStyle(
              fontFamily: 'SpaceGrotesk',
              color: _Ig.ink,
              fontSize: 15.5,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
            decoration: const InputDecoration(
              hintText: "What's happening on Ghosst?",
              hintStyle: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: _Ig.muted,
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: false,
              counterText: '',
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
          ),
          const SizedBox(height: 2),
          const Row(
            children: [
              Icon(Icons.tag_rounded, size: 15, color: _Ig.muted),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Add hashtags so people can find your reel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _Ig.label,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UploadProgress extends StatelessWidget {
  const _UploadProgress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Uploading',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: _Ig.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$done/$total photos…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _Ig.label,
              ),
            ),
            Text(
              '${(fraction * 100).round()}%',
              style: const TextStyle(
                fontFamily: 'JetBrainsMono',
                fontFeatures: [FontFeature.tabularFigures()],
                color: _Ig.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: AppColors.surfaceHigh),
                ),
                AnimatedFractionallySizedBox(
                  duration: kMotionStandard,
                  curve: kPremiumCurve,
                  alignment: Alignment.centerLeft,
                  widthFactor: fraction,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(gradient: _Ig.gradient),
                    child: SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: AppColors.red,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Controls
// ---------------------------------------------------------------------------

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = 40,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.bgSoft.withValues(alpha: 0.85),
              border: Border.all(color: _Ig.stroke),
            ),
            child: Icon(icon, color: _Ig.ink, size: iconSize),
          ),
        ),
      ),
    );
  }
}

class _PostPill extends StatelessWidget {
  const _PostPill({
    required this.enabled,
    required this.busy,
    required this.onTap,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = enabled && !busy;
    return Semantics(
      button: true,
      enabled: active,
      label: 'Post reel',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active ? onTap : null,
        child: AnimatedOpacity(
          opacity: active ? 1 : 0.42,
          duration: kMotionFast,
          curve: kPremiumCurve,
          child: Container(
            height: 36,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              gradient: active ? _Ig.gradient : null,
              color: active ? null : _Ig.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: active ? null : Border.all(color: _Ig.stroke),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.30),
                        blurRadius: 18,
                        spreadRadius: -4,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              busy ? 'Posting…' : 'Post',
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

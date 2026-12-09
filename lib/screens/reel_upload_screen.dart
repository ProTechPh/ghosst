import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../services/models.dart';
import '../services/reel_upload_service.dart';
import '../theme.dart';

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
  List<ReelDraftImage> _images = const [];
  String? _error;
  bool _picking = false;
  bool _uploading = false;
  int _done = 0;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking || _uploading) return;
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
      if (files.length > ReelUploadService.maxImages) {
        setState(() {
          _picking = false;
          _error = 'Upload 1 to 5 images.';
          _images = const [];
        });
        return;
      }
      final images = <ReelDraftImage>[];
      for (final file in files) {
        final path = file.path;
        if (path == null || path.isEmpty) {
          setState(() {
            _picking = false;
            _error = 'This file has no readable local path.';
            _images = const [];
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
        final draft = ReelDraftImage(
          path: path,
          fileName: name,
          sizeBytes: file.size,
          sha256: '0' * 64,
          mimeType: mime,
        );
        images.add(draft);
      }
      final preHashError = ReelUploadService.validateImages(
        images
            .map(
              (i) => i.copyWith(
                sha256: 'a' * 64,
              ), // shape validation before hashing
            )
            .toList(),
      );
      if (preHashError != null) {
        setState(() {
          _picking = false;
          _error = preHashError;
          _images = const [];
        });
        return;
      }
      final hashed = <ReelDraftImage>[];
      for (final image in images) {
        final sha = await ReelUploadService.sha256File(image.path);
        hashed.add(image.copyWith(sha256: sha));
      }
      final error = ReelUploadService.validateImages(hashed);
      if (!mounted) return;
      setState(() {
        _picking = false;
        _images = error == null ? hashed : const [];
        _error = error;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _picking = false;
          _error = 'Could not read those images. Try again.';
          _images = const [];
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_uploading || _images.isEmpty) return;
    final prepare = widget.prepareUpload;
    final submit = widget.submitUpload;
    if (prepare == null || submit == null) {
      setState(() => _error = 'Reels uploads are unavailable.');
      return;
    }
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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 78,
        leading: TextButton(
          onPressed: _uploading ? null : () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.md),
            child: Center(
              child: SizedBox(
                height: 34,
                child: FilledButton(
                  onPressed: canPost ? _submit : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: 0.35,
                    ),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  child: Text(
                    _uploading ? 'Posting…' : 'Post',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          if (_picking || _uploading)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.primary,
              backgroundColor: AppColors.surface,
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.md,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: [
                TextField(
                  controller: _caption,
                  maxLength: 300,
                  maxLines: null,
                  minLines: 4,
                  enabled: !_uploading,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 17,
                    height: 1.4,
                  ),
                  decoration: const InputDecoration(
                    hintText: "What's happening on Ghosst?",
                    hintStyle: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 17,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (_images.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  SizedBox(
                    height: 180,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _images.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final img = _images[index];
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: 150,
                                height: 180,
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  border: Border.all(color: AppColors.border),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Image.file(
                                  File(img.path),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(
                                      Icons.image_outlined,
                                      color: AppColors.textDim,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (!_uploading)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _images = [
                                        for (var i = 0; i < _images.length; i++)
                                          if (i != index) _images[i],
                                      ];
                                    });
                                  },
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.72,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
                if (_uploading) ...[
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'Uploading $_done/${_images.length} photos…',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.md),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.red.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.md,
                vertical: 8,
              ),
              decoration: const BoxDecoration(
                color: Colors.black,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _picking || _uploading ? null : _pick,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 20),
                    label: Text(
                      _images.isEmpty
                          ? 'Add photos (1–5)'
                          : '${_images.length}/5 photos',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_caption.text.length}/300',
                    style: TextStyle(
                      color: _caption.text.length > 280
                          ? AppColors.gold
                          : AppColors.textDim,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

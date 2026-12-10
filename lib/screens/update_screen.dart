import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart' show monoStyle;
import '../theme.dart';

/// Hard launch gate: an install older than the API's `minVersionCode` cannot
/// use the app until it updates.
///
/// The copy is deliberately short — the only action is "update". The URL comes
/// from the server so a Play listing change never needs a release.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({
    super.key,
    required this.installedVersion,
    required this.requiredVersion,
    required this.updateUrl,
    required this.onRetry,
    this.onUpdate,
  });

  final int installedVersion;
  final int requiredVersion;
  final String updateUrl;
  final Future<void> Function() onRetry;

  /// Play's own immediate-update flow when Play reported the update; null on
  /// the direct flavor (the button opens [updateUrl] instead). False = Play
  /// refused to drive it, so the button must fall back to the listing.
  final Future<bool> Function()? onUpdate;

  Future<void> _update() async {
    final handled = await (onUpdate?.call() ?? Future.value(false));
    if (!handled) await _openStore();
  }

  Future<void> _openStore() async {
    if (updateUrl.isEmpty) return;
    try {
      await launchUrl(
        Uri.parse(updateUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // No browser/store handler — the user can still retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -1.0),
              radius: 1.1,
              colors: [Color(0x221D9BF0), Colors.black],
              stops: [0.0, 0.55],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Text(
                            'UPDATE REQUIRED',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'A newer Ghosst is out',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'This version can no longer connect. Update to keep '
                        'earning and claiming — it only takes a few seconds.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13.5,
                          height: 1.48,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'VERSION',
                              style: TextStyle(
                                color: AppColors.textDim,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Installed $installedVersion · Required $requiredVersion',
                              style: monoStyle(
                                fontSize: 13,
                                color: AppColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: _update,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text(
                            'Update now',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: TextButton(
                          onPressed: () => onRetry(),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textDim,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                          child: const Text(
                            "I've updated — retry",
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

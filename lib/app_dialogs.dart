import 'package:flutter/material.dart';

import 'theme.dart';
import 'x_icons.dart';

enum AppDialogKind { success, error, confirm }

/// Sleek X / iOS-style floating snackbar with color-coded circular icon.
void showAppToast(
  BuildContext context,
  String message, {
  AppDialogKind kind = AppDialogKind.success,
  XIconKind? icon,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final (color, defaultIcon) = switch (kind) {
    AppDialogKind.success => (AppColors.green, Icons.check_rounded),
    AppDialogKind.error => (AppColors.red, Icons.error_outline_rounded),
    AppDialogKind.confirm => (AppColors.primary, Icons.info_outline_rounded),
  };
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surface,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.lg,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        duration: const Duration(milliseconds: 2400),
        content: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: icon != null
                  ? XIcon(icon, size: 13, color: color, filled: true)
                  : Icon(defaultIcon, size: 14, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null)
              GestureDetector(
                onTap: () {
                  messenger.hideCurrentSnackBar();
                  onAction();
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    actionLabel,
                    style: AppText.caption.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
}

/// Reusable flagship pop-up dialog matching the Ghosst X-style design system
/// (Success, Error/Failed, and Confirm states).
Future<bool?> showAppStatusDialog({
  required BuildContext context,
  required AppDialogKind kind,
  required String title,
  required String message,
  String? codeLabel,
  String? codeValue,
  String primaryLabel = 'Done',
  String? secondaryLabel,
  VoidCallback? onPrimary,
}) {
  final (icon, accent) = switch (kind) {
    AppDialogKind.success => (Icons.check_rounded, AppColors.green),
    AppDialogKind.error => (Icons.error_outline_rounded, AppColors.red),
    AppDialogKind.confirm => (Icons.help_outline_rounded, AppColors.primary),
  };

  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: AppColors.border),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: accent),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.title.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(height: 1.45),
            ),
            if (codeValue != null && codeValue.isNotEmpty) ...[
              const SizedBox(height: AppSpace.lg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.md,
                ),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    if (codeLabel != null) ...[
                      Text(
                        codeLabel.toUpperCase(),
                        style: AppText.label.copyWith(
                          fontSize: 9.5,
                          letterSpacing: 1.4,
                          color: AppColors.textDim,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    SelectableText(
                      codeValue,
                      textAlign: TextAlign.center,
                      style: AppText.figure.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.lg),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: () {
                  onPrimary?.call();
                  Navigator.of(ctx).pop(true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: kind == AppDialogKind.error
                      ? AppColors.tiktokCoral
                      : kind == AppDialogKind.confirm
                      ? AppColors.primary
                      : const Color(0xFFEFF3F4),
                  foregroundColor: kind == AppDialogKind.success
                      ? const Color(0xFF0F1419)
                      : Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  primaryLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (secondaryLabel != null) ...[
              const SizedBox(height: AppSpace.xs),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textDim,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    secondaryLabel,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/distribution.dart';
import '../services/worker_backend.dart';
import '../theme.dart';

/// Share your own code, or enter the code of the person who invited you.
/// The API credits the invitee's referrer — never the person claiming here.
class ReferralSheet extends StatefulWidget {
  const ReferralSheet({
    super.key,
    required this.referralCode,
    required this.onClaim,
  });

  final String referralCode;
  final Future<int> Function(String code) onClaim;

  @override
  State<ReferralSheet> createState() => _ReferralSheetState();
}

class _ReferralSheetState extends State<ReferralSheet> {
  final TextEditingController _code = TextEditingController();
  String _error = '';
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    if (widget.referralCode.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: widget.referralCode));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Referral code copied')));
  }

  Future<void> _share() async {
    if (widget.referralCode.isEmpty) return;
    await Share.share(
      Backend.referralInviteText(
        referralCode: widget.referralCode,
        isPlay: Distribution.isPlay,
      ),
    );
  }

  Future<void> _claim() async {
    final normalized = Backend.normalizeReferralCode(_code.text);
    if (normalized.isEmpty) {
      setState(() => _error = 'Invalid referral code');
      return;
    }

    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final reward = await widget.onClaim(normalized);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You and your friend earned $reward coins each')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      border: Border(
        top: BorderSide(color: AppColors.border),
        left: BorderSide(color: AppColors.border),
        right: BorderSide(color: AppColors.border),
      ),
    ),
    padding: EdgeInsets.only(
      left: AppSpace.lg,
      right: AppSpace.lg,
      top: AppSpace.md,
      bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        const Text('Referral', style: AppText.title),
        const SizedBox(height: AppSpace.xs),
        Text(
          'Invite a friend and you both earn +5 coins.',
          style: AppText.caption.copyWith(color: AppColors.textDim),
        ),
        const SizedBox(height: AppSpace.md),
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Your code', style: AppText.label),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.referralCode.isEmpty ? '—' : widget.referralCode,
                      style: AppText.subtitle.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: _copy,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.surfaceHigh,
                        foregroundColor: AppColors.text,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.copy_all_outlined, size: 16),
                      label: const Text(
                        'Copy',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _share,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Share'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text('Use a code', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        TextField(
          key: const Key('referral-code-field'),
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Referral code',
            filled: true,
            fillColor: AppColors.bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Text(
            _error,
            style: AppText.caption.copyWith(color: AppColors.red),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        SizedBox(
          height: kTouchMin,
          child: FilledButton(
            key: const Key('referral-claim-button'),
            onPressed: _busy ? null : _claim,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.primary.withValues(
                alpha: 0.35,
              ),
              disabledForegroundColor: Colors.white.withValues(alpha: 0.6),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              shape: const StadiumBorder(),
            ),
            child: Text(
              _busy ? 'Claiming…' : 'Claim',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

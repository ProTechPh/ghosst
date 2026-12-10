import 'package:flutter/material.dart';

import '../services/adblock_detector.dart';
import '../theme.dart';

/// Full-screen, un-skippable ad-blocker gate.
///
/// Replaces the entire app tree at launch (and on re-check) when
/// [AdblockReport.blocked] says this device is filtering ads. Same shape as
/// `TamperDetectedScreen`: no route to pop, no close button — the only way
/// out is letting the ads load again. The "Check again" button re-runs the
/// probe; when it comes back clean the parent swaps the router back in.
class AdblockScreen extends StatefulWidget {
  const AdblockScreen({
    super.key,
    required this.report,
    required this.recheck,
    required this.onResult,
  });

  /// Current verdict — refreshed by the parent whenever [onResult] fires.
  final AdblockReport report;

  /// Fresh probe (unthrottled — this is a deliberate user action).
  final Future<AdblockReport> Function() recheck;

  /// Hands every re-check verdict back to the parent, which keeps the gate
  /// up (new reasons) or lifts it (clean report).
  final ValueChanged<AdblockReport> onResult;

  @override
  State<AdblockScreen> createState() => _AdblockScreenState();
}

class _AdblockScreenState extends State<AdblockScreen> {
  bool _busy = false;

  Future<void> _again() async {
    setState(() => _busy = true);
    var result = widget.report;
    try {
      result = await widget.recheck();
    } catch (_) {
      // A broken probe can't unlock — keep the verdict we already have.
    }
    widget.onResult(result);
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final reasons = widget.report.flags.isEmpty
        ? <String>['Ads can’t reach their servers from this device']
        : widget.report.flags.map(adblockReason).toList();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.0),
            radius: 1.1,
            colors: [Color(0x22F59E0B), Colors.black],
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
                          color: AppColors.gold.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: AppColors.gold,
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
                          color: AppColors.gold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text(
                          'AD BLOCKER',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Ad blocker detected',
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
                      'Ghosst is free because of ads — ads pay for the keys, '
                      'coins and hosting. Your account, keys and coins stay '
                      'safe while you disable your blocker.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textDim,
                        fontSize: 13.5,
                        height: 1.48,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ---- what tripped the check ----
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
                            'WHY YOU SEE THIS',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (var i = 0; i < reasons.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.gpp_maybe_outlined,
                                  size: 16,
                                  color: AppColors.gold,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    reasons[i],
                                    style: const TextStyle(
                                      color: AppColors.text,
                                      fontSize: 13.5,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // ---- how to get back in ----
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HOW TO GET BACK IN',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          SizedBox(height: 10),
                          _Step(
                            n: 1,
                            text: 'Turn off your ad blocker — disable '
                                'AdGuard, Blokada, NextDNS or any '
                                'hosts/VPN filter for Ghosst.',
                          ),
                          SizedBox(height: 8),
                          _Step(
                            n: 2,
                            text: 'If Private DNS uses a custom server, '
                                'set it back to Automatic — Settings › '
                                'Network & internet › Private DNS.',
                          ),
                          SizedBox(height: 8),
                          _Step(
                            n: 3,
                            text: 'Tap Check again — the app unlocks as '
                                'soon as ads can load.',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _again,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          _busy ? 'Checking…' : 'Check again',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Center(
                      child: Text(
                        'ADS KEEP GHOSST FREE · YOUR KEYS AND COINS STAY SAFE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.textDim,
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
    );
  }
}

/// Numbered instruction line — mono index, human copy (same shape as the
/// tamper/update gates).
class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '0$n',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

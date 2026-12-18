import 'package:flutter/material.dart';

import '../premium.dart' show IslandButton, monoStyle;
import '../services/play_store.dart';
import '../services/security.dart';
import '../theme.dart';

/// Full-screen, un-skippable integrity gate.
///
/// Replaces the entire app tree at launch when [SecurityReport.blocked] says
/// the running build was modified (re-signed, debug, patched). There is no
/// route to pop and no close button; the only way out is installing the
/// official app from Google Play.
class TamperDetectedScreen extends StatelessWidget {
  const TamperDetectedScreen({
    super.key,
    this.flags = const <String>[],
  });

  /// Native flags from the integrity check (what tripped it).
  final List<String> flags;

  List<String> get _reasons => flags.isEmpty
      ? <String>["This build doesn't match the official release"]
      : flags.map(securityReason).toList();

  Future<void> _removeCopy(BuildContext context) async {
    final opened = await Security.uninstallSelf();
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open the uninstall screen — remove Ghosst from '
            'Settings › Apps.',
          ),
          backgroundColor: AppColors.surfaceHigh,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reasons = _reasons;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.0),
            radius: 1.1,
            colors: [Color(0x24F43F5E), Colors.black],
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
                          color: AppColors.red.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.red.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Icon(
                          Icons.gpp_bad_outlined,
                          color: AppColors.red,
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
                          color: AppColors.red.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text(
                          'APP INTEGRITY',
                          style: TextStyle(
                            color: AppColors.red,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Official app required',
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
                      'This copy of Ghosst was modified before it was '
                      'installed. Modified builds aren’t supported — '
                      'install the official app from Google Play to keep '
                      'using your account, keys and coins.',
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
                                  color: AppColors.red,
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
                            'GET BACK IN',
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
                            text:
                                'Remove this copy — Android won’t replace a '
                                'modified build with the official release.',
                          ),
                          SizedBox(height: 8),
                          _Step(
                            n: 2,
                            text:
                                'Install the official Ghosst app from Google '
                                'Play.',
                          ),
                          SizedBox(height: 8),
                          _Step(
                            n: 3,
                            text:
                                'Sign back in — your keys and coins live in '
                                'the cloud.',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    IslandButton(
                      expand: true,
                      glow: false,
                      label: 'Get on Google Play',
                      icon: Icons.shop_rounded,
                      onPressed: PlayStore.rate,
                    ),
                    const SizedBox(height: 12),
                    IslandButton(
                      expand: true,
                      outline: true,
                      glow: false,
                      label: 'Remove this copy',
                      icon: Icons.delete_outline,
                      onPressed: () => _removeCopy(context),
                    ),
                    const SizedBox(height: 14),
                    const Center(
                      child: Text(
                        'YOUR ACCOUNT, KEYS AND COINS STAY · '
                        'THE OFFICIAL APP IS THE ONLY WAY IN',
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

/// Numbered instruction line — mono index, human copy.
class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('0$n', style: monoStyle(fontSize: 12, color: AppColors.primary)),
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

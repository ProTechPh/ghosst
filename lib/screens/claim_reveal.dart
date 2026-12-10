import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../arcade.dart';
import '../premium.dart'
    show AnimatedCounter, kMotionBase, kOvershootCurve, kPremiumCurve, monoStyle;
import '../services/worker_backend.dart';
import '../theme.dart';

enum _Phase { processing, success, failure }

/// Cinematic full-screen claim flow.
///
/// Opens immediately with a staged "securing" checklist while [claim]
/// executes, then transitions to the key reveal (or an error state).
/// Returns `true` once the caller should refresh its state.
///
/// [kind] is `'key'` (license reveal) or `'app'` (MediaFire download unlock).
Future<bool> showClaimFlow({
  required BuildContext context,
  required Product product,
  required int balanceBefore,
  required Future<String> Function() claim,
  String kind = 'key',
  int? cost,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierLabel: kind == 'app' ? 'Unlock download' : 'Claim key',
    barrierColor: Colors.black.withValues(alpha: 0.8),
    transitionDuration: const Duration(milliseconds: 520),
    pageBuilder: (ctx, _, _) => _ClaimFlow(
      product: product,
      balanceBefore: balanceBefore,
      claim: claim,
      kind: kind,
      spent: cost,
    ),
    transitionBuilder: (ctx, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: kPremiumCurve);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

class _ClaimFlow extends StatefulWidget {
  const _ClaimFlow({
    required this.product,
    required this.balanceBefore,
    required this.claim,
    required this.kind,
    this.spent,
  });

  final Product product;
  final int balanceBefore;
  final Future<String> Function() claim;

  /// `'key'` → license reveal · `'app'` → download unlock.
  final String kind;

  /// Amount actually charged — differs from [Product.cost] when the buyer
  /// picked a duration option. Falls back to the product's flat cost.
  final int? spent;

  int get _spent => spent ?? product.cost;

  @override
  State<_ClaimFlow> createState() => _ClaimFlowState();
}

class _ClaimFlowState extends State<_ClaimFlow> {
  _Phase _phase = _Phase.processing;
  int _step = 0;
  String _key = '';
  String _error = '';
  bool _copied = false;
  bool _running = false;
  bool _landed = false;
  final List<Timer> _stageTimers = [];

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    for (final t in _stageTimers) {
      t.cancel();
    }
    super.dispose();
  }

  void _cancelStages() {
    for (final t in _stageTimers) {
      t.cancel();
    }
    _stageTimers.clear();
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    final watch = Stopwatch()..start();

    _cancelStages();
    _stageTimers.addAll([
      Timer(const Duration(milliseconds: 650), () {
        if (mounted && _phase == _Phase.processing) setState(() => _step = 1);
      }),
      Timer(const Duration(milliseconds: 1450), () {
        if (mounted && _phase == _Phase.processing) setState(() => _step = 2);
      }),
    ]);

    try {
      final key = await widget.claim();
      // Let the staged checklist play out before the reveal beat.
      final remaining = 2100 - watch.elapsedMilliseconds;
      if (remaining > 0) {
        await Future<void>.delayed(Duration(milliseconds: remaining));
      }
      if (!mounted) return;
      setState(() {
        _key = key;
        _step = 3;
      });
      // Apps have nothing to flip — they feel the landing vibrate here;
      // keys get it from the card's landing callback instead.
      if (widget.kind != 'key') await HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => _phase = _Phase.success);
    } catch (e) {
      final msg = '$e';
      final remaining = 900 - watch.elapsedMilliseconds;
      if (remaining > 0) {
        await Future<void>.delayed(Duration(milliseconds: remaining));
      }
      if (!mounted) return;
      setState(() {
        _error = msg;
        _phase = _Phase.failure;
      });
    } finally {
      _cancelStages();
      _running = false;
    }
  }

  void _retry() {
    setState(() {
      _phase = _Phase.processing;
      _step = 0;
      _error = '';
      _copied = false;
      _key = '';
      _landed = false;
    });
    _run();
  }

  /// The card has finished turning: one haptic, then the shake.
  void _onFlipLanded() {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    if (!_landed) setState(() => _landed = true);
  }

  Future<void> _copy() async {
    if (_key.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _key));
    await HapticFeedback.lightImpact();
    if (mounted) setState(() => _copied = true);
  }

  // ---- pieces ----------------------------------------------------------

  /// App-store unlock vs license-key reveal.
  bool get _isApp => widget.kind == 'app';

  Widget _badge({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _island({
    required IconData icon,
    required Color color,
    required bool spin,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: kOvershootCurve,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: spin
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: color,
                ),
              )
            : Icon(icon, color: color, size: 30),
      ),
    );
  }

  Widget _checkRow(String label, int index) {
    final done = _step > index;
    final active = _step == index && _phase == _Phase.processing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          AnimatedContainer(
            duration: kMotionBase,
            curve: kPremiumCurve,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? AppColors.green.withValues(alpha: 0.14)
                  : active
                  ? AppColors.cyan.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.04),
              border: Border.all(
                color: done
                    ? AppColors.green.withValues(alpha: 0.55)
                    : active
                    ? AppColors.cyan.withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: done
                ? const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppColors.green,
                  )
                : active
                ? const Padding(
                    padding: EdgeInsets.all(5),
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: AppColors.cyan,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 13),
          AnimatedDefaultTextStyle(
            duration: kMotionBase,
            curve: kPremiumCurve,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: done ? FontWeight.w600 : FontWeight.w500,
              color: done ? AppColors.text : AppColors.textDim,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }

  Widget _processingView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surface,
            border: Border.all(color: AppColors.border),
          ),
          child: const ChipStack(count: 3, size: 18),
        ),
        const SizedBox(height: 20),
        _badge(
          text: _isApp ? 'Secure unlock' : 'Secure claim',
          color: AppColors.primary,
        ),
        const SizedBox(height: 12),
        Text(
          widget.product.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isApp ? 'Securing your download…' : 'Securing your key…',
          style: const TextStyle(color: AppColors.textDim, fontSize: 14),
        ),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _checkRow('Verifying balance', 0),
              _checkRow(_isApp ? 'Reserving download' : 'Reserving key', 1),
              _checkRow(_isApp ? 'Unlocking file' : 'Revealing key', 2),
            ],
          ),
        ),
      ],
    );
  }

  /// Open the product's YouTube tutorial after purchase. The raw URL is
  /// passed straight through — youtu.be / watch / shorts links all resolve —
  /// and the dialog stays open so "Download now" is still one tap away.
  Future<void> _openTutorial() async {
    final url = widget.product.youtubeUrl.trim();
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // No handler available — nothing else to fall back to here.
    }
  }

  Widget _successView() {
    final after = (widget.balanceBefore - widget._spent).clamp(0, 1 << 30);
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _island(
            icon: Icons.check_rounded,
            color: AppColors.green,
            spin: false,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: _badge(
            text: _isApp ? 'Download unlocked' : 'Key unlocked',
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.product.name,
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 6),
        Text(
          _isApp ? 'Your download is ready' : 'Your license key is ready',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(fontSize: 14),
        ),
        const SizedBox(height: 22),

        // ---- balance delta ---------------------------------------------
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BALANCE',
                      style: AppText.label.copyWith(color: AppColors.textDim),
                    ),
                    const SizedBox(height: 6),
                    AnimatedCounter(
                      value: after,
                      style: monoStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        color: AppColors.gold,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'SPENT',
                    style: AppText.label.copyWith(color: AppColors.textDim),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '-${widget._spent}',
                    style: monoStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.red,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // The raw download URL is intentionally hidden for app/file
        // purchases — buyers go through "Download now" instead of copying
        // the file-host link themselves.
        if (!_isApp) ...[
          const SizedBox(height: 14),

          // ---- key card: X Lights Out surface with recessed #000000 box --
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.key_rounded,
                      size: 14,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'YOUR KEY',
                      style: AppText.label.copyWith(color: AppColors.textDim),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    _key,
                    style: monoStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                      color: AppColors.text,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    onPressed: _copy,
                    style: FilledButton.styleFrom(
                      backgroundColor: _copied
                          ? AppColors.green
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    icon: Icon(
                      _copied ? Icons.check_rounded : Icons.copy_outlined,
                      size: 16,
                    ),
                    label: Text(
                      _copied ? 'Copied' : 'Copy Key',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            icon: Icon(
              _isApp ? Icons.download_rounded : CupertinoIcons.checkmark,
              size: 18,
            ),
            label: Text(
              _isApp ? 'Download now' : 'Done',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        // Tutorial for app/file products — only when the admin set a link.
        if (_isApp && widget.product.youtubeUrl.trim().isNotEmpty) ...[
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
      ],
    );

    // Apps have no object to reveal: they shake where they stand. Keys turn
    // the whole success column over, buttons included, so nothing is rebuilt
    // and the copy stays the same.
    if (_isApp) {
      return ShakeBox(key: const ValueKey('app-success'), child: column);
    }
    return ShakeBox(
      key: const ValueKey('key-success'),
      enabled: _landed,
      child: CardFlip(
        tier: tierForCost(entryCost(widget.product)),
        onLanded: _onFlipLanded,
        child: column,
      ),
    );
  }

  Widget _failureView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _island(
            icon: Icons.close_rounded,
            color: AppColors.red,
            spin: false,
          ),
        ),
        const SizedBox(height: 20),
        Center(child: _badge(text: 'Claim failed', color: AppColors.red)),
        const SizedBox(height: 12),
        Text(
          widget.product.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
          ),
          child: Text(
            _error.isEmpty ? 'Something went wrong.' : _error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.red,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _retry,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            child: const Text(
              'Try again',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            icon: const Icon(CupertinoIcons.xmark, size: 16),
            label: const Text(
              'Close',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = switch (_phase) {
      _Phase.processing => _processingView(),
      _Phase.success => _successView(),
      _Phase.failure => _failureView(),
    };
    // The success beat has its own entrance (card flip or shake); a
    // fade-and-slide on top of it would double the motion.
    final success = _phase == _Phase.success;

    // `showGeneralDialog` has no Material ancestor, so Texts here would
    // inherit MaterialApp's _errorTextStyle (yellow double underline +
    // monospace fallback). A transparent Material resets DefaultTextStyle.
    //
    // PopScope: `barrierDismissible: false` only blocks a barrier tap — the
    // Android back key still pops the route. Blocking it while the charge is
    // in flight keeps the payment and its result together; otherwise the
    // dialog vanishes mid-claim and the buyer lands back on a live "Buy"
    // button for something the server already billed.
    return PopScope(
      canPop: _phase != _Phase.processing,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: AppColors.bg)),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 40, 26, 40),
                  child: AnimatedSwitcher(
                    duration: success
                        ? Duration.zero
                        : const Duration(milliseconds: 500),
                    switchInCurve: kPremiumCurve,
                    switchOutCurve: kPremiumCurve,
                    transitionBuilder: (child, anim) {
                      if (success) return child;
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.04),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(key: ValueKey(_phase), child: view),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

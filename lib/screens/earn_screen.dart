import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_dialogs.dart';
import '../arcade.dart';
import '../premium.dart';
import '../services/ad_service.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

/// One rewarded ad pays `coinsPerReward` from `/ads/status` (the SSV handler
/// owns the real value; 10 is the fallback while the status fetch is pending).
class EarnScreen extends StatefulWidget {
  const EarnScreen({super.key, required this.coins, required this.onRefresh});

  final int coins;
  final Future<void> Function() onRefresh;

  @override
  State<EarnScreen> createState() => _EarnScreenState();
}

class _EarnScreenState extends State<EarnScreen> with WidgetsBindingObserver {
  final _ads = AdService();
  bool busy = false;
  String status = '';

  /// Persistent cooldown timestamp so users cannot spam AdMob and get flagged/throttled.
  static DateTime? _cooldownUntil;
  Timer? _ticker;
  int _remainingCooldown = 0;

  /// Length of the cooldown that started [_remainingCooldown] — drives the
  /// countdown bar's fill. Purely a display mirror of `_cooldownUntil`.
  int _cooldownSpan = 30;

  /// Server-poll verification state — drives the determinate progress bar
  /// so the waiting screen visibly moves instead of sitting on a dead line.
  bool verifying = false;
  double verifyProgress = 0;
  bool _lastActionSucceeded = false;
  Completer<void>? _verificationWakeup;

  /// Balance before the reward — a late SSV credit is compared against this so
  /// the user can re-check without watching another ad.
  int _rewardBaseline = 0;
  bool _verifyTimedOut = false;
  bool _rechecking = false;

  /// Rolling 24h budget; null until the first status fetch lands.
  AdsRewardStatus? _rewardStatus;
  List<({String title, String time, String amount, bool positive})> _activity =
      const [];
  Timer? _capTimer;

  /// Payout the server will actually credit — never a hardcoded mirror.
  int get _rewardCoins => _rewardStatus?.coinsPerReward ?? 10;

  /// Anchor for the payout token's start point.
  final GlobalKey _ctaKey = GlobalKey();
  OverlayEntry? _coinEntry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AdService.instance.adsEnabledNotifier.addListener(_onAdsEnabled);
    if (AdService.adsEnabled) {
      _ads.preload();
    }
    unawaited(_loadCooldown());
    _checkCooldown();
    unawaited(_loadRewardStatus());
    unawaited(_loadActivity());
  }

  Future<void> _loadActivity() async {
    try {
      if (await Backend.currentUser() == null) return;
      final claims = await Backend.myClaims();
      if (!mounted) return;
      final rows = claims.take(5).map((c) {
        final name = c.productName.isEmpty ? 'Claimed item' : c.productName;
        return (
          title: 'Claimed $name',
          time: c.createdAt.length >= 10 ? c.createdAt.substring(0, 10) : '',
          amount: '-${c.cost}',
          positive: false,
        );
      }).toList();
      setState(() => _activity = rows);
    } catch (_) {
      // Optional activity list.
    }
  }

  /// Advisory budget check: disables the button at 0 so nobody watches an ad
  /// that the API's daily cap would drop. Failures never block the button.
  Future<void> _loadRewardStatus() async {
    try {
      if (await Backend.currentUser() == null) return;
      final status = await Backend.adsRewardStatus();
      if (!mounted) return;
      setState(() => _rewardStatus = status);
      if (status.atCap) {
        // A rolling window frees a slot at an arbitrary time; re-check so the
        // button does not stay dead while the user sits on this tab.
        _capTimer ??= Timer(const Duration(minutes: 5), () {
          _capTimer = null;
          if (mounted) unawaited(_loadRewardStatus());
        });
      } else {
        _capTimer?.cancel();
        _capTimer = null;
      }
    } catch (_) {
      // Network/API blip — keep the last known status.
    }
  }

  void _onAdsEnabled() {
    if (AdService.adsEnabled && mounted) {
      if (!_ads.ready) _ads.preload();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _endCeremony();
    WidgetsBinding.instance.removeObserver(this);
    AdService.instance.adsEnabledNotifier.removeListener(_onAdsEnabled);
    final wakeup = _verificationWakeup;
    if (wakeup != null && !wakeup.isCompleted) wakeup.complete();
    _ticker?.cancel();
    _capTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    _checkCooldown();

    // SSV can land while the app was backgrounded — check again instead of
    // leaving the "taking longer than usual" message up.
    if (_verifyTimedOut && !_rechecking) unawaited(_recheck());
    unawaited(_loadRewardStatus());

    // An ad click can temporarily move the user to Play Store. Wake the SSV
    // poll immediately on return instead of leaving the UI on "Verifying".
    final wakeup = _verificationWakeup;
    if (verifying && wakeup != null && !wakeup.isCompleted) wakeup.complete();
  }

  Future<void> _loadCooldown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt('earn_cooldown_until');
      if (ms != null) {
        final until = DateTime.fromMillisecondsSinceEpoch(ms);
        if (until.isAfter(DateTime.now())) {
          _cooldownUntil = until;
          _cooldownSpan = 30;
        } else {
          _cooldownUntil = null;
          await prefs.remove('earn_cooldown_until');
        }
      }
    } catch (_) {}
    if (mounted) _checkCooldown();
  }

  void _startCooldown([int seconds = 30]) {
    _cooldownUntil = DateTime.now().add(Duration(seconds: seconds));
    _cooldownSpan = seconds;
    SharedPreferences.getInstance().then((prefs) {
      prefs.setInt('earn_cooldown_until', _cooldownUntil!.millisecondsSinceEpoch);
    }).catchError((_) {});
    // _checkCooldown may create its own ticker; drop this one first so it is
    // never orphaned.
    _ticker?.cancel();
    _ticker = null;
    _checkCooldown();
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _checkCooldown();
    });
  }

  void _checkCooldown() {
    final until = _cooldownUntil;
    if (until == null) {
      if (_remainingCooldown != 0) setState(() => _remainingCooldown = 0);
      return;
    }
    final diff = until.difference(DateTime.now()).inSeconds;
    if (diff <= 0) {
      _cooldownUntil = null;
      _ticker?.cancel();
      _ticker = null;
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove('earn_cooldown_until');
      }).catchError((_) {});
      if (mounted) setState(() => _remainingCooldown = 0);
    } else {
      if (mounted && _remainingCooldown != diff) {
        setState(() => _remainingCooldown = diff);
      }
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        _checkCooldown();
      });
    }
  }

  /// Plays the standard rewarded ad; SSV credits the coins server-side.
  Future<void> _watchAd() async {
    if (_remainingCooldown > 0) return;

    final user = await Backend.currentUser();
    if (user == null) {
      setState(() => status = 'Sign in first.');
      return;
    }
    setState(() {
      busy = true;
      _lastActionSucceeded = false;
      _verifyTimedOut = false;
      status = 'Loading ad…';
    });

    // Let the Watch-button pointer sequence and route animation fully finish
    // before attaching a third-party fullscreen ad. This prevents the launch
    // tap from being interpreted as an accidental creative/CTA click by an
    // adapter that can present a cached ad immediately.
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    void onError(String e) {
      if (mounted) {
        setState(() {
          busy = false;
          status = e;
        });
      }
    }

    void onClosed() {
      // _verify keeps busy=true until verification finishes.
      if (mounted && status == 'Loading ad…') {
        setState(() {
          busy = false;
          status = 'Ad closed before a reward was earned.';
        });
        _startCooldown(15);
      }
    }

    try {
      await _ads.showRewardedWithFallback(
        userId: user.id,
        onEarned: (_) {
          if (AdUnits.useTestAds) {
            if (!mounted) return;
            setState(() {
              busy = false;
              status = 'Test ad completed. Test ads do not award coins.';
            });
            _startCooldown(30);
            return;
          }
          unawaited(_verify());
        },
        onError: onError,
        onClosed: onClosed,
      );
    } catch (e) {
      debugPrint('[EarnScreen] Ad exception: $e');
      if (mounted) {
        setState(() {
          busy = false;
          status = 'Unable to play ad right now. Please try again in a moment.';
        });
      }
    }
  }

  /// Called from onEarned (ad still on screen). Polls the profile until
  /// AdMob's SSV callback has credited the coins server-side.
  Future<void> _verify() async {
    if (!mounted || verifying) return;
    setState(() {
      verifying = true;
      verifyProgress = 0;
      _verifyTimedOut = false;
      status = 'Reward earned — verifying with server…';
    });
    _rewardBaseline = widget.coins;
    final before = _rewardBaseline;
    final deadline = DateTime.now().add(const Duration(seconds: 75));
    for (var i = 0; i < 23; i++) {
      await _waitForVerificationPoll();
      if (!mounted) return;

      // The request can be interrupted when an ad opens the Play Store.
      // Bound every poll so one suspended socket can never strand the UI.
      final now = await Backend.coins()
          .timeout(const Duration(seconds: 6), onTimeout: () => before)
          .catchError((_) => before);
      if (!mounted) return;
      setState(() {
        status = 'Verifying reward…';
        verifyProgress = (i + 1) / 23;
      });
      if (now > before) {
        try {
          await widget.onRefresh();
        } catch (_) {
          // Balance already refreshed by the poll — never strand `busy`.
        }
        if (mounted) {
          setState(() {
            verifying = false;
            busy = false;
            _verifyTimedOut = false;
            status = 'Coins added!';
          });
          _startCooldown(30);
          _celebrate();
          unawaited(_loadRewardStatus());
        }
        return;
      }
      if (DateTime.now().isAfter(deadline)) break;
    }
    if (mounted) {
      setState(() {
        verifying = false;
        busy = false;
        _verifyTimedOut = true;
        status =
            'Verification is taking longer than usual. Your coins will be added automatically once your reward is confirmed.';
      });
      _startCooldown(30);
      unawaited(_loadRewardStatus());
      // A late SSV credit must become visible without waiting for the next
      // ad — re-read the balance once after giving up.
      try {
        await widget.onRefresh();
      } catch (_) {
        // Balance stays on its last known value; Retry lives in the shell.
      }
    }
  }

  Future<void> _waitForVerificationPoll() async {
    final wakeup = Completer<void>();
    _verificationWakeup = wakeup;
    await Future.any<void>([
      Future<void>.delayed(const Duration(seconds: 2)),
      wakeup.future,
    ]);
    if (identical(_verificationWakeup, wakeup)) {
      _verificationWakeup = null;
    }
  }

  /// Second look after the 75 s window. SSV can land late, so this compares
  /// the balance against what it was when the reward was earned.
  Future<void> _recheck() async {
    if (_rechecking) return;
    setState(() {
      _rechecking = true;
      status = 'Checking your balance…';
    });
    final now = await Backend.coins()
        .timeout(const Duration(seconds: 6), onTimeout: () => _rewardBaseline)
        .catchError((_) => _rewardBaseline);
    if (!mounted) return;
    if (now > _rewardBaseline) {
      try {
        await widget.onRefresh();
      } catch (_) {
        // The pill catches up on the next shell refresh.
      }
      if (!mounted) return;
      setState(() {
        _rechecking = false;
        _verifyTimedOut = false;
        status = 'Coins added!';
      });
      _celebrate();
      unawaited(_loadRewardStatus());
      return;
    }
    setState(() {
      _rechecking = false;
      status =
          'Still not confirmed. Coins land automatically once the reward is verified — try again in a minute.';
    });
  }

  /// One gold token per verified payout: button → app-bar coin pill.
  /// Firing from `_verify` (not `build`) is what keeps it once-per-reward.
  void _celebrate() {
    if (!mounted) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    final size = MediaQuery.sizeOf(context);
    final box = _ctaKey.currentContext?.findRenderObject() as RenderBox?;
    var start = box != null && box.attached
        ? box.localToGlobal(box.size.center(Offset.zero))
        : Offset(size.width / 2, size.height - 160);
    if (!(Offset.zero & size).contains(start)) {
      start = Offset(size.width / 2, size.height - 160);
    }
    final end = Offset(
      size.width * 0.82,
      MediaQuery.paddingOf(context).top + 40,
    );

    _endCeremony();
    final entry = OverlayEntry(
      builder: (_) => FloatingCoin(
        from: start,
        to: end,
        label: '+$_rewardCoins',
        onLanded: () {
          _endCeremony();
          HapticFeedback.lightImpact();
        },
      ),
    );
    _coinEntry = entry;
    overlay.insert(entry);
  }

  void _endCeremony() {
    final entry = _coinEntry;
    if (entry == null) return;
    entry.remove();
    entry.dispose();
    _coinEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    final atCap = _rewardStatus?.atCap ?? false;
    final shownStatus = atCap && !busy && !verifying
        ? 'Daily limit reached (${_rewardStatus!.limit} ads / 24h). Coins unlock again as older rewards expire.'
        : status;
    final success =
        (status == 'Coins added!' || _lastActionSucceeded) && !atCap;
    final statusColor = success ? AppColors.green : AppColors.cyan;
    final inCooldown = _remainingCooldown > 0;
    final cooldownFill = _cooldownSpan <= 0
        ? 0.0
        : (_remainingCooldown / _cooldownSpan).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const SocialAppBar(title: 'Rewards'),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.huge,
        ),
        children: [
          _hero(inCooldown),
          const SizedBox(height: AppSpace.md),
          if (shownStatus.isNotEmpty) ...[
            _statusPanel(shownStatus, statusColor, success),
            const SizedBox(height: AppSpace.md),
          ],
          if (inCooldown) ...[
            _cooldownProgress(cooldownFill),
            const SizedBox(height: 6),
            Text(
              'Cooldown: ${_remainingCooldown}s remaining',
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(
                fontSize: 11,
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          const SizedBox(height: AppSpace.sm),
          Text(
            'HOW IT WORKS',
            style: AppText.label.copyWith(
              fontSize: 11,
              letterSpacing: 1.4,
              color: AppColors.textDim,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.09),
                  Colors.white.withValues(alpha: 0.03),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              children: [
                _stepRow(
                  '1',
                  'Watch an ad',
                  'One rewarded ad pays $_rewardCoins coins.',
                ),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                _stepRow(
                  '2',
                  'Verified automatically',
                  'SSV checks your reward before crediting.',
                ),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                _stepRow(
                  '3',
                  'Claim in Shop',
                  'Spend coins on license keys or direct APKs.',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            'MORE WAYS TO EARN',
            style: AppText.label.copyWith(
              fontSize: 11,
              letterSpacing: 1.4,
              color: AppColors.textDim,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.md,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.09),
                  Colors.white.withValues(alpha: 0.03),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Invite Friends',
                        style: AppText.subtitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '+5 coins per verified sign-up',
                        style: AppText.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.gold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                OutlinedButton(
                  onPressed: () {
                    final code = Backend.cachedUser?.referralCode ?? '';
                    if (code.isNotEmpty) {
                      Clipboard.setData(ClipboardData(text: code));
                      showAppToast(context, 'Referral code copied!');
                    } else {
                      showAppToast(
                        context,
                        'Sign in to get your referral code',
                        kind: AppDialogKind.confirm,
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: const Size(0, 34),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Copy Code',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          if (_activity.isNotEmpty) ...[
            const SizedBox(height: AppSpace.lg),
            Text(
              'RECENT ACTIVITY',
              style: AppText.label.copyWith(
                fontSize: 11,
                letterSpacing: 1.4,
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.09),
                    Colors.white.withValues(alpha: 0.03),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < _activity.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg,
                        vertical: AppSpace.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _activity[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.subtitle.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (_activity[i].time.isNotEmpty)
                                  Text(
                                    _activity[i].time,
                                    style: AppText.caption.copyWith(
                                      fontSize: 11,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Text(
                            _activity[i].amount,
                            style: AppText.figure.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _activity[i].positive
                                  ? AppColors.green
                                  : AppColors.textDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          Text(
            inCooldown
                ? 'Short cooldown between ads protects your reward eligibility.'
                : 'Rewards are server-verified before crediting to your balance.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(height: 1.5),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.md,
          ),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: KeyedSubtree(
            key: _ctaKey,
            child: _primaryAction(inCooldown, cooldownFill, atCap),
          ),
        ),
      ),
    );
  }

  // ---- hero -------------------------------------------------------------

  Widget _hero(bool inCooldown) {
    final used = _rewardStatus?.rewardsToday ?? 0;
    final limit = _rewardStatus?.limit ?? 0;
    final progress = (limit > 0 && limit < 1000)
        ? (used / limit).clamp(0.0, 1.0)
        : (inCooldown ? 0.5 : 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0.035),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'TOTAL BALANCE',
                      style: AppText.label.copyWith(
                        fontSize: 11,
                        letterSpacing: 1.4,
                        color: AppColors.textDim,
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    if (!inCooldown)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          'AD READY',
                          style: AppText.label.copyWith(
                            fontSize: 9,
                            letterSpacing: 0.8,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    groupDigits(widget.coins),
                    maxLines: 1,
                    style: AppText.figure.copyWith(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '+$_rewardCoins coins per ad · SSV verified',
                  style: AppText.caption.copyWith(color: AppColors.gold),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.md),
          SizedBox(
            width: 68,
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 68,
                  height: 68,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 5,
                    backgroundColor: AppColors.surfaceHigh,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.tiktokCoral,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+$_rewardCoins',
                      style: AppText.figure.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      'COINS',
                      style: AppText.label.copyWith(
                        fontSize: 8.5,
                        letterSpacing: 0.8,
                        color: AppColors.textDim,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- stats grid -------------------------------------------------------

  // ignore: unused_element
  Widget _statCard({required String value, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.bgSoft.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppText.figure.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.cyan,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppText.label.copyWith(
              fontSize: 9,
              color: AppColors.textDim,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cooldownProgress(double fill) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Container(
        height: 4,
        color: Colors.white.withValues(alpha: 0.08),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fill.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.cyan, Color(0xFF67E8F9), AppColors.gold],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.5),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- status -----------------------------------------------------------

  Widget _statusPanel(String text, Color statusColor, bool success) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: statusColor.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!verifying)
                Icon(
                  success
                      ? Icons.check_circle_rounded
                      : (busy
                            ? Icons.hourglass_top_rounded
                            : Icons.info_outline_rounded),
                  size: 17,
                  color: statusColor,
                ),
              if (!verifying) const SizedBox(width: AppSpace.sm + 2),
              Expanded(
                child: Text(
                  text,
                  style: AppText.body.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (_verifyTimedOut &&
              !verifying &&
              !(_rewardStatus?.atCap ?? false)) ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _rechecking ? null : _recheck,
                icon: _rechecking
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 16),
                label: Text(_rechecking ? 'Checking…' : 'Check again'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.cyan,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
          if (verifying) ...[
            const SizedBox(height: AppSpace.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: verifyProgress,
                minHeight: 3,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            const SizedBox(height: AppSpace.sm + 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Your coins will be added automatically once your reward is confirmed.',
                    style: AppText.caption.copyWith(
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Text(
                  '${(verifyProgress * 100).round()}%',
                  style: monoStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---- actions ----------------------------------------------------------

  Widget _primaryAction(bool inCooldown, double cooldownFill, bool atCap) {
    final disabled = busy || inCooldown || atCap;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: disabled ? null : () => _watchAd(),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.tiktokCoral,
          disabledBackgroundColor: AppColors.surfaceHigh,
          foregroundColor: Colors.white,
          disabledForegroundColor: AppColors.textDim,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: busy
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: AppSpace.sm + 2),
                Text(
                  status == 'Loading ad…' ? 'Loading ad…' : 'Verifying reward…',
                ),
              ],
            )
          : inCooldown
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.timer_outlined,
                  size: 17,
                  color: AppColors.textDim,
                ),
                const SizedBox(width: AppSpace.sm),
                const Text('Next ad in'),
                const SizedBox(width: AppSpace.xs + 2),
                Text(
                  '${_remainingCooldown}s',
                  style: monoStyle(fontWeight: FontWeight.w800),
                ),
              ],
            )
          : atCap
          ? const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.block, size: 18, color: AppColors.textDim),
                SizedBox(width: AppSpace.sm),
                Text('Daily limit reached'),
              ],
            )
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.play_arrow_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  const Text('Watch Rewarded Ad'),
                  const SizedBox(width: AppSpace.xs + 2),
                  Text(
                    '(+$_rewardCoins)',
                    style: monoStyle(
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }

  Widget _stepRow(String n, String title, String caption) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.6)),
            ),
            alignment: Alignment.center,
            child: Text(
              n,
              style: AppText.label.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.cyan,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.subtitle.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  caption,
                  style: AppText.caption.copyWith(fontSize: 10, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

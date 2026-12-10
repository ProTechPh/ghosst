import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

/// Accent per plan card, ordered from the shortest plan to the longest.
/// Deliberately no purple — the app palette is steel, cyan, amber, emerald.
const List<Color> _planAccents = [
  Color(0xFF94A3B8), // steel
  AppColors.primary, // cyan
  AppColors.gold, // amber
  AppColors.green, // emerald
];

/// Reference rate for the USD estimate beside each price. Payment is always
/// charged in PHP — refresh this when the peso moves meaningfully.
/// 1 USD = ₱64.13 (Dec 2026).
const double _phpPerUsd = 64.13;

String _intLabel(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (m) => ',',
);

String _usdLabel(int php) => '\$${(php / _phpPerUsd).toStringAsFixed(2)}';

/// Short promise printed above each card's feature list.
String _planBlurb(SubscriptionPlan plan) {
  if (plan.days <= 7) return 'Quick boost';
  if (plan.days <= 15) return 'Everyday unlock';
  if (plan.days <= 31) return 'Most popular';
  return 'Best value';
}

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _loading = true;
  UserSubscription? _subscription;
  List<SubscriptionPlan> _plans = const [];
  List<Map<String, dynamic>> _requests = const [];
  Map<String, dynamic> _paymentMethods = const {};
  String? _error;
  bool _submitting = false;
  String _submitStatus = '';

  bool get _hasPending => _requests.any((r) => r['status'] == 'pending');

  bool get _hasActive => _subscription?.isActive == true;
  String? _selectedPlanCode;
  String? _receiptPath;

  bool get _canSelectPlan => !_hasActive && !_hasPending && !_submitting;

  SubscriptionPlan? get _selectedPlan {
    for (final plan in _plans) {
      if (plan.code == _selectedPlanCode) return plan;
    }
    return null;
  }

  /// Best value plan of a month or less — the one we put the ribbon on.
  String? get _recommendedCode {
    if (_plans.isEmpty) return null;
    final shortTerm = _plans.where((p) => p.days <= 31).toList();
    final pool = shortTerm.isEmpty ? _plans : shortTerm;
    SubscriptionPlan? best;
    for (final plan in pool) {
      if (best == null || _perDay(plan) < _perDay(best)) best = plan;
    }
    return best?.code;
  }

  double _perDay(SubscriptionPlan plan) =>
      plan.days <= 0 ? double.infinity : plan.price / plan.days;

  /// Discount against the shortest plan's per-day rate.
  int _savingsPct(SubscriptionPlan plan) {
    if (_plans.length < 2) return 0;
    final base = _perDay(_plans.first);
    if (!base.isFinite || base <= 0) return 0;
    final pct = ((1 - _perDay(plan) / base) * 100).round();
    return pct > 0 ? pct : 0;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Backend.subscription();
      final reqs = await Backend.mySubscriptionRequests();
      final pm = await Backend.paymentMethods();
      if (!mounted) return;
      setState(() {
        _subscription = r.subscription;
        _plans = [...r.plans]..sort((a, b) => a.days.compareTo(b.days));
        if (_selectedPlan == null) _selectedPlanCode = null;
        _requests = reqs;
        _paymentMethods = pm;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pickReceipt() async {
    if (_hasActive || _hasPending) return;
    final picked = await FilePicker.platform.pickFiles(type: FileType.image);
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.first.path;
    if (path == null) return;
    setState(() {
      _submitting = true;
      _submitStatus = 'Uploading receipt…';
    });
    try {
      final uploaded = await Backend.uploadSubscriptionReceipt(path);
      if (!mounted) return;
      setState(() {
        _receiptPath = uploaded;
        _submitting = false;
        _submitStatus = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitStatus = 'Upload failed: $e';
      });
    }
  }

  Future<void> _submitRequest() async {
    if (_hasActive) {
      setState(() => _submitStatus = 'Active subscription already exists.');
      return;
    }
    if (_hasPending) {
      setState(() => _submitStatus = 'May pending request ka na.');
      return;
    }
    if (_selectedPlanCode == null || _receiptPath == null) {
      setState(
        () => _submitStatus = 'Choose a plan and upload a receipt first.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _submitStatus = 'Submitting request…';
    });
    try {
      await Backend.subscriptionRequest(
        planCode: _selectedPlanCode!,
        receiptPath: _receiptPath!,
      );
      await _load();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitStatus = 'Request submitted. Waiting for admin approval.';
        _selectedPlanCode = null;
        _receiptPath = null;
      });
      await widget.onRefresh?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitStatus = 'Submit failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const SocialAppBar(title: 'Ghosst Premium'),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: () async {
          await _load();
          await widget.onRefresh?.call();
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: Text(_error!, style: AppText.caption),
              ),
            _statusCard(),
            const SizedBox(height: AppSpace.lg),
            if (!_hasActive && !_loading && _plans.isEmpty) _plansUnavailable(),
            if (!_hasActive && _plans.isNotEmpty) ...[
              _planSection(),
              const SizedBox(height: AppSpace.xxl),
              _paymentSection(),
            ],
            if (_requests.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xl),
              Text(
                'REQUEST HISTORY',
                style: AppText.label.copyWith(
                  fontSize: 11,
                  letterSpacing: 1.4,
                  color: AppColors.textDim,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              ..._requests.map(_requestTile),
            ],
            if (!_hasActive) ...[
              const SizedBox(height: AppSpace.xl),
              _howToPay(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusCard() {
    final sub = _subscription;
    if (sub == null || !sub.isActive) {
      return const Column(
        children: [
          Text(
            'Upgrade your Ghosst',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.text,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Remove ads, earn daily coins automatically, and unlock priority drops.',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
        ],
      );
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.gold.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: AppColors.gold,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              sub.planLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.title.copyWith(fontSize: 16),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified,
                            size: 16,
                            color: AppColors.gold,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ghosst Premium Membership',
                        style: AppText.caption.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.green.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(radius: 3, backgroundColor: AppColors.green),
                      SizedBox(width: 5),
                      Text(
                        'ACTIVE',
                        style: TextStyle(
                          color: AppColors.green,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '+${sub.coinsPerDay}',
                        style: AppText.figure.copyWith(
                          color: AppColors.gold,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Coins / day',
                        style: AppText.caption.copyWith(fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 28, color: AppColors.border),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${sub.daysRemaining}',
                        style: AppText.figure.copyWith(
                          color: AppColors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Days left',
                        style: AppText.caption.copyWith(fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 28, color: AppColors.border),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        _formatDate(sub.endsAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.figure.copyWith(
                          color: AppColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Renews / Ends',
                        style: AppText.caption.copyWith(fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: 10,
            ),
            decoration: const BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(17)),
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 14,
                  color: AppColors.green,
                ),
                const SizedBox(width: 6),
                Text(
                  'Ad-free experience · Auto daily coins active',
                  style: AppText.caption.copyWith(
                    color: AppColors.text,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _plansUnavailable() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Row(
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: AppIcon.md,
              color: AppColors.textDim,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                'Plans are unavailable right now. Pull down to refresh.',
                style: AppText.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepHeader({
    required String eyebrow,
    required String title,
    required String subtitle,
  }) {
    return Column(
      children: [
        Text(eyebrow, style: AppText.label, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.sm),
        Text(
          title,
          style: AppText.headline.copyWith(fontSize: 22),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xs + 2),
        Text(subtitle, style: AppText.caption, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _planSection() {
    final recommended = _recommendedCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _plans.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.md),
          _PlanCard(
            plan: _plans[i],
            accent: _planAccents[i % _planAccents.length],
            selected: _selectedPlanCode == _plans[i].code,
            recommended: recommended == _plans[i].code,
            savingsPct: _savingsPct(_plans[i]),
            enabled: _canSelectPlan,
            onTap: () => setState(() => _selectedPlanCode = _plans[i].code),
          ),
        ],
      ],
    );
  }

  Widget _paymentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeader(
          eyebrow: 'STEP 2 OF 2 · PAYMENT',
          title: 'Pay and upload your receipt',
          subtitle: 'Your plan activates after the admin verifies the payment.',
        ),
        const SizedBox(height: AppSpace.lg),
        _requestCard(),
      ],
    );
  }

  Widget _requestCard() {
    final plan = _selectedPlan;
    final paymentLines = _paymentLines();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: AppColors.border),
              ),
              child: plan == null
                  ? Row(
                      children: [
                        const Icon(
                          Icons.touch_app_rounded,
                          size: AppIcon.sm,
                          color: AppColors.textDim,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Text(
                            'Pick a plan above to continue.',
                            style: AppText.caption,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(plan.label, style: AppText.subtitle),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₱${_intLabel(plan.price)}',
                                  style: AppText.figure.copyWith(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '≈ ${_usdLabel(plan.price)} USD',
                                  style: AppText.caption.copyWith(fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          '${_intLabel(plan.coinsPerDay)} coins/day · '
                          '${plan.days} days',
                          style: AppText.caption,
                        ),
                      ],
                    ),
            ),
            if (paymentLines != null) ...[
              const SizedBox(height: AppSpace.lg),
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: AppIcon.sm,
                    color: AppColors.textDim,
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Text('Send payment to', style: AppText.subtitle),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              paymentLines,
            ],
            const SizedBox(height: AppSpace.lg),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: (_submitting || _hasPending) ? null : _pickReceipt,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.text,
                  side: const BorderSide(color: AppColors.border),
                  shape: const StadiumBorder(),
                ),
                icon: Icon(
                  _receiptPath == null
                      ? Icons.upload_file_rounded
                      : Icons.check_circle_rounded,
                  size: AppIcon.sm,
                ),
                label: Text(
                  _receiptPath == null
                      ? 'Upload payment receipt'
                      : 'Receipt attached',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (_receiptPath != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  'Receipt image ready to submit.',
                  style: AppText.caption,
                ),
              ),
            if (_hasPending)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.md),
                child: Text(
                  'You already have a pending request. Please wait for approval before submitting again.',
                  style: AppText.caption,
                ),
              ),
            if (_submitStatus.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text(_submitStatus, style: AppText.caption),
              ),
            const SizedBox(height: AppSpace.lg),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                onPressed: (_submitting || _hasPending) ? null : _submitRequest,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFEFF3F4),
                  foregroundColor: const Color(0xFF0F1419),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  _submitting ? 'Submitting…' : 'Submit for approval',
                  style: const TextStyle(
                    fontSize: 14,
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

  Widget? _paymentLines() {
    final gcash = _paymentMethods['gcash'];
    final paypal = _paymentMethods['paypal'];
    final methods = (_paymentMethods['methods'] as List?) ?? const [];
    final rows = <Widget>[];

    if (gcash is Map) {
      final number = (gcash['number'] ?? '').toString();
      if (number.isNotEmpty) rows.add(_payLine('GCash', number));
    }
    if (paypal is Map) {
      final email = (paypal['email'] ?? '').toString();
      if (email.isNotEmpty) rows.add(_payLine('PayPal', email));
    }
    for (final method in methods) {
      if (method is! Map) continue;
      final name = (method['name'] ?? '').toString();
      final number = (method['number'] ?? '').toString();
      if (name.isEmpty || number.isEmpty) continue;
      final note = (method['note'] ?? '').toString();
      rows.add(_payLine(name, number));
      if (note.isNotEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 78, bottom: AppSpace.sm),
            child: Text(note, style: AppText.caption),
          ),
        );
      }
    }

    if (rows.isEmpty) return null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget _payLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 78, child: Text(label, style: AppText.caption)),
          Expanded(
            child: Text(value, style: AppText.figure.copyWith(fontSize: 13.5)),
          ),
        ],
      ),
    );
  }

  Widget _requestTile(Map<String, dynamic> r) {
    final raw = r['createdAt']?.toString() ?? '';
    final parsed = DateTime.tryParse(raw);
    final ph = parsed?.toUtc().add(const Duration(hours: 8));
    final formatted = ph == null
        ? raw
        : '${_monthName(ph.month)} ${ph.day}, ${ph.year} '
              '${ph.hour.toString().padLeft(2, '0')}:${ph.minute.toString().padLeft(2, '0')} (PH)';
    final status = (r['status'] ?? '').toString().toLowerCase();
    final (badgeColor, badgeLabel) = switch (status) {
      'approved' => (AppColors.green, 'APPROVED'),
      'rejected' => (AppColors.red, 'REJECTED'),
      _ => (AppColors.gold, status.isEmpty ? 'PENDING' : status.toUpperCase()),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (r['planCode'] ?? 'Plan').toString().toUpperCase(),
                  style: AppText.subtitle.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  formatted,
                  style: AppText.caption.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                color: badgeColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _monthName(int m) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return (m >= 1 && m <= 12) ? names[m - 1] : '';
  }

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final ph = parsed.toUtc().add(const Duration(hours: 8));
    return '${_monthName(ph.month)} ${ph.day}, ${ph.year} '
        '${ph.hour.toString().padLeft(2, '0')}:${ph.minute.toString().padLeft(2, '0')} (PH)';
  }

  Widget _howToPay() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How to subscribe', style: AppText.subtitle),
            const SizedBox(height: AppSpace.xs),
            Text(
              '1. Choose a plan above.\n'
              '2. Send the exact amount via GCash or PayPal.\n'
              '3. Upload a screenshot of the receipt.\n'
              '4. Wait for admin approval — the plan starts and daily coins begin.',
              style: AppText.caption,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              'The USD figure is a guide; the amount due is in PHP.',
              style: AppText.caption,
            ),
          ],
        ),
      ),
    );
  }
}

/// Netflix-style comparison card. The whole card is the tap target; the
/// footer pill only reflects the current selection.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.accent,
    required this.selected,
    required this.recommended,
    required this.savingsPct,
    required this.enabled,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final Color accent;
  final bool selected;
  final bool recommended;
  final int savingsPct;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final totalCoins = plan.coinsPerDay * plan.days;
    return AnimatedContainer(
      duration: kMotionStandard,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(),
                  _body(totalCoins),
                  _footer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.md,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 24,
            child: recommended
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: const Text(
                        'Popular',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: AppSpace.xs + 2),
          Row(
            children: [
              Expanded(child: Text(plan.label, style: AppText.title)),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: AppIcon.md,
                  color: accent,
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.xs,
            children: [
              Text(
                '₱${_intLabel(plan.price)}',
                style: AppText.figure.copyWith(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1,
                ),
              ),
              Text('/ ≈ ${_usdLabel(plan.price)}', style: AppText.caption),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (savingsPct > 0)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.sm,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                'Save $savingsPct%',
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                ),
              ),
            )
          else
            Text('One-time payment', style: AppText.caption),
        ],
      ),
    );
  }

  Widget _body(int totalCoins) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _planBlurb(plan).toUpperCase(),
            style: AppText.label.copyWith(
              color: accent,
              fontSize: 10,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: AppSpace.sm + 2),
          _feature('${_intLabel(plan.coinsPerDay)} coins every day'),
          _feature('No ads anywhere in the app'),
          _feature('${plan.days} days of access'),
          _feature('${_intLabel(totalCoins)} coins in total'),
        ],
      ),
    );
  }

  Widget _feature(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.check_rounded, size: AppIcon.sm, color: accent),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              text,
              style: AppText.caption.copyWith(
                color: AppColors.text.withValues(alpha: 0.88),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? accent
              : AppColors.surfaceHigh.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: selected ? accent : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(
                Icons.check_rounded,
                size: AppIcon.sm,
                color: Color(0xFF04212A),
              ),
              const SizedBox(width: AppSpace.xs),
            ],
            Text(
              selected ? 'Selected' : 'Choose plan',
              style: AppText.subtitle.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: selected ? const Color(0xFF04212A) : AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

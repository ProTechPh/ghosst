import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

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
  String? _error;
  bool _submitting = false;
  String _submitStatus = '';

  bool get _hasPending =>
      _requests.any((r) => r['status'] == 'pending');

  bool get _hasActive => _subscription?.isActive == true;
  String? _selectedPlanCode;
  String? _receiptPath;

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
      if (!mounted) return;
      setState(() {
        _subscription = r.subscription;
        _plans = r.plans;
        _requests = reqs;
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
      setState(() => _submitStatus = 'Choose a plan and upload a receipt first.');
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
      appBar: SocialAppBar(title: 'No Ads Subscription'),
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
            Text('Plans', style: AppText.subtitle),
            const SizedBox(height: AppSpace.sm),
            ..._plans.map(_planTile),
            const SizedBox(height: AppSpace.lg),
            if (_hasActive)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Text(
                    'You have an active subscription. No need to submit a request.',
                    style: AppText.caption,
                  ),
                ),
              )
            else
              _requestForm(),
            if (_requests.isNotEmpty) ...[
              const SizedBox(height: AppSpace.lg),
              Text('My requests', style: AppText.subtitle),
              const SizedBox(height: AppSpace.sm),
              ..._requests.map(_requestTile),
            ],
            const SizedBox(height: AppSpace.lg),
            _howToPay(),
          ],
        ),
      ),
    );
  }

  Widget _statusCard() {
    final sub = _subscription;
    if (sub == null || !sub.isActive) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('No active subscription', style: AppText.subtitle),
              const SizedBox(height: AppSpace.xs),
              Text(
                'Subscribe to remove ads and get daily coins automatically.',
                style: AppText.caption,
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Active: ${sub.planLabel}', style: AppText.subtitle),
            const SizedBox(height: AppSpace.xs),
            Text('${sub.coinsPerDay} coins / day', style: AppText.caption),
            const SizedBox(height: AppSpace.xs),
            Text('Ends: ${_formatDate(sub.endsAt)}', style: AppText.caption),
            const SizedBox(height: AppSpace.xs),
            Text('Days remaining: ${sub.daysRemaining}', style: AppText.caption),
          ],
        ),
      ),
    );
  }

  Widget _planTile(SubscriptionPlan plan) {
    final selected = _selectedPlanCode == plan.code;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      color: selected ? AppColors.surfaceHigh : null,
      child: ListTile(
        title: Text(plan.label),
        subtitle: Text('${plan.coinsPerDay} coins/day • ${plan.days} days'),
        trailing: Text('₱${plan.price}'),
        onTap: (_submitting || _hasPending)
            ? null
            : () => setState(() => _selectedPlanCode = plan.code),
      ),
    );
  }

  Widget _requestForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Request subscription', style: AppText.subtitle),
            const SizedBox(height: AppSpace.sm),
            Text(
              _selectedPlanCode == null
                  ? 'Select a plan above.'
                  : 'Selected: $_selectedPlanCode',
              style: AppText.caption,
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: (_submitting || _hasPending) ? null : _pickReceipt,
                    icon: const Icon(Icons.receipt_long),
                    label: Text(
                      _receiptPath == null ? 'Upload receipt' : 'Receipt uploaded',
                    ),
                  ),
                ),
              ],
            ),
            if (_receiptPath != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(_receiptPath!, style: AppText.caption),
              ),
            const SizedBox(height: AppSpace.sm),
            if (_hasPending)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text(
                  'You already have a pending request. Please wait for approval before submitting again.',
                  style: AppText.caption,
                ),
              ),
            if (_submitStatus.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text(_submitStatus, style: AppText.caption),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_submitting || _hasPending) ? null : _submitRequest,
                child: Text(_submitting ? 'Submitting…' : 'Submit request'),
              ),
            ),
          ],
        ),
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
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      child: ListTile(
        title: Text('${r['planCode']} — ${r['status']}'),
        subtitle: Text('Submitted: $formatted'),
      ),
    );
  }

  String _monthName(int m) {
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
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
              '2. Pay via GCash/PayPal (see the website).\n'
              '3. Upload the receipt here.\n'
              '4. Wait for admin approval. The subscription will be activated and daily coins will start.',
              style: AppText.caption,
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_dialogs.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

/// User's paid website orders fetched from `GET /v1/me/orders`.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.loader});

  final Future<List<WebsiteOrder>> Function()? loader;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const double _phpPerUsd = 57.5;

  List<WebsiteOrder> _orders = const [];
  bool _loading = true;
  bool _failed = false;
  String _filter = 'all';
  final Set<String> _revealed = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await (widget.loader ?? Backend.myOrders)();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<WebsiteOrder> get _filtered {
    if (_filter == 'all') return _orders;
    return _orders
        .where((o) => o.status.toLowerCase() == _filter)
        .toList(growable: false);
  }

  (String label, Color color) _statusMeta(String raw) {
    switch (raw.toLowerCase()) {
      case 'success':
        return ('Completed', AppColors.green);
      case 'pending':
        return ('Pending', AppColors.gold);
      case 'expired':
        return ('Expired', AppColors.red);
      case 'refunded':
        return ('Refunded', AppColors.cyan);
      default:
        return (raw.isEmpty ? 'Pending' : raw, AppColors.textDim);
    }
  }

  void _copyKey(String code) {
    if (code.isEmpty) return;
    HapticFeedback.lightImpact().ignore();
    Clipboard.setData(ClipboardData(text: code));
    showAppToast(context, 'License key copied!');
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: const SocialAppBar(title: 'My Orders'),
      body: Column(
        children: [
          // Liquid Glass Status Filter Strip
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              children: [
                for (final (id, label) in const [
                  ('all', 'All'),
                  ('success', 'Completed'),
                  ('pending', 'Pending'),
                  ('expired', 'Expired'),
                  ('refunded', 'Refunded'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _filter = id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: _filter == id
                                ? [
                                    Colors.white.withValues(alpha: 0.26),
                                    Colors.white.withValues(alpha: 0.10),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.08),
                                    Colors.white.withValues(alpha: 0.03),
                                  ],
                          ),
                          border: Border.all(
                            color: _filter == id
                                ? Colors.white.withValues(alpha: 0.36)
                                : Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: _filter == id
                                ? Colors.white
                                : Colors.white70,
                            fontSize: 12.5,
                            fontWeight: _filter == id
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _failed
                ? EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load orders',
                    message: 'Check your connection and try again.',
                    action: TextButton(
                      onPressed: _load,
                      child: const Text('Retry'),
                    ),
                  )
                : items.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders yet',
                    message:
                        'Paid keys you buy on ghossthub.com will appear here.',
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 32),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _orderCard(items[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(WebsiteOrder o) {
    final (statusLabel, statusColor) = _statusMeta(o.status);
    final usd = o.amount / _phpPerUsd;
    final revealed = _revealed.contains(o.id);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.095),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: o.imageUrl.isEmpty
                      ? Container(
                          color: AppColors.surfaceHigh,
                          child: const Icon(
                            Icons.vpn_key_rounded,
                            color: AppColors.gold,
                            size: 20,
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: o.imageUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: AppColors.surfaceHigh,
                            child: const Icon(
                              Icons.vpn_key_rounded,
                              color: AppColors.gold,
                              size: 20,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subtitle.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (o.duration.isNotEmpty) o.duration,
                        if (o.createdAt.isNotEmpty) o.createdAt.split(' ').first,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  color: statusColor.withValues(alpha: 0.14),
                  border: Border.all(color: statusColor.withValues(alpha: 0.34)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Order #${o.id}',
                style: AppText.caption.copyWith(fontSize: 12),
              ),
              const Spacer(),
              Text(
                '₱${o.amount.toStringAsFixed(0)} · ~\$${usd.toStringAsFixed(2)}',
                style: AppText.figure.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: AppColors.gold,
                ),
              ),
            ],
          ),
          if (o.keyCode.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LICENSE KEY',
                          style: TextStyle(
                            color: AppColors.textDim,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          revealed || o.keyCode.length <= 4
                              ? o.keyCode
                              : '••••-••••-${o.keyCode.substring(o.keyCode.length - 4)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: revealed ? 'Hide key' : 'Reveal key',
                    onPressed: () => setState(() {
                      if (!_revealed.remove(o.id)) _revealed.add(o.id);
                    }),
                    icon: Icon(
                      revealed
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18,
                      color: AppColors.textDim,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy key',
                    onPressed: () => _copyKey(o.keyCode),
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

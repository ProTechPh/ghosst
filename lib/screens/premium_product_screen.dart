import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../theme.dart';

/// Read-only version page, like the website's checkout.php: gallery, name,
/// description and details. "Buy" hands the product to ghossthub.com.
class PremiumProductScreen extends StatefulWidget {
  const PremiumProductScreen({
    super.key,
    required this.game,
    required this.product,
  });

  final String game;
  final ShopProduct product;

  @override
  State<PremiumProductScreen> createState() => _PremiumProductScreenState();
}

class _PremiumProductScreenState extends State<PremiumProductScreen> {
  static const double _phpPerUsd = 57.5;

  late ShopProduct _product = widget.product;
  bool _loading = true;
  bool _usd = false;
  bool _aboutExpanded = true;
  bool _detailsExpanded = false;
  int _selectedDurationIdx = 0;
  int _heroPage = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final product = await Backend.premiumProduct(widget.product.id);
      if (mounted) {
        final firstAvail = product.durations.indexWhere((d) => !d.soldOut);
        setState(() {
          _product = product;
          _selectedDurationIdx = firstAvail >= 0 ? firstAvail : 0;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('[Premium] details unavailable: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buy() async {
    final uri = Uri.tryParse(_product.url);
    if (uri == null || uri.host.isEmpty) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[Premium] could not open checkout: $e');
    }
  }

  String _toUsdLabel(String phpLabel) {
    final matches = RegExp(r'[\d,]+(?:\.\d+)?').allMatches(phpLabel).toList();
    if (matches.isEmpty) return phpLabel;
    final converted = matches.map((m) {
      final raw = m.group(0)!.replaceAll(',', '');
      final php = double.tryParse(raw) ?? 0;
      final usd = php / _phpPerUsd;
      return '\$${usd.toStringAsFixed(2)}';
    }).toList();
    if (converted.length >= 2) {
      return '${converted.first} – ${converted.last}';
    }
    return converted.first;
  }

  String _displayPrice(String phpLabel) =>
      _usd ? _toUsdLabel(phpLabel) : phpLabel;

  String _secondaryPrice(String phpLabel) =>
      _usd ? '≈ $phpLabel PHP' : '≈ ${_toUsdLabel(phpLabel)} USD';

  @override
  Widget build(BuildContext context) {
    final product = _product;
    final images = product.gallery.isNotEmpty
        ? product.gallery
        : (product.image.isEmpty ? const <String>[] : [product.image]);

    final hasDurations = product.durations.isNotEmpty;
    final safeIdx = hasDurations
        ? _selectedDurationIdx.clamp(0, product.durations.length - 1)
        : 0;
    final activePhpPrice = hasDurations
        ? product.durations[safeIdx].priceLabel
        : product.priceLabel;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 124),
            children: [
              // 1. Edge-to-edge Full-Bleed Hero Gallery
              SizedBox(
                height: 270,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (images.isEmpty)
                      Container(
                        color: AppColors.surface,
                        child: const Center(
                          child: Icon(
                            Icons.vpn_key_rounded,
                            size: 56,
                            color: AppColors.textDim,
                          ),
                        ),
                      )
                    else
                      PageView.builder(
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _heroPage = i),
                        itemBuilder: (_, i) => CachedNetworkImage(
                          imageUrl: images[i],
                          fit: BoxFit.cover,
                          memCacheWidth: 900,
                          placeholder: (_, _) =>
                              const ColoredBox(color: AppColors.surface),
                          errorWidget: (_, _, _) => const ColoredBox(
                            color: AppColors.surface,
                            child: Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: AppColors.textDim,
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Smooth bottom fade into pure OLED black
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.45, 1.0],
                            colors: [
                              Color(0x66000000),
                              Color(0x00000000),
                              Color(0xFF000000),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Top floating controls
                    SafeArea(
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black.withValues(alpha: 0.58),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => Navigator.of(context).pop(),
                                    child: const SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: Icon(
                                        Icons.arrow_back_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Currency Toggle (₱ PHP | $ USD)
                              Container(
                                height: 34,
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  color: Colors.black.withValues(alpha: 0.62),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _currencyBtn('₱ PHP', !_usd, () {
                                      setState(() => _usd = false);
                                    }),
                                    _currencyBtn('\$ USD', _usd, () {
                                      setState(() => _usd = true);
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (images.length > 1)
                      Positioned(
                        bottom: 14,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            color: Colors.black.withValues(alpha: 0.65),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Text(
                            '${_heroPage + 1} / ${images.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 2. Main Content
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Game + Platform + Stock Badges
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _pill(widget.game.toUpperCase(), AppColors.gold),
                        _pill(product.platformLabel, Colors.white70),
                        _pill('${product.stock} in stock', AppColors.green),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.name,
                      style: AppText.headline.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Price Row (Primary + International Secondary)
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(
                          _displayPrice(activePhpPrice),
                          style: AppText.figure.copyWith(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: AppColors.gold,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            _secondaryPrice(activePhpPrice),
                            style: const TextStyle(
                              color: AppColors.textDim,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // 3-Column Trust Strip (Liquid Glass)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.08),
                            Colors.white.withValues(alpha: 0.025),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.13),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _TrustBadge(
                            icon: Icons.bolt_rounded,
                            label: 'Instant Key',
                            color: AppColors.gold,
                          ),
                          _TrustBadge(
                            icon: Icons.verified_user_rounded,
                            label: 'Verified Safe',
                            color: AppColors.green,
                          ),
                          _TrustBadge(
                            icon: Icons.public_rounded,
                            label: 'Global Pay',
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 3. Duration Grid (Selectable)
                    if (_loading)
                      const Skeleton(height: 110, radius: 18)
                    else ...[
                      if (hasDurations) ...[
                        const Text(
                          'SELECT DURATION',
                          style: TextStyle(
                            color: AppColors.textDim,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 2.15,
                              ),
                          itemCount: product.durations.length,
                          itemBuilder: (_, i) {
                            final d = product.durations[i];
                            final selected = i == safeIdx;
                            return GestureDetector(
                              onTap: d.soldOut
                                  ? null
                                  : () =>
                                        setState(() => _selectedDurationIdx = i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: d.soldOut
                                        ? [
                                            Colors.white.withValues(alpha: 0.03),
                                            Colors.white.withValues(alpha: 0.01),
                                          ]
                                        : selected
                                        ? [
                                            AppColors.gold.withValues(
                                              alpha: 0.22,
                                            ),
                                            AppColors.gold.withValues(
                                              alpha: 0.06,
                                            ),
                                          ]
                                        : [
                                            Colors.white.withValues(alpha: 0.08),
                                            Colors.white.withValues(alpha: 0.025),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: d.soldOut
                                        ? Colors.white.withValues(alpha: 0.07)
                                        : selected
                                        ? AppColors.gold.withValues(alpha: 0.65)
                                        : Colors.white.withValues(alpha: 0.14),
                                    width: selected ? 1.4 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            d.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: d.soldOut
                                                  ? AppColors.textDim
                                                  : Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        if (d.soldOut)
                                          const Text(
                                            'OUT',
                                            style: TextStyle(
                                              color: AppColors.red,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _displayPrice(d.priceLabel),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: d.soldOut
                                            ? AppColors.textDim
                                            : AppColors.gold,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                      ],

                      // 4. Expandable About & Details Accordions
                      if (product.description.isNotEmpty) ...[
                        _expandableCard(
                          title: 'About this key',
                          icon: Icons.info_outline_rounded,
                          body: product.description,
                          expanded: _aboutExpanded,
                          onToggle: () => setState(
                            () => _aboutExpanded = !_aboutExpanded,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (product.details.isNotEmpty)
                        _expandableCard(
                          title: 'Specifications & Details',
                          icon: Icons.list_alt_rounded,
                          body: product.details,
                          expanded: _detailsExpanded,
                          onToggle: () => setState(
                            () => _detailsExpanded = !_detailsExpanded,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // 5. Floating Liquid Glass Buy Dock
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.14),
                      Colors.white.withValues(alpha: 0.045),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _usd ? 'EST. USD' : 'TOTAL',
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _displayPrice(activePhpPrice),
                          style: AppText.figure.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _buy,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                          ),
                          icon: const Icon(
                            CupertinoIcons.arrow_up_right,
                            size: 16,
                          ),
                          label: const Text(
                            'Buy on ghossthub.com',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _currencyBtn(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: active ? Colors.white.withValues(alpha: 0.22) : Colors.transparent,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.white60,
            fontSize: 11,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _expandableCard({
    required String title,
    required IconData icon,
    required String body,
    required bool expanded,
    required VoidCallback onToggle,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.085),
                Colors.white.withValues(alpha: 0.025),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: 17, color: AppColors.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textDim,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 200),
                crossFadeState: expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox(width: double.infinity),
                secondChild: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    body,
                    style: AppText.body.copyWith(
                      fontSize: 13.5,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  const _TrustBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

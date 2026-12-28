import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../services/youtube.dart';
import '../theme.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'claim_reveal.dart';

const _linkPattern = r'(?:https?://|www\.)[^\s<>"]+';

String _cleanLink(String raw) {
  var url = raw;
  while (url.isNotEmpty &&
      _trailingLinkPunctuation.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// Links found in a product description, in order and de-duplicated.
List<String> productLinks(String text) {
  final pattern = RegExp(_linkPattern, caseSensitive: false);
  final seen = <String>{};
  final links = <String>[];
  for (final match in pattern.allMatches(text)) {
    final url = _cleanLink(match.group(0) ?? '');
    if (url.length > 4 && seen.add(url.toLowerCase())) links.add(url);
  }
  return links;
}

const _trailingLinkPunctuation = '.,;:!?)]}\'"';

/// Full product page: image carousel, description, YouTube poster, claim CTA.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.coins,
    required this.stock,
    required this.onRefresh,
    this.owned = false,
  });

  final Product product;
  final int coins;

  /// Remaining stock (-1 = unknown, non-admin).
  final int stock;

  /// Refreshes the app's coin balance / store state after a claim.
  final Future<void> Function() onRefresh;

  /// True when the user already bought this product (app-store items are
  /// single-purchase — the CTA becomes "Download" instead of "Buy").
  final bool owned;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late int coins = widget.coins;
  bool claiming = false;

  /// Duration option currently picked on the chip row (key products with
  /// admin-defined options only — empty means the flat-cost claim).
  String _durationLabel = '';

  /// Parsed video id — drives the poster frame and the tap-to-play link.
  late final String? _ytId = youtubeId(widget.product.youtubeUrl);

  final Map<String, TapGestureRecognizer> _linkRecognizers = {};

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p.hasDurations) _durationLabel = p.durations.first.label;
    for (final link in productLinks(p.description)) {
      _linkRecognizers[link.toLowerCase()] = TapGestureRecognizer()
        ..onTap = () => _copyLink(link);
    }
  }

  /// Opens the video in the YouTube app (or browser).
  ///
  /// There used to be an in-app WebView player here. YouTube answers it with
  /// "Configuration error" on many devices and nothing the app can send
  /// satisfies it, so the poster frame plus the real app is the reliable path.
  Future<void> _openExternal() async {
    final id = _ytId;
    if (id == null) return;
    try {
      await launchUrl(
        Uri.parse('https://www.youtube.com/watch?v=$id'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // No handler available — the in-app player remains usable.
    }
  }

  Future<void> _copyLink(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    HapticFeedback.selectionClick().ignore();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Link copied')));
  }

  @override
  void dispose() {
    for (final recognizer in _linkRecognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  TextSpan _descriptionSpan(String text) {
    final pattern = RegExp(_linkPattern, caseSensitive: false);
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      final link = _cleanLink(match.group(0) ?? '');
      if (link.length <= 4) continue;
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: link,
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.primary.withValues(alpha: 0.55),
          ),
          recognizer: _linkRecognizers[link.toLowerCase()],
        ),
      );
      cursor = match.start + link.length;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return TextSpan(children: spans);
  }

  /// The duration option matching [_durationLabel] (first option when the
  /// label went stale), or null for flat-priced products.
  ProductDuration? _selectedDuration(Product p) {
    if (!p.hasDurations) return null;
    for (final d in p.durations) {
      if (d.label == _durationLabel) return d;
    }
    return p.durations.first;
  }

  Future<void> _claim() async {
    if (claiming) return;
    final p = widget.product;
    final sel = _selectedDuration(p);
    final duration = sel?.label ?? '';

    setState(() => claiming = true);
    final ok = await showClaimFlow(
      context: context,
      product: p,
      balanceBefore: coins,
      cost: sel?.cost ?? p.cost,
      kind: 'key',
      claim: () => Backend.claim(p.id, duration: duration),
    );
    if (!mounted) return;
    // New balance straight from the backend, then notify the shell.
    final c = await Backend.coins().catchError((_) => coins);
    if (!mounted) return;
    setState(() {
      coins = c;
      claiming = false;
    });
    await widget.onRefresh();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Key claimed — saved to My Purchases')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final sel = _selectedDuration(p);
    final cost = sel?.cost ?? p.cost;
    final affordable = coins >= cost;
    final outOfStock = p.isKey && widget.stock == 0;
    final canClaim = affordable && !outOfStock && !claiming;

    final label = outOfStock
        ? 'Out of stock'
        : affordable
        ? 'Claim key'
        : 'Not enough coins';

    return Scaffold(
      backgroundColor: Colors.black,
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          // 1. TikTok Shop Full-Bleed Hero Image + Floating Back Button
          Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: 320,
                child: p.imageIds.isEmpty
                    ? Container(
                        color: AppColors.surface,
                        child: Center(
                          child: Icon(
                            Icons.key_rounded,
                            color: AppColors.textDim.withValues(alpha: 0.45),
                            size: 64,
                          ),
                        ),
                      )
                    : PageView.builder(
                        itemCount: p.imageIds.length,
                        itemBuilder: (_, i) => CachedNetworkImage(
                          imageUrl: Backend.imageUrl(p.imageIds[i], width: 720),
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              const ColoredBox(color: AppColors.surface),
                        ),
                      ),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.65),
                              Colors.black.withValues(alpha: 0.42),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text(
                          'LICENSE KEY',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (p.imageIds.length > 1)
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${p.imageIds.length} photos',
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

          // 2. TikTok Shop Price & Title Block
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.black,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      groupDigits(cost),
                      style: const TextStyle(
                        color: AppColors.tiktokCoral,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      'coins',
                      style: TextStyle(
                        color: AppColors.tiktokCoral,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (p.claimedCount > 0)
                      Text(
                        '${groupDigits(p.claimedCount)} claimed',
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (p.isKey && widget.stock >= 0) ...[
                      if (p.claimedCount > 0)
                        const Text(
                          '  ·  ',
                          style: TextStyle(color: AppColors.textDim),
                        ),
                      Text(
                        outOfStock ? 'Sold out' : '${widget.stock} left',
                        style: TextStyle(
                          color: outOfStock ? AppColors.red : AppColors.green,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  p.name,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 12),
                // TikTok Shop Trust / Delivery Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: AppColors.green,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Instant Vault delivery · Verified license key',
                          style: TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- version / file size ---------------------------
                if (p.version.isNotEmpty || p.fileSize.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.sm + 2),
                  Wrap(
                    spacing: AppSpace.lg,
                    runSpacing: AppSpace.xs,
                    children: [
                      if (p.version.isNotEmpty)
                        _meta(Icons.tag_rounded, p.version),
                      if (p.fileSize.isNotEmpty)
                        _meta(
                          Icons.data_usage_rounded,
                          p.fileSize,
                          color: AppColors.cyan,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpace.lg),

                // ---- price / stock / type --------------------------
                _stats(cost: cost, outOfStock: outOfStock),

                // ---- description -----------------------------------
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'About this product'),
                if (p.description.trim().isEmpty)
                  Text(
                    'No description yet.',
                    style: AppText.body.copyWith(
                      height: 1.6,
                      color: AppColors.textDim,
                    ),
                  )
                else
                  Text.rich(
                    _descriptionSpan(p.description.trim()),
                    style: AppText.body.copyWith(
                      height: 1.6,
                      color: AppColors.text,
                    ),
                  ),

                // ---- youtube --------------------------------------
                if (_ytId != null) ...[
                  const SizedBox(height: AppSpace.xl),
                  const SectionHeader(title: 'Video'),
                  GlowCard(
                    padding: const EdgeInsets.all(6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.input + 2),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl:
                                  'https://i.ytimg.com/vi/$_ytId/hqdefault.jpg',
                              fit: BoxFit.cover,
                              // hqdefault is 480x360 native; decode no larger.
                              memCacheWidth: 480,
                              memCacheHeight: 360,
                              errorWidget: (context, url, error) =>
                                  const ColoredBox(color: Colors.black),
                            ),
                            const ColoredBox(color: Color(0x2E000000)),
                            Center(
                              child: Pressable(
                                scale: 0.94,
                                onTap: _openExternal,
                                child: Container(
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black.withValues(alpha: 0.62),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.24,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 34,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ] else if (p.youtubeUrl.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xl),
                  const SectionHeader(title: 'Video'),
                  GlowCard(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.link_off_rounded,
                          color: AppColors.gold,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpace.sm + 2),
                        Expanded(
                          child: Text(
                            'YouTube link not recognized. Use a video link like '
                            'https://youtu.be/… , https://www.youtube.com/watch?v=… '
                            'or https://www.youtube.com/shorts/…',
                            style: AppText.caption.copyWith(height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ---- duration options -----------------------------
                if (p.hasDurations) ...[
                  const SizedBox(height: AppSpace.xl),
                  const SectionHeader(title: 'Duration'),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (final d in p.durations)
                        _durationChip(
                          label: d.label,
                          cost: d.cost,
                          selected: d.label == (sel?.label ?? ''),
                          onTap: () => setState(() => _durationLabel = d.label),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: AppSpace.xl),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buyBar(
        cost: cost,
        affordable: affordable,
        outOfStock: outOfStock,
        canClaim: canClaim,
        label: label,
      ),
    );
  }

  /// Price / stock / type — mono figures between hairline rules.
  Widget _stats({
    required int cost,
    required bool outOfStock,
  }) {
    const type = 'KEY';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: StatCell(
              label: 'Price',
              value: groupDigits(cost),
              icon: Icons.monetization_on_rounded,
              color: AppColors.gold,
            ),
          ),
          if (widget.product.isKey && widget.stock >= 0) ...[
            _statDivider(),
            Expanded(
              child: StatCell(
                label: 'In stock',
                value: groupDigits(widget.stock),
                color: outOfStock ? AppColors.red : AppColors.green,
              ),
            ),
          ],
          _statDivider(),
          Expanded(
            child: StatCell(
              label: 'Type',
              value: type,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }

  /// Version / file size — technical metadata, mono, never body copy.
  Widget _meta(IconData icon, String value, {Color? color}) {
    final tone = color ?? AppColors.textDim;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: tone.withValues(alpha: 0.85)),
        const SizedBox(width: AppSpace.xs + 1),
        Text(
          value,
          style: monoStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: tone,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _statDivider() {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      color: Colors.white.withValues(alpha: 0.06),
    );
  }

  /// Sticky purchase bar: price on the left, CTA on the right.
  Widget _buyBar({
    required int cost,
    required bool affordable,
    required bool outOfStock,
    required bool canClaim,
    required String label,
  }) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.13),
              Colors.white.withValues(alpha: 0.04),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.20),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            AppSpace.md,
          ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!affordable && !outOfStock) ...[
                    Text(
                      'Watch ads on the Earn tab to get ${cost - coins} more coins.',
                      style: AppText.caption,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpace.sm),
                  ],
                  Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'PRICE',
                            style: AppText.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.monetization_on_rounded,
                                size: 17,
                                color: AppColors.gold,
                              ),
                              const SizedBox(width: AppSpace.xs),
                              Text(
                                groupDigits(cost),
                                style: AppText.figure.copyWith(
                                  fontSize: 19,
                                  color: AppColors.gold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: FilledButton(
                            onPressed: canClaim ? _claim : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.tiktokCoral,
                              disabledBackgroundColor: AppColors.surfaceHigh,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            child: claiming
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
  }

  /// Selectable duration chip — mono cost, gold price tone.
  Widget _durationChip({
    required String label,
    required int cost,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Pressable(
      scale: 0.97,
      onTap: onTap,
      child: AnimatedContainer(
        duration: kMotionStandard,
        curve: kPremiumCurve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.tiktokCoral.withValues(alpha: 0.12)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.tiktokCoral : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppColors.text,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: AppColors.tiktokCoral,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '${groupDigits(cost)} coins',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.tiktokCoral : AppColors.textDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

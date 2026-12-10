import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../services/youtube.dart';
import '../theme.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'claim_reveal.dart';
import 'download_screen.dart';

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

  /// Ownership mirrored locally. [ProductDetailScreen.owned] is a snapshot
  /// taken when this route was pushed and never updates, so a completed
  /// purchase used to leave a live "Buy" button under the buyer's thumb —
  /// one more tap meant a second charge.
  late bool _owned = widget.owned;

  /// Duration option currently picked on the chip row (key products with
  /// admin-defined options only — empty means the flat-cost claim).
  String _durationLabel = '';

  /// Parsed video id — drives the poster frame and the tap-to-play link.
  late final String? _ytId = youtubeId(widget.product.youtubeUrl);

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p.hasDurations) _durationLabel = p.durations.first.label;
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

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProductDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only ever moves towards owned — a stale parent snapshot must not undo
    // a purchase this screen already recorded.
    if (widget.owned && !_owned) _owned = true;
  }

  /// URL from an earlier purchase (owned products never re-spend coins).
  Future<Claim?> _ownedClaim() async {
    try {
      final claims = await Backend.myClaims();
      for (final c in claims) {
        if (c.productId == widget.product.id && c.downloadUrl.isNotEmpty) {
          return c;
        }
      }
    } catch (_) {
      // Fall through — the admin can re-check the link if nothing is found.
    }
    return null;
  }

  Future<void> _openDownload() async {
    final p = widget.product;
    var url = _lastUrl;
    var sha = _lastSha;
    if (url.isEmpty) {
      final c = await _ownedClaim();
      url = c?.downloadUrl ?? '';
      sha = c?.sha256;
    }
    if (url.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download link not available yet')),
        );
      }
      return;
    }
    _lastUrl = url;
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DownloadScreen(
          url: url,
          title: p.name,
          kind: p.isApk ? 'apk' : 'file',
          version: p.version,
          fileSize: p.fileSize,
          preferredName: p.isApk ? '${p.name}.apk' : '',
          imageUrl: Backend.productThumbUrl(p.imageIds),
          youtubeUrl: p.youtubeUrl,
          sha256: sha,
        ),
      ),
    );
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

  /// URL of the most recent successful unlock (fresh link on every claim —
  /// `Backend.claimApp` returns the current MediaFire URL).
  String _lastUrl = '';

  /// Checksum that came with [_lastUrl], when the server published one.
  String? _lastSha;

  Future<void> _claim() async {
    if (claiming) return;
    final p = widget.product;
    final isApp = p.isDownloadable;
    final sel = _selectedDuration(p);
    final duration = sel?.label ?? '';

    setState(() => claiming = true);
    final ok = await showClaimFlow(
      context: context,
      product: p,
      balanceBefore: coins,
      cost: sel?.cost ?? p.cost,
      kind: isApp ? 'app' : 'key',
      claim: () async {
        if (!isApp) {
          return Backend.claim(p.id, duration: duration);
        }
        final res = await Backend.claimApp(p.id);
        _lastUrl = res.url;
        _lastSha = res.sha256;
        return res.url;
      },
    );
    if (!mounted) return;
    // New balance straight from the backend, then notify the shell.
    final c = await Backend.coins().catchError((_) => coins);
    if (!mounted) return;
    setState(() {
      coins = c;
      claiming = false;
      // Flip before the first await: the CTA can never be "Buy" again for
      // something the server just charged for.
      if (ok && isApp) _owned = true;
    });
    await widget.onRefresh();
    if (!mounted) return;
    if (ok) {
      if (isApp) {
        if (_lastUrl.isEmpty) {
          // Defensive only — the claim already succeeded, so read the link
          // back from the existing purchase instead of charging again.
          final c = await _ownedClaim();
          _lastUrl = c?.downloadUrl ?? '';
          _lastSha = c?.sha256;
        }
        if (!mounted) return;
        if (_lastUrl.isNotEmpty) await _openDownload();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unlocked — download anytime from My Purchases'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Key claimed — saved to My Purchases')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final isApp = p.isDownloadable;
    final isOwned = isApp && _owned;
    final sel = _selectedDuration(p);
    final cost = sel?.cost ?? p.cost;
    final affordable = coins >= cost;
    final outOfStock = p.isKey && widget.stock == 0;
    final canClaim = isOwned
        ? !claiming
        : affordable && !outOfStock && !claiming;

    final label = isOwned
        ? 'Download'
        : outOfStock
        ? 'Out of stock'
        : affordable
        ? isApp
              ? 'Buy & download'
              : 'Claim key'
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
                            p.isKey
                                ? Icons.key_rounded
                                : p.isApk
                                ? Icons.android_rounded
                                : Icons.insert_drive_file_rounded,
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
                        child: Text(
                          p.isApk
                              ? 'APK'
                              : p.isFile
                              ? 'FILE'
                              : 'LICENSE KEY',
                          style: const TextStyle(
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
                      Expanded(
                        child: Text(
                          isApp
                              ? 'Instant MediaFire link · Re-download anytime'
                              : 'Instant Vault delivery · Verified license key',
                          style: const TextStyle(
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
                _stats(cost: cost, outOfStock: outOfStock, isApp: isApp),

                // ---- description -----------------------------------
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'About this product'),
                Text(
                  p.description.trim().isEmpty
                      ? 'No description yet.'
                      : p.description.trim(),
                  style: AppText.body.copyWith(
                    height: 1.6,
                    color: p.description.trim().isEmpty
                        ? AppColors.textDim
                        : AppColors.text,
                  ),
                ),

                // ---- youtube --------------------------------------
                if (_ytId != null) ...[
                  const SizedBox(height: AppSpace.xl),
                  SectionHeader(title: p.isDownloadable ? 'Tutorial' : 'Video'),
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
                  SectionHeader(title: p.isDownloadable ? 'Tutorial' : 'Video'),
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

                // ---- purchase note --------------------------------
                if (isApp && !isOwned) ...[
                  const SizedBox(height: AppSpace.xl),
                  Container(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 15,
                          color: AppColors.textDim,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Text(
                            'One purchase — you can re-download it any time from '
                            'My Purchases.',
                            style: AppText.caption,
                          ),
                        ),
                      ],
                    ),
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
        isOwned: isOwned,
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
    required bool isApp,
  }) {
    final type = widget.product.isApk
        ? 'APK'
        : widget.product.isFile
        ? 'FILE'
        : 'KEY';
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
              color: isApp ? AppColors.cyan : AppColors.text,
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
    required bool isOwned,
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
                  if (!isOwned && !affordable && !outOfStock) ...[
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
                            isOwned ? 'OWNED' : 'PRICE',
                            style: AppText.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          if (isOwned)
                            Text(
                              'Ready',
                              style: AppText.subtitle.copyWith(
                                color: AppColors.cyan,
                              ),
                            )
                          else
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
                            onPressed: canClaim || isOwned
                                ? () {
                                    if (isOwned) {
                                      _openDownload();
                                    } else {
                                      _claim();
                                    }
                                  }
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: isOwned
                                  ? AppColors.primary
                                  : AppColors.tiktokCoral,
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
                                      if (isOwned) ...[
                                        const Icon(
                                          Icons.download_rounded,
                                          size: 17,
                                        ),
                                      const SizedBox(width: AppSpace.sm - 1),
                                    ],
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

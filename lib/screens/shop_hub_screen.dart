import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../skeleton.dart';
import '../theme.dart';
import '../x_icons.dart';
import 'leaderboard_screen.dart';
import 'orders_screen.dart';
import 'premium_product_screen.dart';
import 'product_detail.dart';

class ShopHubScreen extends StatefulWidget {
  const ShopHubScreen({
    super.key,
    required this.coins,
    required this.onRefresh,
    required this.onOpenEarn,
    required this.onOpenStore,
    required this.onOpenKeys,
    required this.onOpenTutorials,
    required this.onOpenWallet,
    this.onOpenSubscription,
    this.loadProducts,
    this.loadClaims,
  });

  final int coins;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenEarn;
  final VoidCallback onOpenStore;
  final VoidCallback onOpenKeys;
  final VoidCallback onOpenTutorials;
  final VoidCallback onOpenWallet;
  final VoidCallback? onOpenSubscription;
  final Future<List<Product>> Function()? loadProducts;
  final Future<List<Claim>> Function()? loadClaims;

  @override
  State<ShopHubScreen> createState() => _ShopHubScreenState();
}

class _ShopHubScreenState extends State<ShopHubScreen> {
  List<Product> _products = const [];
  List<Claim> _claims = const [];
  List<ShopGame> _paidGames = const [];
  bool _loading = true;
  bool _productsFailed = false;
  String _category = 'All';
  String _selectedGame = 'All';
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _productsFailed = false;
    });
    unawaited(_loadPaidGames());
    final results = await Future.wait<Object?>([
      (widget.loadProducts ?? Backend.products)()
          .then<List<Product>>((value) => value)
          .catchError((Object _) {
            _productsFailed = true;
            return <Product>[];
          }),
      (widget.loadClaims ?? Backend.myClaims)()
          .then<List<Claim>>((value) => value)
          .catchError((Object _) => <Claim>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _products = results[0] as List<Product>;
      _claims = results[1] as List<Claim>;
      _loading = false;
    });
  }

  Future<void> _loadPaidGames() async {
    try {
      final games = await Backend.premiumShop();
      if (mounted) setState(() => _paidGames = games);
    } catch (_) {
      // Optional: never block the coin shop.
    }
  }

  List<Product> get _filteredProducts {
    final q = _query.trim().toLowerCase();
    final filtered = _products.where((p) {
      if (_category == 'Keys' && !p.isKey) return false;
      if (_category == 'APKs' && p.isKey) return false;
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    if (_category == 'Top Claimed') {
      filtered.sort((a, b) => b.claimedCount.compareTo(a.claimedCount));
    }
    return filtered;
  }

  Future<void> _openProduct(Product p) async {
    final owned = _claims.any((c) => c.productId == p.id);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          product: p,
          coins: widget.coins,
          stock: -1,
          onRefresh: widget.onRefresh,
          owned: owned,
        ),
      ),
    );
    if (mounted) {
      await widget.onRefresh();
      await _load();
    }
  }

  String _compactCoins(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredProducts;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // TikTok Shop Sticky Search Header + Category Strip
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.sm,
                AppSpace.md,
                0,
              ),
              decoration: const BoxDecoration(
                color: Colors.black,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.only(left: 14, right: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(alpha: 0.11),
                                Colors.white.withValues(alpha: 0.04),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                size: 17,
                                color: AppColors.textDim,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (v) => setState(() => _query = v),
                                  style: AppText.body.copyWith(fontSize: 13),
                                  decoration: const InputDecoration(
                                    hintText: 'Search Ghosst Shop...',
                                    hintStyle: TextStyle(
                                      color: AppColors.textDim,
                                      fontSize: 12.5,
                                    ),
                                    isDense: true,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.tiktokCoral,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: const Text(
                                  'Search',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // My Keys Shortcut with Count Badge
                      GestureDetector(
                        key: const ValueKey('shop-open-keys'),
                        onTap: widget.onOpenKeys,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: 0.15),
                                    Colors.white.withValues(alpha: 0.05),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: const Center(
                                child: XIcon(
                                  XIconKind.key,
                                  size: 17,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (_claims.isNotEmpty)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.tiktokCoral,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                  child: Text(
                                    '${_claims.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Liquid Glass Category Strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final cat in const [
                          'All',
                          'Free',
                          'Paid',
                          'Keys',
                          'APKs',
                          'Top Claimed',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _category = cat),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: _category == cat
                                        ? [
                                            Colors.white.withValues(
                                              alpha: 0.26,
                                            ),
                                            Colors.white.withValues(
                                              alpha: 0.10,
                                            ),
                                          ]
                                        : [
                                            Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                            Colors.white.withValues(
                                              alpha: 0.03,
                                            ),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: _category == cat
                                        ? Colors.white.withValues(alpha: 0.36)
                                        : Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Text(
                                  cat == 'All' ? 'For You' : cat,
                                  style: TextStyle(
                                    color: _category == cat
                                        ? Colors.white
                                        : Colors.white70,
                                    fontSize: 12.5,
                                    fontWeight: _category == cat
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
                ],
              ),
            ),

            // Scrollable TikTok Shop Body
            Expanded(
              child: RefreshIndicator(
                color: AppColors.tiktokCoral,
                backgroundColor: AppColors.surface,
                onRefresh: () async {
                  await widget.onRefresh();
                  await _load();
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.md,
                    AppSpace.md,
                    AppSpace.md,
                    AppSpace.xxl,
                  ),
                  children: [
                    // TikTok Shop 4-Icon Quick Utility Bar
                    Container(
                      key: const ValueKey('shop-coin-hero'),
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.md,
                        horizontal: AppSpace.xs,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.10),
                            Colors.white.withValues(alpha: 0.04),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          _QuickShortcut(
                            xIcon: XIconKind.play,
                            label: 'Earn',
                            iconBg: AppColors.tiktokCoral,
                            iconColor: Colors.white,
                            onTap: widget.onOpenEarn,
                          ),
                          _QuickShortcut(
                            textBadge: '#1',
                            label: 'Ranks',
                            iconBg: AppColors.surfaceHigh,
                            iconColor: AppColors.gold,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LeaderboardScreen(),
                              ),
                            ),
                          ),
                          _QuickShortcut(
                            textBadge: '₱',
                            label: 'Orders',
                            iconBg: AppColors.surfaceHigh,
                            iconColor: AppColors.gold,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const OrdersScreen(),
                              ),
                            ),
                          ),
                          _QuickShortcut(
                            xIcon: XIconKind.key,
                            label: 'My Keys',
                            iconBg: AppColors.surfaceHigh,
                            iconColor: AppColors.text,
                            onTap: widget.onOpenKeys,
                          ),
                          _QuickShortcut(
                            xIcon: XIconKind.download,
                            label: 'My Apps',
                            iconBg: AppColors.surfaceHigh,
                            iconColor: AppColors.text,
                            onTap: widget.onOpenKeys,
                          ),
                          _QuickShortcut(
                            xIcon: XIconKind.book,
                            label: 'Guides',
                            iconBg: AppColors.surfaceHigh,
                            iconColor: AppColors.text,
                            onTap: widget.onOpenTutorials,
                          ),
                        ],
                      ),
                    ),
                    if (widget.onOpenSubscription != null) ...[
                      const SizedBox(height: AppSpace.sm),
                      Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: AppColors.gold,
                              size: 18,
                            ),
                          ),
                          title: const Text(
                            'Ghosst Premium',
                            style: AppText.subtitle,
                          ),
                          subtitle: const Text(
                            'No ads + bonus coins',
                            style: AppText.caption,
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: const Text(
                              'Upgrade',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          onTap: widget.onOpenSubscription,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.md),

                    // Paid Keys (Website Store with Game Category Selection -> 1-tap to product)
                    if (_paidGames.isNotEmpty &&
                        (_category == 'All' || _category == 'Paid')) ...[
                      Row(
                        children: [
                          const Text(
                            'PAID KEYS',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'ghossthub.com',
                            style: AppText.caption.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Game Category Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final gName in [
                              'All',
                              for (final g in _paidGames) g.name,
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedGame = gName),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: _selectedGame == gName
                                            ? [
                                                AppColors.gold.withValues(
                                                  alpha: 0.28,
                                                ),
                                                AppColors.gold.withValues(
                                                  alpha: 0.10,
                                                ),
                                              ]
                                            : [
                                                Colors.white.withValues(
                                                  alpha: 0.08,
                                                ),
                                                Colors.white.withValues(
                                                  alpha: 0.03,
                                                ),
                                              ],
                                      ),
                                      border: Border.all(
                                        color: _selectedGame == gName
                                            ? AppColors.gold.withValues(
                                                alpha: 0.55,
                                              )
                                            : Colors.white.withValues(
                                                alpha: 0.14,
                                              ),
                                      ),
                                    ),
                                    child: Text(
                                      gName == 'All' ? 'All Games' : gName,
                                      style: TextStyle(
                                        color: _selectedGame == gName
                                            ? AppColors.gold
                                            : Colors.white70,
                                        fontSize: 12,
                                        fontWeight: _selectedGame == gName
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
                      const SizedBox(height: 10),
                      Builder(
                        builder: (context) {
                          final q = _query.trim().toLowerCase();
                          final entries = <({ShopGame game, ShopProduct prod})>[
                            for (final g in _paidGames)
                              if (_selectedGame == 'All' ||
                                  g.name == _selectedGame)
                                for (final p in g.products)
                                  if (q.isEmpty ||
                                      p.name.toLowerCase().contains(q) ||
                                      g.name.toLowerCase().contains(q))
                                    (game: g, prod: p),
                          ];
                          if (entries.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'No paid keys for this game',
                                  style: AppText.caption,
                                ),
                              ),
                            );
                          }
                          Widget buildPaidCard(
                            ({ShopGame game, ShopProduct prod}) e,
                          ) {
                            final img = e.prod.image.isNotEmpty
                                ? e.prod.image
                                : e.game.image;
                            return GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PremiumProductScreen(
                                    game: e.game.name,
                                    product: e.prod,
                                  ),
                                ),
                              ),
                              child: Container(
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      AppColors.gold.withValues(alpha: 0.14),
                                      Colors.white.withValues(alpha: 0.03),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: AppColors.gold.withValues(
                                      alpha: 0.34,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          img.isEmpty
                                              ? _imagePlaceholder()
                                              : CachedNetworkImage(
                                                  imageUrl: img,
                                                  fit: BoxFit.cover,
                                                  errorWidget: (_, _, _) =>
                                                      _imagePlaceholder(),
                                                ),
                                          Positioned(
                                            top: 8,
                                            left: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(
                                                  alpha: 0.75,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                e.game.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: AppColors.gold,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            e.prod.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.subtitle.copyWith(
                                              fontSize: 12.5,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            e.prod.priceLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppColors.gold,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          if (_category == 'Paid') {
                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 10,
                                    crossAxisSpacing: 10,
                                    childAspectRatio: 0.82,
                                  ),
                              itemCount: entries.length,
                              itemBuilder: (_, i) => buildPaidCard(entries[i]),
                            );
                          }
                          return SizedBox(
                            height: 184,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: entries.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (_, i) => SizedBox(
                                width: 158,
                                child: buildPaidCard(entries[i]),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpace.lg),
                    ],

                    // Free / Coin Products Section Header
                    if (_category != 'Paid') ...[
                      Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'FREE KEYS & APPS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.green,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Claim with Coins',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Products Grid
                    if (_category == 'Paid')
                      const SizedBox.shrink()
                    else if (_loading)
                      const ShopGridSkeleton()
                    else if (_productsFailed)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpace.xl),
                        child: Center(
                          child: Text(
                            'Could not load products',
                            style: AppText.caption,
                          ),
                        ),
                      )
                    else if (items.isEmpty)
                      const EmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'No products found',
                        message: 'Try another category or search term.',
                      )
                    else
                      GridView.builder(
                        key: const ValueKey('shop-featured-grid'),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.72,
                            ),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final product = items[index];
                          final imageUrl = Backend.productThumbUrl(
                            product.imageIds,
                          );
                          return Container(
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
                                color: Colors.white.withValues(alpha: 0.15),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => unawaited(_openProduct(product)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        imageUrl.isEmpty
                                            ? _imagePlaceholder()
                                            : CachedNetworkImage(
                                                imageUrl: imageUrl,
                                                fit: BoxFit.cover,
                                                placeholder: (_, _) =>
                                                    _imagePlaceholder(),
                                                errorWidget: (_, _, _) =>
                                                    _imagePlaceholder(),
                                              ),
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.72,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              product.isApk
                                                  ? 'APK'
                                                  : product.isFile
                                                  ? 'FILE'
                                                  : 'KEY',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: AppText.subtitle.copyWith(
                                            fontSize: 12.5,
                                            height: 1.25,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                              color: AppColors.tiktokCoral
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Text(
                                            product.isDownloadable
                                                ? 'Direct File'
                                                : 'Instant Key',
                                            style: const TextStyle(
                                              color: AppColors.tiktokCoral,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_compactCoins(product.claimedCount > 0 ? product.claimedCount : _claims.where((c) => c.productId == product.id).length)} claimed',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.caption.copyWith(
                                            fontSize: 10.5,
                                            color: AppColors.textDim,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              groupDigits(product.cost),
                                              style: AppText.figure.copyWith(
                                                color: AppColors.tiktokCoral,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            const SizedBox(width: 3),
                                            const Text(
                                              'coins',
                                              style: TextStyle(
                                                color: AppColors.tiktokCoral,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => const ColoredBox(
    color: AppColors.surfaceHigh,
    child: Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.textDim,
        size: 28,
      ),
    ),
  );
}

class _QuickShortcut extends StatelessWidget {
  const _QuickShortcut({
    this.xIcon,
    this.textBadge,
    required this.label,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  final XIconKind? xIcon;
  final String? textBadge;
  final String label;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.input),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: textBadge != null
                    ? Text(
                        textBadge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.figure.copyWith(
                          color: iconColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : XIcon(xIcon!, size: 17, color: iconColor),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: AppColors.text,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart';
import '../arcade.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/ad_service.dart';
import '../services/worker_backend.dart';
import '../services/distribution.dart';
import '../social_shell.dart';
import '../theme.dart';
import 'premium_game_screen.dart';
import 'product_detail.dart';
import 'tutorials_screen.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    required this.coins,
    required this.onRefresh,
    this.active = true,
    this.noAds = false,
    this.onOpenWallet,
    this.onGoToEarn,
  });

  final int coins;
  final Future<void> Function() onRefresh;

  /// Whether this tab is the currently visible one (see didUpdateWidget).
  final bool active;

  /// When true, all sponsored ads are suppressed (active subscription).
  final bool noAds;

  /// Opens the wallet (coin balance card).
  final VoidCallback? onOpenWallet;

  /// Jumps to the Earn tab.
  final VoidCallback? onGoToEarn;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  List<Product> products = [];

  /// Website premium games (₱). Read-only - taps open a game page, buying
  /// finishes on ghossthub.com.
  List<ShopGame> premium = const [];
  bool _premiumLoading = true;

  /// Top coin holders leaderboard from backend API.
  List<LeaderboardEntry> _leaderboard = const [];
  bool _leaderboardLoading = true;

  /// Latest tutorials from the website CMS — shown on the home shelf.
  List<Tutorial> _tutorials = const [];
  Map<String, int> stock = {};
  bool loading = true;
  String error = '';

  /// Which shelf is showing: `'key'` (licenses) or `'app'` (APK/file).
  String _tab = 'key';

  /// True after the first Keys↔Apps switch — product cards then render
  /// instantly (no ScrollReveal mount delay), which is what made the shelf
  /// swap feel laggy.
  bool _switchedShelf = false;

  /// Product ids the signed-in user already bought (repeat buys are disabled
  /// for app-store items — they'd spend coins on a link they already own).
  Set<String> owned = {};

  /// Sponsored native card at the end of the shelf (passive revenue).
  NativeAd? _nativeAd;
  bool _nativeLoaded = false;
  int _nativeRetryAttempts = 0;
  Timer? _nativeRetryTimer;

  void _onAdsEnabledForNative() {
    if (widget.noAds) return;
    if (AdService.adsEnabled &&
        mounted &&
        _nativeAd == null &&
        !_nativeLoaded) {
      _loadNative();
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    AdService.instance.adsEnabledNotifier.addListener(_onAdsEnabledForNative);
    if (AdService.adsEnabled && !widget.noAds) {
      _loadNative();
    }
  }

  @override
  void dispose() {
    _nativeRetryTimer?.cancel();
    AdService.instance.adsEnabledNotifier.removeListener(
      _onAdsEnabledForNative,
    );
    _nativeAd?.dispose();
    _nativeAd = null;
    _nativeLoaded = false;
    super.dispose();
  }

  /// Medium native template, styled dark to match the store chrome.
  /// Rendered only after [onAdLoaded] — a failed ad simply never shows.
  void _loadNative() {
    if (widget.noAds || !AdService.adsEnabled || !mounted) return;
    _nativeRetryTimer?.cancel();
    NativeAd(
      adUnitId: AdUnits.native,
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (a) {
          if (!mounted) {
            a.dispose();
            return;
          }
          _nativeRetryAttempts = 0;
          setState(() {
            _nativeAd = a as NativeAd;
            _nativeLoaded = true;
          });
        },
        onAdFailedToLoad: (a, error) {
          a.dispose();
          AdService.logAdError('Native', AdUnits.native, error, action: 'load');
          if (!mounted) return;
          setState(() {
            _nativeAd = null;
            _nativeLoaded = false;
          });
          // Code 3 means the auction has no inventory. Repeating the same
          // request every few seconds cannot create inventory and only adds
          // unnecessary ad traffic. A later Store visit may try again.
          if (error.code == 3) {
            debugPrint('[StoreScreen] NativeAd no fill.');
          } else if (_nativeRetryAttempts < 3) {
            final delaySeconds = 4 * (1 << _nativeRetryAttempts);
            _nativeRetryAttempts++;
            debugPrint(
              '[StoreScreen] Retrying native ad in ${delaySeconds}s (attempt $_nativeRetryAttempts/3)',
            );
            _nativeRetryTimer = Timer(Duration(seconds: delaySeconds), () {
              if (mounted) _loadNative();
            });
          } else {
            debugPrint('[StoreScreen] NativeAd retries exhausted.');
          }
        },
        onAdImpression: (_) => debugPrint('[StoreScreen] NativeAd impression'),
        onAdClicked: (_) => debugPrint('[StoreScreen] NativeAd clicked'),
      ),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.medium,
        mainBackgroundColor: AppColors.surface,
        primaryTextStyle: NativeTemplateTextStyle(textColor: AppColors.text),
        secondaryTextStyle: NativeTemplateTextStyle(
          textColor: AppColors.textDim,
        ),
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: const Color(0xFF04212A),
          backgroundColor: AppColors.cyan,
        ),
      ),
    ).load();
  }

  @override
  void didUpdateWidget(covariant StoreScreen old) {
    super.didUpdateWidget(old);
    // IndexedStack keeps this tab's data forever — refresh silently whenever
    // the tab becomes visible again (e.g. after editing products in Admin).
    if (widget.active && !old.active) _load(silent: true);
    if (widget.noAds && !old.noAds) {
      _nativeRetryTimer?.cancel();
      _nativeAd?.dispose();
      _nativeAd = null;
      _nativeLoaded = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _load({bool silent = false}) async {
    // The website shop is secondary: it loads beside the coin products and
    // never blocks or fails the store.
    unawaited(_loadPremium());
    unawaited(_loadTutorials());
    unawaited(_loadLeaderboard());
    if (!silent) {
      setState(() {
        loading = true;
        error = '';
      });
    }
    try {
      final ps = await Backend.products();
      final isAdmin = await Backend.isAdmin();
      // Stock counts are only readable by admins (team:admins can read `keys`).
      // Fetch them in parallel with the owned set — serial awaits made the
      // store wait one round-trip per key product (N+1).
      final keyIds = isAdmin
          ? ps.where((p) => p.isKey).map((p) => p.id).toList()
          : <String>[];
      final results = await Future.wait<Object>([
        ...keyIds.map((id) => Backend.availableCount(id)),
        // Owned set is best-effort — an empty set only loses the "Owned" badge.
        Backend.ownedProductIds().catchError((_) => <String>{}),
      ]);
      final counts = <String, int>{
        for (var i = 0; i < keyIds.length; i++) keyIds[i]: results[i] as int,
      };
      final mine = results.last as Set<String>;
      if (!mounted) return;
      setState(() {
        products = !Distribution.showsDownloadStore
            ? ps.where((product) => product.isKey).toList()
            : ps;
        stock = counts;
        owned = mine;
        if (!silent) loading = false;
      });
    } catch (e) {
      // Silent refresh failures keep showing the last good data.
      if (silent || !mounted) return;
      setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  /// Website tutorials for the home shelf; failure keeps the shelf hidden.
  Future<void> _loadTutorials() async {
    final list = await Backend.tutorials();
    if (!mounted || list.isEmpty) return;
    setState(() => _tutorials = list);
  }

  /// Top coin holders leaderboard from backend API.
  Future<void> _loadLeaderboard() async {
    try {
      final list = await Backend.leaderboard();
      if (!mounted) return;
      setState(() {
        _leaderboard = list;
        _leaderboardLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _leaderboardLoading = false);
    }
  }

  void _openTutorials() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TutorialsScreen()));
  }

  Future<void> _loadPremium() async {
    try {
      final games = await Backend.premiumShop();
      if (mounted) {
        setState(() {
          premium = games;
          _premiumLoading = false;
        });
      }
    } catch (e) {
      // Keep the last good list; a shop outage must not break the store.
      debugPrint('[Store] premium shop unavailable: $e');
      if (mounted) setState(() => _premiumLoading = false);
    }
  }

  static const _shopUrl = 'https://ghossthub.com/browseproducts.php';

  Future<void> _openShopLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[Store] could not open shop link: $e');
    }
  }

  List<Widget> _premiumBody() {
    return [
      ScrollReveal(
        child: SectionHeader(
          title: 'Premium shop',
          trailing: Text(
            '${premium.length}',
            style: AppText.figure.copyWith(
              fontSize: 12,
              color: AppColors.textDim,
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
        'Game keys priced in ₱ - checkout finishes on ghossthub.com.',
        style: AppText.caption,
      ),
      const SizedBox(height: AppSpace.md),
      if (_premiumLoading)
        const Skeleton(height: 220, radius: AppRadius.card)
      else if (premium.isEmpty)
        ScrollReveal(
          child: EmptyState(
            icon: Icons.workspace_premium_outlined,
            title: 'Premium shop unavailable',
            message: 'Could not load the website shop right now.',
            action: IslandButton(
              expand: false,
              dense: true,
              outline: true,
              glow: false,
              label: 'Open ghossthub.com',
              icon: CupertinoIcons.arrow_up_right,
              onPressed: () => _openShopLink(_shopUrl),
            ),
          ),
        )
      else
        for (final game in premium) ...[
          ScrollReveal(child: _premiumGameCard(game)),
          const SizedBox(height: AppSpace.md),
        ],
      const SizedBox(height: AppSpace.sm),
    ];
  }

  Widget _premiumGameCard(ShopGame game) {
    final versions = game.products.length;
    return Pressable(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PremiumGameScreen(game: game)),
      ),
      semanticLabel: '${game.name}, ${game.priceLabel}',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 140,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    image: true,
                    label: game.name,
                    child: game.image.isEmpty
                        ? _premiumImageFallback()
                        : CachedNetworkImage(
                            imageUrl: game.image,
                            fit: BoxFit.cover,
                            memCacheWidth: 800,
                            errorWidget: (context, url, e) =>
                                _premiumImageFallback(),
                          ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xE6050B0E)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 10,
                    child: Text(
                      game.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subtitle.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (game.images.length > 1)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Eyebrow(text: '${game.images.length} photos'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.priceLabel,
                          style: AppText.figure.copyWith(
                            fontSize: 16,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$versions ${versions == 1 ? 'version' : 'versions'} · ${game.stock} keys in stock',
                          style: AppText.caption.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.textDim,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _premiumImageFallback() => ColoredBox(
    color: AppColors.surfaceHigh,
    child: Center(
      child: Icon(
        Icons.storefront_outlined,
        color: AppColors.textDim.withValues(alpha: .7),
      ),
    ),
  );

  /// Products on the current shelf.
  List<Product> get _shelf => products
      .where((p) => _tab == 'key' ? p.isKey : p.isDownloadable)
      .toList();

  int _stockOf(Product p) => p.isKey ? (stock[p.id] ?? -1) : -1;

  Future<void> _openDetail(Product p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: p,
          coins: widget.coins,
          stock: p.isKey ? (stock[p.id] ?? -1) : -1,
          onRefresh: widget.onRefresh,
          owned: owned.contains(p.id),
        ),
      ),
    );
    // Reload stock/availability after coming back (claim may have happened).
    if (mounted) _load(silent: true);
  }

  Widget _scaffold(Widget body) => Scaffold(
    backgroundColor: AppColors.bg,
    appBar: const SocialAppBar(title: 'Store'),
    body: body,
  );

  @override
  Widget build(BuildContext context) {
    if (loading) return _scaffold(_skeleton());
    if (error.isNotEmpty) {
      return _scaffold(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load store',
              message: error,
              action: IslandButton(
                expand: false,
                dense: true,
                outline: true,
                glow: false,
                label: 'Retry',
                icon: CupertinoIcons.arrow_clockwise,
                onPressed: _load,
              ),
            ),
          ),
        ),
      );
    }

    final shelf = _shelf;
    final rest = shelf.length > 1 ? shelf.sublist(1) : const <Product>[];
    final isPremium = _tab == 'premium';

    return _scaffold(
      Stack(
        children: [
          ScrollDownCue(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.xl,
                  AppSpace.md,
                  AppSpace.xl,
                  // Clears the floating nav pill so the last row is never covered.
                  AppSpace.huge + AppSpace.xxl,
                ),
                children: [
                  // ---- compact header (Magazine Cover) -------------------------
                  ScrollReveal(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Eyebrow(
                                text: switch (_tab) {
                                  'key' => 'License store',
                                  'app' => 'App store',
                                  _ => 'Premium store',
                                },
                              ),
                              const SizedBox(height: AppSpace.xs),
                              Text(switch (_tab) {
                                'key' => 'Products',
                                'app' => 'Apps & files',
                                _ => 'Game keys',
                              }, style: AppText.headline),
                            ],
                          ),
                        ),
                        if (!isPremium)
                          Text(
                            '${widget.coins} coins',
                            style: AppText.figure.copyWith(
                              fontSize: 13,
                              color: AppColors.gold,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),

                  // ---- shelf switch (Keys | Apps) -------------------------------
                  if (Distribution.showsDownloadStore) ...[
                    ScrollReveal(
                      delay: const Duration(milliseconds: 60),
                      child: _segment(),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // ---- balance strip (coin shelves only) -----------------------
                  if (!isPremium)
                    ScrollReveal(
                      delay: const Duration(milliseconds: 110),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1A1508), Color(0xFF0C1C22)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.hero),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: .3),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.gold.withValues(alpha: .25),
                              blurRadius: 32,
                              spreadRadius: -4,
                              offset: const Offset(0, 12),
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .4),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Pressable(
                              semanticLabel: 'Open wallet',
                              onTap: widget.onOpenWallet,
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpace.lg),
                                child: Row(
                                  children: [
                                    const CoinMedallion(size: 56),
                                    const SizedBox(width: AppSpace.md + 2),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'YOUR BALANCE',
                                            style: AppText.caption.copyWith(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 2.2,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              AnimatedCounter(
                                                value: widget.coins,
                                                style: monoStyle(
                                                  fontSize: 34,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.gold,
                                                  height: 1.05,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'coins',
                                                style: AppText.caption,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: AppColors.textDim.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Top-up lives inside the balance card: one object, two taps.
                            if (widget.onGoToEarn != null) ...[
                              Container(
                                height: 1,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.lg,
                                ),
                                color: Colors.white.withValues(alpha: 0.06),
                              ),
                              Pressable(
                                semanticLabel: 'Go to earn coins',
                                onTap: widget.onGoToEarn,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpace.lg,
                                    AppSpace.md,
                                    AppSpace.lg,
                                    AppSpace.md,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.play_circle_outline_rounded,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: AppSpace.sm),
                                      Text(
                                        'Watch an ad to top up',
                                        style: AppText.caption.copyWith(
                                          color: AppColors.text,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'EARN',
                                        style: AppText.label.copyWith(
                                          fontSize: 9.5,
                                          letterSpacing: 2,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpace.xxl),

                  // ---- products -------------------------------------------------
                  if (!isPremium && shelf.isEmpty)
                    ScrollReveal(
                      child: EmptyState(
                        icon: _tab == 'key'
                            ? Icons.storefront_outlined
                            : Icons.apps_outlined,
                        title: _tab == 'key'
                            ? 'No products yet'
                            : 'No apps yet',
                        message: _tab == 'key'
                            ? 'Check back soon — new keys drop regularly.'
                            : 'Apps and files you buy with coins show up here.',
                        action: widget.onGoToEarn == null
                            ? null
                            : IslandButton(
                                expand: false,
                                dense: true,
                                label: 'Earn coins',
                                icon: CupertinoIcons.play_rectangle,
                                onPressed: widget.onGoToEarn,
                              ),
                      ),
                    )
                  else if (!isPremium) ...[
                    ScrollReveal(
                      child: SectionHeader(
                        title: 'Featured',
                        trailing: Text(
                          _tab == 'key' ? 'LICENSE' : 'DOWNLOAD',
                          style: AppText.label.copyWith(
                            fontSize: 10,
                            color: AppColors.textDim,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    ScrollReveal(
                      delay: const Duration(milliseconds: 60),
                      child: _featuredCard(shelf.first),
                    ),
                    if (rest.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xl),
                      SectionHeader(
                        title: 'More inside',
                        trailing: Text(
                          '${rest.length}',
                          style: AppText.figure.copyWith(
                            fontSize: 12,
                            color: AppColors.textDim,
                          ),
                        ),
                      ),
                      _switchedShelf
                          ? _cardShelf(rest)
                          : ScrollReveal(
                              delay: const Duration(milliseconds: 120),
                              child: _cardShelf(rest),
                            ),
                    ],
                  ],
                  const SizedBox(height: AppSpace.xl),

                  // ---- tutorials (website CMS) — keys first, guides after ------
                  if (!isPremium && _tutorials.isNotEmpty) ...[
                    ScrollReveal(
                      delay: const Duration(milliseconds: 20),
                      child: SectionHeader(
                        title: 'Tutorials',
                        trailing: TextButton(
                          onPressed: _openTutorials,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.cyan,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('See all'),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    SizedBox(
                      height: 240,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: _tutorials.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpace.md),
                        itemBuilder: (_, i) =>
                            TutorialCard(tutorial: _tutorials[i], width: 230),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // ---- top coin holders leaderboard ----------------------------
                  if (!isPremium) _leaderboardSection(),

                  // ---- premium shelf (website games, pay on site) ---------------
                  if (isPremium) ..._premiumBody(),

                  // ---- sponsored native ad ------------------------------------
                  if (!isPremium &&
                      shelf.isNotEmpty &&
                      _nativeLoaded &&
                      _nativeAd != null) ...[
                    const SectionHeader(title: 'Sponsored'),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 350,
                        maxHeight: 400,
                      ),
                      // Stable key: the shelf above adds/removes siblings on tab
                      // switch and reload, and a re-matched AdWidget element would
                      // mount the same ad twice ("already in the Widget tree").
                      child: AdWidget(
                        key: const ValueKey('store-native-ad'),
                        ad: _nativeAd!,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  Center(
                    child: Text(
                      _tab == 'key'
                          ? 'FRESH DROPS · DELIVERED INSTANTLY'
                          : _tab == 'app'
                          ? 'MEDIAFIRE BACKED · DOWNLOADS ANY TIME'
                          : 'PRICES IN ₱ · CHECKOUT ON GHOSSTHUB.COM',
                      style: AppText.label.copyWith(
                        fontSize: 10,
                        letterSpacing: 2.4,
                        color: AppColors.textDim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Keys | Apps | Premium switch -----------------------------------
  Widget _segment() {
    const keys = 'key';
    const apps = 'app';
    const premiumShop = 'premium';

    Widget item(String id, String label, IconData icon) {
      final on = _tab == id;
      return Expanded(
        child: Pressable(
          scale: 0.97,
          semanticLabel: label,
          onTap: () {
            if (_tab == id) return;
            setState(() {
              _tab = id;
              _switchedShelf = true;
            });
          },
          child: AnimatedContainer(
            // Snappier than kMotionBase (420ms) — the pill morph was part
            // of the perceived lag when swapping shelves.
            duration: const Duration(milliseconds: 240),
            curve: kPremiumCurve,
            height: kTouchMin,
            decoration: BoxDecoration(
              gradient: on ? kNeonGradient : null,
              color: on ? null : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.28),
                        blurRadius: 22,
                        spreadRadius: -8,
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: AppIcon.sm,
                    color: on ? const Color(0xFF04212A) : AppColors.textDim,
                  ),
                ),
                const SizedBox(width: AppSpace.sm - 1),
                Text(
                  label,
                  style: AppText.subtitle.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: on ? const Color(0xFF04212A) : AppColors.textDim,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          item(keys, 'Keys', Icons.key_rounded),
          item(apps, 'Apps', Icons.android_rounded),
          item(premiumShop, 'Premium', Icons.workspace_premium_rounded),
        ],
      ),
    );
  }

  // ---- loading skeleton ----------------------------------------------
  Widget _skeleton() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xl,
        AppSpace.md,
        AppSpace.xl,
        AppSpace.huge,
      ),
      children: [
        const Skeleton(width: 116, height: 26, radius: AppRadius.pill),
        const SizedBox(height: AppSpace.lg),
        const Skeleton(width: 232, height: 30, radius: AppRadius.chip),
        const SizedBox(height: AppSpace.sm),
        const Skeleton(width: 180, height: 30, radius: AppRadius.chip),
        const SizedBox(height: AppSpace.md),
        const Skeleton(width: 250, height: 12, radius: AppRadius.pill),
        const SizedBox(height: AppSpace.xl),
        const Skeleton(height: 44, radius: AppRadius.pill),
        const SizedBox(height: AppSpace.xl),
        const Skeleton(height: 96, radius: AppRadius.hero),
        const SizedBox(height: AppSpace.xxl),
        const Skeleton(width: 90, height: 12, radius: AppRadius.pill),
        const SizedBox(height: AppSpace.md),
        const Skeleton(height: 288, radius: AppRadius.hero),
        const SizedBox(height: AppSpace.xl),
        const Skeleton(width: 74, height: 12, radius: AppRadius.pill),
        const SizedBox(height: AppSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                children: [
                  Skeleton(height: 268, radius: AppRadius.card),
                  SizedBox(height: AppSpace.md),
                  Skeleton(height: 214, radius: AppRadius.card),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.lg),
                child: const Column(
                  children: [
                    Skeleton(height: 214, radius: AppRadius.card),
                    SizedBox(height: AppSpace.md),
                    Skeleton(height: 268, radius: AppRadius.card),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---- product imagery -------------------------------------------------
  Widget _cover(Product p, {int width = 800}) {
    if (p.imageIds.isEmpty) return _coverFallback(p);
    final url = Backend.imageUrl(p.imageIds.first, width: width);
    // The art is square or 4:3 but the cards are 5:7, so `cover` chopped the
    // logos and baked-in poster text. Show the whole image `contain`-ed over a
    // dimmed cover copy: nothing is cropped and the card still fills edge to
    // edge. Decode at display width so scrolling holds no full-res bitmaps.
    Widget image(BoxFit fit) => CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      memCacheWidth: width,
      errorWidget: (context, url, e) => _coverFallback(p),
    );
    return Semantics(
      label: p.name,
      image: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          image(BoxFit.cover),
          ColoredBox(color: AppColors.bg.withValues(alpha: .45)),
          image(BoxFit.contain),
        ],
      ),
    );
  }

  Widget _coverFallback(Product p) {
    return Container(
      color: AppColors.surfaceHigh,
      child: Center(
        child: Icon(
          p.isKey
              ? Icons.key_rounded
              : p.isApk
              ? Icons.android_rounded
              : Icons.insert_drive_file_rounded,
          color: AppColors.cyan.withValues(alpha: 0.55),
          size: 34,
        ),
      ),
    );
  }

  /// Mono price with the coin mark — never plain body text.
  Widget _priceTag(int cost, {double size = 14}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.monetization_on_rounded,
          size: size + 1,
          color: AppColors.gold,
        ),
        const SizedBox(width: AppSpace.xs),
        Text(
          groupDigits(cost),
          style: AppText.figure.copyWith(fontSize: size, color: AppColors.gold),
        ),
      ],
    );
  }

  // ---- featured hero panel --------------------------------------------
  Widget _featuredCard(Product p) {
    final count = _stockOf(p);
    final isOwned = owned.contains(p.id);
    final soldOut = p.isKey && count == 0;
    final desc = p.description.trim();

    return Pressable(
      scale: 1.01,
      onTap: soldOut ? null : () => _openDetail(p),
      child: CardFrame(
        radius: AppRadius.hero,
        tier: tierForCost(entryCost(p)),
        child: SizedBox(
          height: 220,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _cover(p),
              // Magazine-cover scrim: heavy bottom fade so the big title reads.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.35, 1],
                    colors: [
                      AppColors.bg.withValues(alpha: 0.10),
                      AppColors.bg.withValues(alpha: 0.40),
                      AppColors.bg.withValues(alpha: 0.97),
                    ],
                  ),
                ),
              ),
              if (soldOut)
                ColoredBox(color: AppColors.bg.withValues(alpha: 0.65)),
              // Top-left issue/featured label.
              Positioned(
                top: AppSpace.md,
                left: AppSpace.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.sm + 2,
                    vertical: AppSpace.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: Border.all(
                      color: AppColors.cyan.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    _tab == 'key' ? 'FEATURED · KEY' : 'FEATURED · APP',
                    style: AppText.label.copyWith(
                      fontSize: 9,
                      letterSpacing: 1.6,
                      color: AppColors.cyan,
                    ),
                  ),
                ),
              ),
              // Top-right stock badge.
              if (!isOwned && !soldOut)
                Positioned(
                  top: AppSpace.md,
                  right: AppSpace.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.sm + 2,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      count >= 0 ? '$count left' : 'Fresh drop',
                      style: AppText.label.copyWith(
                        fontSize: 9,
                        letterSpacing: 1.6,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                ),
              // Bottom magazine title block.
              Positioned(
                left: AppSpace.lg,
                right: AppSpace.lg,
                bottom: AppSpace.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ISSUE 01',
                      style: AppText.label.copyWith(
                        fontSize: 9,
                        letterSpacing: 2.4,
                        color: AppColors.cyan,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      p.name,
                      style: AppText.display.copyWith(
                        fontSize: 26,
                        height: 1.02,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        desc,
                        style: AppText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpace.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (isOwned)
                          const NeonPill(
                            icon: Icons.check_circle_rounded,
                            label: 'Owned',
                            color: AppColors.cyan,
                          )
                        else if (soldOut)
                          NeonPill(
                            icon: Icons.remove_shopping_cart_outlined,
                            label: 'Sold out',
                            color: AppColors.textDim,
                          )
                        else ...[
                          if (p.hasDurations) ...[
                            Text('from', style: AppText.caption),
                            const SizedBox(width: AppSpace.xs + 2),
                          ],
                          _priceTag(entryCost(p), size: 20),
                          const SizedBox(width: AppSpace.xs + 2),
                          Text('coins', style: AppText.caption),
                        ],
                        const Spacer(),
                        if (!isOwned && !soldOut)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.md + 2,
                              vertical: AppSpace.sm - 1,
                            ),
                            decoration: BoxDecoration(
                              gradient: kNeonGradient,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                  blurRadius: 16,
                                  spreadRadius: -6,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Claim',
                                  style: AppText.label.copyWith(
                                    fontSize: 11,
                                    letterSpacing: 1.2,
                                    color: const Color(0xFF04212A),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: AppSpace.xs),
                                const Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 11,
                                  color: Color(0xFF04212A),
                                ),
                              ],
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
      ),
    );
  }

  // ---- 5:7 card shelf --------------------------------------------------
  Widget _cardShelf(List<Product> items) {
    final left = <Widget>[];
    final right = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      (i.isEven ? left : right).add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.md),
          child: _shelfCard(items[i]),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: left)),
        const SizedBox(width: AppSpace.md),
        // Dropping the right column gives the shelf its editorial stagger.
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: items.length > 1 ? AppSpace.lg : 0),
            child: Column(children: right),
          ),
        ),
      ],
    );
  }

  Widget _shelfCard(Product p) {
    final count = _stockOf(p);
    final isOwned = owned.contains(p.id);
    final soldOut = isSoldOutCard(isKey: p.isKey, stock: count);
    final tier = tierForCost(entryCost(p));

    return Pressable(
      onTap: soldOut ? null : () => _openDetail(p),
      child: CardFrame(
        tier: tier,
        holo: tier == RarityTier.vault,
        child: AspectRatio(
          aspectRatio: 5 / 7,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card - 11),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _cover(p, width: 400),
                      if (soldOut)
                        ColoredBox(color: AppColors.bg.withValues(alpha: .65)),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: .55,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.bg.withValues(alpha: 0),
                                  AppColors.bg.withValues(alpha: .94),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              p.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.subtitle.copyWith(fontSize: 14),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              cardMeta(p),
                              style: AppText.caption.copyWith(fontSize: 11),
                            ),
                            if (!isOwned && !soldOut && count >= 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                '$count left',
                                style: AppText.caption.copyWith(
                                  fontSize: 11,
                                  color: AppColors.green,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: CardIndex(cost: entryCost(p), type: cardType(p)),
              ),
              if (isOwned)
                const Positioned(top: 44, right: 12, child: _OwnedSeal()),
              if (soldOut) const Center(child: _SoldOutStamp()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _leaderboardSection() {
    if (_leaderboard.isEmpty && !_leaderboardLoading) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.lg),
        ScrollReveal(
          child: SectionHeader(
            title: 'Top Coin Holders (This Month)',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    size: 13,
                    color: AppColors.gold,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'LEADERBOARD',
                    style: AppText.label.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 1.5,
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Text('Top members with the most earned coins', style: AppText.caption),
        const SizedBox(height: AppSpace.md),
        if (_leaderboardLoading)
          const Skeleton(height: 140, radius: AppRadius.card)
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _leaderboard.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                color: AppColors.border.withValues(alpha: 0.5),
              ),
              itemBuilder: (context, i) {
                final entry = _leaderboard[i];
                final isTop1 = entry.rank == 1;
                final isTop2 = entry.rank == 2;
                final isTop3 = entry.rank == 3;

                final rankColor = isTop1
                    ? AppColors.gold
                    : isTop2
                    ? const Color(0xFFC0C0C0)
                    : isTop3
                    ? const Color(0xFFCD7F32)
                    : AppColors.textDim;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: (isTop1 || isTop2 || isTop3)
                              ? rankColor.withValues(alpha: 0.15)
                              : AppColors.surfaceHigh,
                          border: Border.all(
                            color: (isTop1 || isTop2 || isTop3)
                                ? rankColor.withValues(alpha: 0.5)
                                : Colors.transparent,
                          ),
                        ),
                        child: isTop1
                            ? const Icon(
                                Icons.workspace_premium_rounded,
                                size: 16,
                                color: AppColors.gold,
                              )
                            : Text(
                                '#${entry.rank}',
                                style: AppText.label.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: rankColor,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(
                            fontWeight: (isTop1 || isTop2 || isTop3)
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CoinMedallion(size: 14),
                            const SizedBox(width: 5),
                            Text(
                              groupDigits(entry.coins),
                              style: monoStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _OwnedSeal extends StatelessWidget {
  const _OwnedSeal();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Owned',
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.cyan.withValues(alpha: .18),
          border: Border.all(color: AppColors.cyan.withValues(alpha: .6)),
        ),
        child: const ExcludeSemantics(
          child: Icon(
            Icons.check_rounded,
            size: AppIcon.xs,
            color: AppColors.cyan,
          ),
        ),
      ),
    );
  }
}

class _SoldOutStamp extends StatelessWidget {
  const _SoldOutStamp();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.06,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .55),
          border: Border.all(color: AppColors.textDim.withValues(alpha: .9)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'SOLD OUT',
          style: AppText.label.copyWith(
            fontSize: 10,
            letterSpacing: 3,
            color: AppColors.text,
          ),
        ),
      ),
    );
  }
}

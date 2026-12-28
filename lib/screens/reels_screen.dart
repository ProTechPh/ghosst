import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_dialogs.dart';
import '../api/api_exception.dart';
import '../services/ad_service.dart';
import '../services/social_local_store.dart';
import '../services/worker_backend.dart';
import '../services/youtube.dart';
import '../skeleton.dart';
import '../theme.dart';
import '../x_icons.dart';
import 'announcements_screen.dart';
import 'direct_chat_screen.dart' show ReportContent;
import 'reel_comments_screen.dart';
import 'tutorials_screen.dart' show TutorialDetailScreen, TutorialThumb;

class ReelAdSlot {
  const ReelAdSlot(this.index);

  // Slot index is stable as more posts are appended to the feed.
  final int index;
}

List<Object> reelsFeedEntries(List<Reel> reels, bool adsEnabled) {
  final entries = <Object>[];
  var slot = 0;
  for (var i = 0; i < reels.length; i++) {
    entries.add(reels[i]);
    if (adsEnabled && (i + 1) % 5 == 0) entries.add(ReelAdSlot(slot++));
  }
  return entries;
}

class _ReelAdSlot extends StatefulWidget {
  const _ReelAdSlot({super.key, required this.slot});

  final ReelAdSlot slot;

  @override
  State<_ReelAdSlot> createState() => _ReelAdSlotState();
}

class _ReelAdSlotState extends State<_ReelAdSlot> {
  BannerAd? _ad;

  @override
  void initState() {
    super.initState();
    if (AdService.adsEnabled) unawaited(_load());
  }

  Future<void> _load() async {
    if (!AdService.adsEnabled || !mounted) return;
    late final BannerAd ad;
    ad = BannerAd(
      adUnitId: AdUnits.banner,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) {
            setState(() => _ad = ad);
          } else {
            ad.dispose();
          }
        },
        onAdFailedToLoad: (failed, error) {
          failed.dispose();
          AdService.logAdError('Banner', AdUnits.banner, error, action: 'load');
        },
      ),
    );
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null) return const SizedBox.shrink();
    return Semantics(
      label: 'Advertisement',
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: ColoredBox(color: AppColors.bg, child: AdWidget(ad: ad)),
      ),
    );
  }
}

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({
    super.key,
    this.load,
    this.onLike,
    this.onUnlike,
    this.onFollow,
    this.onOpenProfile,
    this.onReport,
    this.onOpenUpload,
    this.loadComments,
    this.submitComment,
    this.onDeleteReel,
    this.initialReelId,
    this.initialCreatorId,
    this.openCommentsOnLoad = false,
    this.onOpenSearch,
    this.loadReel,
    this.active = true,
    this.noAds = false,
    this.embedded = true,
    this.refreshToken = 0,
    this.coins = 0,
    this.onOpenWallet,
    this.userAvatarUrl,
    this.userDisplayName = '',
    this.onOpenMyProfile,
    this.onOpenTutorials,
    this.onOpenFeedback,
    this.loadTutorials,
    this.loadSiteFeedback,
    this.loadAnnouncements,
    this.onOpenTutorial,
  });

  final Future<ReelFeedPage> Function(String feed, int offset)? load;
  final Future<void> Function(String reelId)? onLike;
  final Future<void> Function(String reelId)? onUnlike;
  final Future<void> Function(String creatorId)? onFollow;
  final ValueChanged<String>? onOpenProfile;
  final ReportContent? onReport;
  final VoidCallback? onOpenUpload;
  final Future<List<ReelComment>> Function(String reelId, int offset)?
  loadComments;
  final Future<void> Function(String reelId, String text)? submitComment;
  final Future<void> Function(String reelId)? onDeleteReel;
  final String? initialReelId;
  final String? initialCreatorId;
  final bool openCommentsOnLoad;
  final VoidCallback? onOpenSearch;
  final Future<Reel> Function(String)? loadReel;
  final bool active;
  final bool noAds;
  final bool embedded;
  final int refreshToken;
  final int coins;
  final VoidCallback? onOpenWallet;
  final String? userAvatarUrl;
  final String userDisplayName;
  final VoidCallback? onOpenMyProfile;
  final VoidCallback? onOpenTutorials;
  final VoidCallback? onOpenFeedback;
  final Future<List<Tutorial>> Function()? loadTutorials;
  final Future<List<WebsiteFeedback>> Function()? loadSiteFeedback;
  final Future<List<Announcement>> Function()? loadAnnouncements;
  final ValueChanged<Tutorial>? onOpenTutorial;

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  String _feed = 'for-you';
  String _section = 'for-you';
  List<Tutorial> _tutorials = const [];
  List<WebsiteFeedback> _siteFeedback = const [];
  List<TikTokVideo> _tiktokVideos = const [];
  final Set<String> _expandedTikTok = {};
  bool _tiktokLoading = false;
  bool _extraLoading = false;
  String? _extraError;
  int _requestId = 0;
  bool _autoOpenedComments = false;
  List<Reel> _reels = [];
  List<Object> _entries = const [];
  int _nextOffset = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  bool _unconfigured = false;
  final Map<String, bool> _liked = {};
  final Map<String, int> _likeCounts = {};
  final Set<String> _liking = {};
  final Set<String> _reposted = {};
  final Set<String> _bookmarked = {};
  final Map<String, bool> _following = {};
  final Set<String> _followingBusy = {};
  final ScrollController _feedScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _feedScroll.addListener(_onFeedScroll);
    AdService.instance.adsEnabledNotifier.addListener(_rebuildEntries);
    _loading = widget.active;
    if (widget.active) {
      unawaited(_load(reset: true));
      if (widget.embedded && widget.load == null) {
        unawaited(_loadTikTokVideos());
      }
    }
  }

  void _rebuildEntries() {
    if (!mounted) return;
    setState(
      () => _entries = reelsFeedEntries(
        _reels,
        widget.active && AdService.adsEnabled && !widget.noAds,
      ),
    );
  }

  void _onFeedScroll() {
    if (!_feedScroll.hasClients ||
        _loading ||
        _loadingMore ||
        _unconfigured ||
        _error != null ||
        _feedScroll.position.extentAfter > 200) {
      return;
    }
    _loadingMore = true;
    unawaited(_load());
  }

  @override
  void dispose() {
    _feedScroll.removeListener(_onFeedScroll);
    AdService.instance.adsEnabledNotifier.removeListener(_rebuildEntries);
    _feedScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ReelsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noAds != widget.noAds || oldWidget.active != widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildEntries());
    }
    if (!oldWidget.active && widget.active && _reels.isEmpty && !_loading) {
      unawaited(_load(reset: true));
    }
    if (widget.active && widget.refreshToken != oldWidget.refreshToken) {
      unawaited(_load(reset: true));
    }
    if (widget.active != oldWidget.active) _rebuildEntries();
    if (widget.noAds != oldWidget.noAds) _rebuildEntries();
  }

  Future<ReelFeedPage> _loadPage(String feed, int offset) {
    final load = widget.load;
    if (load != null) return load(feed, offset);
    return Backend.reels(feed: feed, offset: offset);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _unconfigured = false;
      });
    }
    final request = ++_requestId;
    final offset = reset ? 0 : _nextOffset;
    try {
      final page = await _loadPage(_feed, offset);
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _nextOffset = page.nextOffset;
        final items = reset ? <Reel>[] : [..._reels];
        if (reset && widget.initialReelId != null) {
          items.addAll(page.reels.where((r) => r.id == widget.initialReelId));
          items.addAll(page.reels.where((r) => r.id != widget.initialReelId));
        } else {
          items.addAll(page.reels);
        }
        _reels = items;
        _entries = reelsFeedEntries(
          _reels,
          widget.active && AdService.adsEnabled && !widget.noAds,
        );
        for (final reel in page.reels) {
          _liked.putIfAbsent(reel.id, () => reel.isLiked);
          _likeCounts.putIfAbsent(reel.id, () => reel.likeCount);
        }
      });
      _maybeAutoOpenComments();
      unawaited(_pinRequestedReel());
    } on ApiException catch (e) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _unconfigured = e.code == 'reels_not_configured';
        _error = _unconfigured ? null : 'Could not load reels';
      });
    } catch (_) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = 'Could not load reels';
      });
    }
  }

  Future<void> _loadExtra(String section) async {
    setState(() {
      _extraLoading = true;
      _extraError = null;
    });
    try {
      final rows = section == 'tutorials'
          ? await (widget.loadTutorials ?? Backend.tutorials)()
          : await (widget.loadSiteFeedback ?? Backend.publicFeedback)();
      if (!mounted) return;
      setState(() {
        if (section == 'tutorials') {
          _tutorials = rows as List<Tutorial>;
        } else {
          _siteFeedback = rows as List<WebsiteFeedback>;
        }
        _extraLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _extraLoading = false;
          _extraError = 'Could not load $section.';
        });
      }
    }
  }

  Future<void> _toggleLike(Reel reel) async {
    if (_liking.contains(reel.id)) return;
    final liked = _liked[reel.id] ?? reel.isLiked;
    final count = _likeCounts[reel.id] ?? reel.likeCount;
    final nextCount = count + (liked ? -1 : 1);
    setState(() {
      _liking.add(reel.id);
      _liked[reel.id] = !liked;
      _likeCounts[reel.id] = nextCount < 0 ? 0 : nextCount;
    });
    try {
      if (liked) {
        await (widget.onUnlike ?? Backend.unlikeReel)(reel.id);
      } else {
        await (widget.onLike ?? Backend.likeReel)(reel.id);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _liked[reel.id] = liked;
          _likeCounts[reel.id] = count;
        });
      }
    } finally {
      if (mounted) setState(() => _liking.remove(reel.id));
    }
  }

  Future<void> _toggleFollow(Reel reel) async {
    if (_followingBusy.contains(reel.id)) return;
    final following = _following[reel.id] ?? reel.isFollowing;
    setState(() {
      _followingBusy.add(reel.id);
      _following[reel.id] = true;
    });
    try {
      if (widget.onFollow != null) {
        await widget.onFollow!(reel.creator.id);
      } else {
        await Backend.followUser(reel.creator.id);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _following[reel.id] = following);
      }
    } finally {
      if (mounted) setState(() => _followingBusy.remove(reel.id));
    }
  }

  Future<void> _report(String reelId) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => const _ReportDialog(),
    );
    if (result == null || !mounted) return;
    final reel = _reels.firstWhere((item) => item.id == reelId);
    try {
      await (widget.onReport ?? Backend.reportContent)(
        targetType: 'reel',
        targetId: reelId,
        reason: result['reason'] ?? 'spam',
        details: result['details'] ?? '',
        snapshot: reel.caption,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Report submitted.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not submit report. Try again.')),
        );
      }
    }
  }

  Future<void> _deleteReel(Reel reel) async {
    final delete = widget.onDeleteReel;
    if (delete == null) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete reel?'),
        content: const Text('This removes the reel from the feed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await delete(reel.id);
      if (!mounted) return;
      setState(() {
        _reels.removeWhere((item) => item.id == reel.id);
        _liked.remove(reel.id);
        _entries = reelsFeedEntries(
          _reels,
          widget.active && AdService.adsEnabled && !widget.noAds,
        );
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete reel. Try again.')),
        );
      }
    }
  }

  Future<void> _openComments(Reel reel) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => ReelCommentsScreen(
        reelId: reel.id,
        post: reel,
        userAvatarUrl: widget.userAvatarUrl,
        userDisplayName: widget.userDisplayName,
        load: (offset) => (widget.loadComments ?? Backend.reelComments)(
          reel.id,
          offset: offset,
        ),
        submit: (text) =>
            (widget.submitComment ?? Backend.postReelComment)(reel.id, text),
        submitReply: (parentId, text) => widget.submitComment != null
            ? widget.submitComment!(reel.id, text)
            : Backend.postReelComment(reel.id, text, parentId: parentId),
        onOpenProfile: widget.onOpenProfile,
      ),
    ),
  );

  Future<void> _pinRequestedReel() async {
    final id = widget.initialReelId;
    if (id == null || _reels.any((item) => item.id == id)) return;
    try {
      final reel = await (widget.loadReel ?? Backend.reel)(id);
      if (!mounted) return;
      setState(() {
        _reels = [reel, ..._reels];
        _entries = reelsFeedEntries(
          _reels,
          widget.active && AdService.adsEnabled && !widget.noAds,
        );
      });
      _maybeAutoOpenComments();
    } catch (_) {
      // Best effort: the feed stays usable without the pinned reel.
    }
  }

  void _maybeAutoOpenComments() {
    if (!widget.openCommentsOnLoad || _autoOpenedComments) return;
    final id = widget.initialReelId;
    if (id == null) return;
    Reel? target;
    for (final item in _reels) {
      if (item.id == id) {
        target = item;
        break;
      }
    }
    if (target == null) return;
    _autoOpenedComments = true;
    unawaited(_openComments(target));
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.embedded
        ? null
        : AppBar(backgroundColor: Colors.black, title: const Text('Reels'));
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: title,
      floatingActionButton: widget.embedded || widget.onOpenUpload == null
          ? null
          : FloatingActionButton(
              heroTag: 'reels-upload',
              tooltip: 'Upload reel',
              onPressed: widget.onOpenUpload,
              child: const Icon(Icons.add_a_photo_outlined),
            ),
      body: widget.embedded
          ? NestedScrollView(
              floatHeaderSlivers: true,
              headerSliverBuilder: (context, _) => [
                SliverAppBar(
                  backgroundColor: Colors.black,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  floating: true,
                  snap: true,
                  pinned: false,
                  automaticallyImplyLeading: false,
                  toolbarHeight: 50,
                  titleSpacing: 14,
                  title: SizedBox(
                    key: const ValueKey('reels-top-scrim'),
                    height: 50,
                    child: Row(
                    children: [
                      GestureDetector(
                        onTap: widget.onOpenMyProfile,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.surfaceHigh,
                          backgroundImage:
                              widget.userAvatarUrl != null &&
                                  widget.userAvatarUrl!.isNotEmpty
                              ? CachedNetworkImageProvider(
                                  widget.userAvatarUrl!,
                                )
                              : null,
                          child:
                              widget.userAvatarUrl == null ||
                                  widget.userAvatarUrl!.isEmpty
                              ? Text(
                                  widget.userDisplayName.isNotEmpty
                                      ? widget.userDisplayName[0].toUpperCase()
                                      : 'G',
                                  style: AppText.caption.copyWith(
                                    color: AppColors.text,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const Spacer(),
                      const LogoBadge(size: 28),
                      const Spacer(),
                      CoinPill(
                        coins: widget.coins,
                        compact: true,
                        onTap: widget.onOpenWallet,
                      ),
                    ],
                  ),
                  ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(44),
                    child: Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Color(0xFF2F3336),
                            width: 0.7,
                          ),
                        ),
                      ),
                      child: Row(
                        key: const ValueKey('reels-tabs-scroll'),
                        children: [
                          for (final (id, label) in const [
                            ('for-you', 'For You'),
                            ('announcements', 'Announcements'),
                            ('following', 'Following'),
                          ])
                            Expanded(
                              child: Semantics(
                                key: ValueKey('reel-feed-$id'),
                                button: true,
                                selected: _section == id,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (_section == id) return;
                                    if (id == 'announcements') {
                                      setState(() => _section = id);
                                      return;
                                    }
                                    setState(() {
                                      _section = id;
                                      _feed = id;
                                    });
                                    unawaited(_load(reset: true));
                                  },
                                  child: SizedBox(
                                    height: 44,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                color: _section == id
                                                    ? Colors.white
                                                    : AppColors.textDim,
                                                fontSize: 14,
                                                fontWeight: _section == id
                                                    ? FontWeight.w800
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (_section == id)
                                          Positioned(
                                            bottom: 0,
                                            child: Container(
                                              width: 58,
                                              height: 3,
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  AppRadius.pill,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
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
              body: _buildBody(),
            )
          : _buildBody(),
    );
  }

  Future<void> _openTutorial(Tutorial item) async {
    final id = youtubeId(item.videoUrl);
    if (id != null) {
      await launchUrl(
        Uri.parse('https://www.youtube.com/watch?v=$id'),
        mode: LaunchMode.externalApplication,
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TutorialDetailScreen(tutorial: item),
      ),
    );
  }

  Widget _extraContent() {
    if (_extraLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_extraError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_extraError!, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(_loadExtra(_section)),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (_section == 'tutorials') {
      if (_tutorials.isEmpty) {
        return const Center(
          child: Text(
            'Nothing here yet',
            style: TextStyle(color: Colors.white),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          116,
          AppSpace.lg,
          AppSpace.lg,
        ),
        itemCount: _tutorials.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.md),
        itemBuilder: (_, i) {
          final t = _tutorials[i];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: GlowCard(
                key: ValueKey('reel-tutorial-${t.id}'),
                onTap: widget.onOpenTutorial != null
                    ? () => widget.onOpenTutorial!(t)
                    : () => unawaited(_openTutorial(t)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TutorialThumb(videoUrl: t.videoUrl),
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (t.category.isNotEmpty)
                            Text(
                              t.category.toUpperCase(),
                              style: AppText.label.copyWith(
                                fontSize: 10,
                                color: AppColors.cyan,
                              ),
                            ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            t.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subtitle.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (t.content.isNotEmpty) ...[
                            const SizedBox(height: AppSpace.sm),
                            Text(
                              t.content,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    if (_siteFeedback.isEmpty) {
      return const Center(
        child: Text('Nothing here yet', style: TextStyle(color: Colors.white)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        116,
        AppSpace.lg,
        AppSpace.xxl,
      ),
      itemCount: _siteFeedback.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AppColors.border),
      itemBuilder: (_, i) => _FeedbackPostCard(item: _siteFeedback[i]),
    );
  }

  Future<void> _loadTikTokVideos({bool force = false}) async {
    setState(() => _tiktokLoading = true);
    try {
      final list = await Backend.tiktokVideos(force: force);
      if (mounted) {
        setState(() {
          _tiktokVideos = list;
          _tiktokLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _tiktokLoading = false);
    }
  }

  Widget _tiktokContent() {
    if (_tiktokLoading && _tiktokVideos.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_tiktokVideos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.music_note_rounded,
                size: 42,
                color: AppColors.textDim,
              ),
              const SizedBox(height: 10),
              const Text(
                'No TikTok videos yet',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Connect your TikTok in Settings to share your videos here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textDim, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => unawaited(_loadTikTokVideos(force: true)),
                child: const Text('Refresh'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () => _loadTikTokVideos(force: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 104),
        itemCount: _tiktokVideos.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, thickness: 0.7, color: Color(0xFF2F3336)),
        itemBuilder: (_, i) => _buildTikTokCard(_tiktokVideos[i]),
      ),
    );
  }

  Widget _buildTikTokCard(TikTokVideo v) {
    final openCreator = v.userId.isNotEmpty && widget.onOpenProfile != null
        ? () => widget.onOpenProfile!(v.userId)
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: openCreator,
            child: CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.surfaceHigh,
              backgroundImage: v.creatorAvatar.isEmpty
                  ? null
                  : CachedNetworkImageProvider(v.creatorAvatar),
              child: v.creatorAvatar.isEmpty
                  ? Text(
                      v.creatorName.isNotEmpty
                          ? v.creatorName[0].toUpperCase()
                          : 'T',
                      style: AppText.caption,
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: openCreator,
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          v.creatorName.isEmpty
                              ? 'TikTok Creator'
                              : v.creatorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (v.creatorUsername.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '@${v.creatorUsername}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.textDim,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.tiktokCoral.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text(
                          'TikTok',
                          style: TextStyle(
                            color: AppColors.tiktokCoral,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (v.title.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Builder(
                    builder: (_) {
                      final expanded = _expandedTikTok.contains(v.id);
                      final isLong = v.title.length > 110;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildXCaption(
                            v.title,
                            maxLines: expanded ? null : 3,
                          ),
                          if (isLong)
                            GestureDetector(
                              onTap: () => setState(() {
                                if (!_expandedTikTok.remove(v.id)) {
                                  _expandedTikTok.add(v.id);
                                }
                              }),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  expanded ? 'Show less' : 'See more',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                if (v.coverUrl.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: v.shareUrl.isEmpty
                        ? null
                        : () => launchUrl(
                            Uri.parse(v.shareUrl),
                            mode: LaunchMode.externalApplication,
                          ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: v.coverUrl,
                              fit: BoxFit.cover,
                              memCacheWidth: 800,
                            ),
                            Center(
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black.withValues(alpha: 0.62),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.favorite_border_rounded,
                      size: 15,
                      color: AppColors.textDim,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _compactCount(v.likeCount),
                      style: AppText.caption.copyWith(fontSize: 12),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => _openTikTokComments(v),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.mode_comment_outlined,
                              size: 16,
                              color: AppColors.textDim,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _compactCount(v.commentCount),
                              style: AppText.caption.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.play_arrow_outlined,
                      size: 16,
                      color: AppColors.textDim,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      _compactCount(v.viewCount),
                      style: AppText.caption.copyWith(fontSize: 12),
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

  void _openTikTokComments(TikTokVideo video) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0D10),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _TikTokCommentsSheet(video: video),
    );
  }

  Widget _buildBody() {
    if (_section == 'announcements') {
      return AnnouncementsScreen(
        embedded: true,
        load: widget.loadAnnouncements,
      );
    }
    if (_section == 'tiktok') return _tiktokContent();
    if (_section == 'tutorials' || _section == 'feedback') {
      return _extraContent();
    }
    if (_loading) {
      return const FeedSkeleton(topPadding: 116);
    }
    if (_unconfigured) {
      return const Center(
        child: Text('Reels unavailable', style: TextStyle(color: Colors.white)),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(_load(reset: true)),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (_reels.isEmpty) {
      return const Center(
        child: Text('No reels yet', style: TextStyle(color: Colors.white)),
      );
    }
    final List<Object> combined = [
      for (var i = 0; i < _entries.length; i++) ...[
        _entries[i],
        if (_section == 'for-you' &&
            _tiktokVideos.isNotEmpty &&
            (i + 1) % 3 == 0 &&
            ((i + 1) ~/ 3 - 1) < _tiktokVideos.length)
          _tiktokVideos[(i + 1) ~/ 3 - 1],
      ],
    ];
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        unawaited(_loadTikTokVideos(force: true));
        await _load(reset: true);
      },
      child: ListView.separated(
      controller: widget.embedded ? null : _feedScroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 104),
      itemCount: combined.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, thickness: 0.7, color: Color(0xFF2F3336)),
      itemBuilder: (_, i) {
        final entry = combined[i];
        if (entry is TikTokVideo) {
          return _buildTikTokCard(entry);
        }
        if (entry is ReelAdSlot) {
          return _ReelAdSlot(
            key: ValueKey('reel-ad-slot-${entry.index}'),
            slot: entry,
          );
        }
        final reel = entry as Reel;
        return _PostCard(
          reel: reel,
          liked: _liked[reel.id] ?? reel.isLiked,
          likeCount: _likeCounts[reel.id] ?? reel.likeCount,
          following: _following[reel.id] ?? reel.isFollowing,
          reposted: SocialLocalStore.isReposted(reel.id),
          bookmarked: SocialLocalStore.isBookmarked(reel.id),
          onRepost: () {
            HapticFeedback.lightImpact().ignore();
            final added = SocialLocalStore.toggleRepost(reel);
            setState(() {
              if (added) {
                _reposted.add(reel.id);
              } else {
                _reposted.remove(reel.id);
              }
            });
            unawaited(
              Backend.toggleRepost(reel.id).catchError((Object _) => (
                reposted: added,
                repostCount: added ? 1 : 0,
              )),
            );
          },
          onBookmark: () {
            HapticFeedback.lightImpact().ignore();
            final added = SocialLocalStore.toggleBookmark(reel);
            setState(() {
              if (added) {
                _bookmarked.add(reel.id);
              } else {
                _bookmarked.remove(reel.id);
              }
            });
            unawaited(
              Backend.toggleBookmark(reel.id).catchError((Object _) => added),
            );
            showAppToast(
              context,
              added ? 'Added to Bookmarks' : 'Removed from Bookmarks',
              kind: AppDialogKind.confirm,
              icon: XIconKind.bookmark,
              actionLabel: added ? 'View' : null,
              onAction: added ? widget.onOpenMyProfile : null,
            );
          },
          onLike: () {
            HapticFeedback.lightImpact().ignore();
            unawaited(_toggleLike(reel));
          },
          onFollow: () => unawaited(_toggleFollow(reel)),
          onComments: () => unawaited(_openComments(reel)),
          onDelete: () => unawaited(_deleteReel(reel)),
          onProfile: widget.onOpenProfile,
          onReport: () => unawaited(_report(reel.id)),
        );
      },
      ),
    );
  }
}

class _FeedbackPostCard extends StatelessWidget {
  const _FeedbackPostCard({required this.item});

  final WebsiteFeedback item;

  @override
  Widget build(BuildContext context) {
    final name = item.username.isEmpty ? 'Member' : item.username;
    return Padding(
      key: ValueKey('feedback-post-${item.id}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.surfaceHigh,
            child: Text(name[0].toUpperCase(), style: AppText.caption),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: AppText.subtitle.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '@${name.toLowerCase()}',
                      style: AppText.caption.copyWith(color: AppColors.textDim),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(item.comment, style: AppText.body.copyWith(fontSize: 13)),
                const SizedBox(height: AppSpace.xs),
                Text(
                  'Ã¢Ëœâ€¦' * item.rating,
                  style: const TextStyle(color: AppColors.gold, fontSize: 14),
                ),
                if (item.imageUrl != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: CachedNetworkImage(
                        imageUrl: item.imageUrl!,
                        fit: BoxFit.contain,
                        fadeInDuration: Duration.zero,
                        placeholder: (_, _) =>
                            const ColoredBox(color: AppColors.bgSoft),
                        errorWidget: (_, _, _) =>
                            const ColoredBox(color: AppColors.surfaceHigh),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostCarousel extends StatefulWidget {
  const _PostCarousel({required this.reel});

  final Reel reel;

  @override
  State<_PostCarousel> createState() => _PostCarouselState();
}

class _PostCarouselState extends State<_PostCarousel> {
  int _index = 0;

  void _openViewer() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ReelImageViewer(
          reelId: widget.reel.id,
          images: widget.reel.images,
          initialIndex: _index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reel = widget.reel;
    final images = reel.images;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
      child: Semantics(
        key: ValueKey('reel-image-open-${reel.id}'),
        button: true,
        label: 'View image ${_index + 1} of ${images.length} full screen',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openViewer,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                PageView.builder(
                  key: ValueKey('reel-carousel-${reel.id}'),
                  itemCount: images.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => CachedNetworkImage(
                    key: ValueKey(
                      'reel-image-${reel.id}-${images[i].position}',
                    ),
                    imageUrl: images[i].url,
                    fit: BoxFit.cover,
                    memCacheWidth: 800,
                    errorWidget: (_, _, _) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                ),
                if (images.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < images.length; i++)
                          Semantics(
                            key: ValueKey('reel-dot-semantics-${reel.id}-$i'),
                            label:
                                'Image ${images[i].position} of ${images.length}',
                            selected: i == _index,
                            child: Container(
                              key: ValueKey('reel-dot-${reel.id}-$i'),
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i == _index
                                    ? Colors.white
                                    : Colors.white38,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _ReelImageViewer extends StatefulWidget {
  const _ReelImageViewer({
    required this.reelId,
    required this.images,
    required this.initialIndex,
  });

  final String reelId;
  final List<ReelImage> images;
  final int initialIndex;

  @override
  State<_ReelImageViewer> createState() => _ReelImageViewerState();
}

class _ReelImageViewerState extends State<_ReelImageViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return Scaffold(
      key: const ValueKey('reel-image-viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} of ${images.length}'),
        leading: IconButton(
          key: const ValueKey('reel-image-viewer-close'),
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: PageView.builder(
        key: const ValueKey('reel-viewer-pages'),
        controller: _controller,
        itemCount: images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => Semantics(
          label: 'Image ${i + 1} of ${images.length}',
          child: CachedNetworkImage(
            key: ValueKey('reel-viewer-image-${widget.reelId}-${i + 1}'),
            imageUrl: images[i].url,
            fit: BoxFit.contain,
            errorWidget: (_, _, _) => const Center(
              child: Icon(Icons.broken_image_outlined, color: Colors.white54),
            ),
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.reel,
    required this.liked,
    required this.likeCount,
    required this.following,
    this.reposted = false,
    this.bookmarked = false,
    this.onRepost,
    this.onBookmark,
    required this.onLike,
    required this.onFollow,
    required this.onComments,
    required this.onDelete,
    required this.onReport,
    this.onProfile,
  });

  final Reel reel;
  final bool liked;
  final int likeCount;
  final bool following;
  final bool reposted;
  final bool bookmarked;
  final VoidCallback? onRepost;
  final VoidCallback? onBookmark;
  final VoidCallback onLike;
  final VoidCallback onFollow;
  final VoidCallback onComments;
  final VoidCallback onDelete;
  final VoidCallback onReport;
  final ValueChanged<String>? onProfile;

  @override
  Widget build(BuildContext context) {
    final creator = reel.creator;
    final images = reel.images;
    return Container(
      key: ValueKey('reel-post-${reel.id}'),
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            key: ValueKey('reel-profile-${creator.displayName}'),
            button: onProfile != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onProfile == null ? null : () => onProfile!(creator.id),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.surfaceHigh,
                    backgroundImage:
                        creator.avatarUrl == null || creator.avatarUrl!.isEmpty
                        ? null
                        : CachedNetworkImageProvider(creator.avatarUrl!),
                    child:
                        creator.avatarUrl == null || creator.avatarUrl!.isEmpty
                        ? Text(creator.initial, style: AppText.caption)
                        : null,
                  ),
                  if (!reel.isMine && !following)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onFollow,
                        child: Container(
                          key: ValueKey('reel-follow-badge-${reel.id}'),
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black, width: 1.5),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        creator.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subtitle.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (creator.isAdmin || creator.isModerator || creator.isVerified)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified,
                          size: 15,
                          color: (creator.isAdmin || creator.isModerator)
                              ? AppColors.gold
                              : AppColors.primary,
                        ),
                      ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '@${creator.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: AppColors.textDim),
                      ),
                    ),
                  ],
                ),
                if (reel.caption.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _buildXCaption(reel.caption),
                ],
                if (images.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.sm),
                  _PostCarousel(reel: reel),
                ],
                const SizedBox(height: AppSpace.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _xAction(
                      key: ValueKey('reel-comments-${reel.id}'),
                      kind: XIconKind.reply,
                      label: _compactCount(reel.commentCount),
                      onTap: onComments,
                    ),
                    _xAction(
                      key: ValueKey('reel-repost-${reel.id}'),
                      kind: XIconKind.repost,
                      label: reposted ? '1' : '',
                      color: reposted ? AppColors.green : AppColors.textDim,
                      onTap: onRepost ?? () {},
                    ),
                    _xAction(
                      key: ValueKey('reel-like-${reel.id}'),
                      kind: XIconKind.heart,
                      filled: liked,
                      label: _compactCount(likeCount),
                      color: liked
                          ? const Color(0xFFF91880)
                          : AppColors.textDim,
                      onTap: onLike,
                    ),
                    _xAction(
                      key: ValueKey('reel-bookmark-${reel.id}'),
                      kind: XIconKind.bookmark,
                      filled: bookmarked,
                      label: '',
                      color: bookmarked ? AppColors.primary : AppColors.textDim,
                      onTap: onBookmark ?? () {},
                    ),
                    _action(
                      key: ValueKey('reel-report-${reel.id}'),
                      icon: Icons.flag_outlined,
                      label: '',
                      onTap: onReport,
                    ),
                    if (reel.isMine)
                      _action(
                        key: ValueKey('reel-delete-${reel.id}'),
                        icon: Icons.delete_outline,
                        label: '',
                        onTap: onDelete,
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

  Widget _xAction({
    required Key key,
    required XIconKind kind,
    required String label,
    required VoidCallback onTap,
    Color color = AppColors.textDim,
    bool filled = false,
  }) => Semantics(
    key: key,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            XIcon(kind, size: 17, color: color, filled: filled),
            if (label.isNotEmpty) ...[
              const SizedBox(width: AppSpace.xs),
              Text(label, style: AppText.caption.copyWith(color: color)),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _action({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = AppColors.textDim,
  }) => Semantics(
    key: key,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            if (label.isNotEmpty) ...[
              const SizedBox(width: AppSpace.xs),
              Text(label, style: AppText.caption.copyWith(color: color)),
            ],
          ],
        ),
      ),
    ),
  );
}

String _compactCount(int value) {
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)}K';
  }
  return '$value';
}

Widget _buildXCaption(String caption, {int? maxLines}) {
  final spans = <TextSpan>[];
  final regex = RegExp(r'([#@][A-Za-z0-9_]+)');
  var last = 0;
  for (final m in regex.allMatches(caption)) {
    if (m.start > last) {
      spans.add(TextSpan(text: caption.substring(last, m.start)));
    }
    spans.add(
      TextSpan(
        text: m.group(0),
        style: const TextStyle(color: AppColors.primary),
      ),
    );
    last = m.end;
  }
  if (last < caption.length) {
    spans.add(TextSpan(text: caption.substring(last)));
  }
  return Text.rich(
    TextSpan(
      style: AppText.body.copyWith(fontSize: 14.5, height: 1.38),
      children: spans,
    ),
    maxLines: maxLines,
    overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
  );
}


class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String _reason = 'spam';
  final _details = TextEditingController();

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report reel'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _reason,
            items: const [
              DropdownMenuItem(value: 'spam', child: Text('Spam')),
              DropdownMenuItem(value: 'harassment', child: Text('Harassment')),
              DropdownMenuItem(
                value: 'hate_speech',
                child: Text('Hate speech'),
              ),
              DropdownMenuItem(
                value: 'sexual_content',
                child: Text('Sexual content'),
              ),
              DropdownMenuItem(value: 'violence', child: Text('Violence')),
              DropdownMenuItem(
                value: 'illegal_content',
                child: Text('Illegal content'),
              ),
              DropdownMenuItem(value: 'other', child: Text('Other')),
            ],
            onChanged: (v) => setState(() => _reason = v ?? 'spam'),
          ),
          TextField(
            controller: _details,
            decoration: const InputDecoration(labelText: 'Details (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'reason': _reason,
            'details': _details.text.trim(),
          }),
          child: const Text('Submit report'),
        ),
      ],
    );
  }
}

class _TikTokCommentsSheet extends StatefulWidget {
  const _TikTokCommentsSheet({required this.video});

  final TikTokVideo video;

  @override
  State<_TikTokCommentsSheet> createState() => _TikTokCommentsSheetState();
}

class _TikTokCommentsSheetState extends State<_TikTokCommentsSheet> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _comments = const [];
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await Backend.tiktokComments(widget.video.id);
      if (mounted) {
        setState(() {
          _comments = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final created = await Backend.addTikTokComment(widget.video.id, text);
      if (mounted) {
        _ctrl.clear();
        setState(() {
          if (created.isNotEmpty) _comments = [..._comments, created];
          _sending = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Comments (${_comments.length})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : _comments.isEmpty
                  ? const Center(
                      child: Text(
                        'No comments yet. Be the first!',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: _comments.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final c = _comments[i];
                        final author = (c['author'] ?? 'Member').toString();
                        final avatar = (c['avatarUrl'] ?? '').toString();
                        final text = (c['text'] ?? '').toString();
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: AppColors.surfaceHigh,
                              backgroundImage: avatar.isEmpty
                                  ? null
                                  : CachedNetworkImageProvider(avatar),
                              child: avatar.isEmpty
                                  ? Text(
                                      author.isNotEmpty
                                          ? author[0].toUpperCase()
                                          : 'M',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    author,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    text,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => unawaited(_send()),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Add a comment…',
                          hintStyle: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.07),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _sending ? null : () => unawaited(_send()),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 17),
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
}

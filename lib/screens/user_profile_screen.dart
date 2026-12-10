import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_exception.dart';
import '../premium.dart';
import '../services/direct_chat_service.dart';
import '../services/worker_backend.dart';
import '../theme.dart';
import 'social_list_screen.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.userId,
    this.initialName,
    this.loader,
    this.loadBlocked,
    required this.onMessage,
    required this.onReport,
    this.onBlock,
    this.onUnblock,
    this.onFollow,
    this.onUnfollow,
    this.onOpenSocialList,
    this.loadReels,
    this.onOpenReel,
  });

  final String userId;
  final String? initialName;
  final Future<PublicUser> Function(String id)? loader;
  final Future<bool> Function(String id)? loadBlocked;
  final ValueChanged<PublicUser> onMessage;
  final VoidCallback onReport;
  final Future<bool> Function()? onBlock;
  final Future<bool> Function()? onUnblock;
  final Future<FollowState> Function(String id)? onFollow;
  final Future<FollowState> Function(String id)? onUnfollow;
  final ValueChanged<SocialListDirection>? onOpenSocialList;
  final Future<List<Reel>> Function(String userId, int offset)? loadReels;
  final ValueChanged<Reel>? onOpenReel;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late ScrollController _scroll = ScrollController();
  PublicUser? _user;
  bool _loading = true;
  bool _failed = false;
  bool _notFound = false;
  bool _blocked = false;
  bool _blocking = false;
  bool _following = false;
  int _followerCount = 0;
  bool _followBusy = false;
  List<Reel> _reels = const [];
  int _reelOffset = 0;
  bool _reelsLoading = false;
  bool _reelsFailed = false;
  bool _hasMoreReels = true;
  final _reelScroll = ScrollController();

  void _onProfileScroll() {
    if (!_scroll.hasClients ||
        !_hasMoreReels ||
        _reelsLoading ||
        _reelsFailed ||
        _scroll.position.extentAfter > 240) {
      return;
    }
    unawaited(_loadReels());
  }

  String _tab = 'posts';
  List<TikTokVideo> _tiktokVideos = const [];

  Future<void> _openMoreSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpace.md),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(
                  Icons.flag_outlined,
                  color: AppColors.textDim,
                  size: 20,
                ),
                title: const Text(
                  'Report user',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'report'),
              ),
              if (widget.onBlock != null || widget.onUnblock != null) ...[
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  enabled: !_blocking,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    _blocked
                        ? Icons.check_circle_outline
                        : Icons.block_rounded,
                    color: _blocked ? AppColors.green : AppColors.red,
                    size: 20,
                  ),
                  title: Text(
                    _blocked ? 'Unblock user' : 'Block user',
                    style: TextStyle(
                      color: _blocked ? AppColors.text : AppColors.red,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.pop(
                    sheetContext,
                    _blocked ? 'unblock' : 'block',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'report') widget.onReport();
    if (choice == 'block') unawaited(_block());
    if (choice == 'unblock') unawaited(_unblock());
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onProfileScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _reelScroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _scroll.dispose();
    _scroll = ScrollController();
    setState(() {
      _loading = true;
      _failed = false;
      _notFound = false;
    });
    try {
      final user = await (widget.loader ?? Backend.publicUser)(widget.userId);
      if (!mounted) return;
      setState(() {
        _user = user;
        _following = user.isFollowing;
        _followerCount = user.followerCount;
        _loading = false;
      });
      unawaited(_loadBlocked());
      unawaited(_loadReels());
      unawaited(_loadTikTokVideos());
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _notFound = e.kind == ApiErrorKind.notFound;
          _failed = !_notFound;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _loadBlocked() async {
    try {
      final blocked =
          await (widget.loadBlocked ?? DirectChatService().isBlocked)(
            widget.userId,
          );
      if (mounted) setState(() => _blocked = blocked);
    } catch (_) {
      // Block state is independent from the public profile.
    }
  }

  Future<void> _loadTikTokVideos() async {
    try {
      final list = await Backend.tiktokVideos(userId: widget.userId);
      if (mounted) setState(() => _tiktokVideos = list);
    } catch (_) {}
  }

  Future<void> _loadReels({bool reset = false}) async {
    if (reset) {
      _reels = const [];
      _reelOffset = 0;
      _hasMoreReels = true;
      _reelsLoading = false;
    }
    if (_reelsLoading || !_hasMoreReels) return;
    setState(() {
      _reelsLoading = true;
      _reelsFailed = false;
    });
    try {
      final List<Reel> rows;
      if (widget.loadReels != null) {
        rows = await widget.loadReels!(widget.userId, _reelOffset);
      } else {
        rows = await Backend.userReels(widget.userId, offset: _reelOffset);
      }
      final loaded = rows.length;
      if (!mounted) return;
      setState(() {
        _reels = [..._reels, ...rows];
        _reelOffset += loaded;
        _hasMoreReels = loaded == 20;
        _reelsLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _reelsLoading = false;
          _reelsFailed = true;
        });
      }
    }
  }

  Future<void> _block() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Block user?'),
        content: const Text(
          'You will not be able to send or receive private messages with this user.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _blocking = true);
    final ok = await widget.onBlock?.call() ?? false;
    if (!mounted) return;
    setState(() => _blocking = false);
    if (ok) {
      setState(() => _blocked = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not block user. Try again.')),
      );
    }
  }

  Future<void> _unblock() async {
    setState(() => _blocking = true);
    final ok = await widget.onUnblock?.call() ?? false;
    if (!mounted) return;
    setState(() => _blocking = false);
    if (ok) {
      setState(() => _blocked = false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not unblock user. Try again.')),
      );
    }
  }

  Future<void> _toggleFollow() => _setFollowing(!_following);

  Future<void> _setFollowing(bool next) async {
    if (_followBusy || _user == null || _user!.isSelf) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final previous = _following;
    final previousCount = _followerCount;
    setState(() {
      _followBusy = true;
      _following = next;
      _followerCount = (previousCount + (next ? 1 : -1))
          .clamp(0, 1 << 31)
          .toInt();
    });
    try {
      final state = next
          ? await widget.onFollow?.call(widget.userId)
          : await widget.onUnfollow?.call(widget.userId);
      if (state == null) throw StateError('Follow action unavailable');
      if (!mounted) return;
      setState(() {
        _followBusy = false;
        _following = state.isFollowing;
        _followerCount = state.followerCount;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _followBusy = false;
        _following = previous;
        _followerCount = previousCount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not ${next ? 'follow' : 'unfollow'}. Try again.',
          ),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => unawaited(_setFollowing(next)),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Profile',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'More actions',
            onPressed: _openMoreSheet,
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: AppColors.text,
              size: 22,
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _notFound
          ? const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Profile unavailable',
              message: 'This account is no longer available.',
            )
          : _failed
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load profile',
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            )
          : _body(_user!),
    );
  }

  Widget _body(PublicUser user) {
    return ListView(
      controller: _scroll,
      key: const ValueKey('profile-scroll'),
      padding: EdgeInsets.zero,
      children: [
        _header(user),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 10, AppSpace.lg, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!user.isSelf)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: _blocked || _blocking
                            ? null
                            : () => widget.onMessage(_user!),
                        icon: const Icon(
                          Icons.mail_outline_rounded,
                          size: 16,
                        ),
                        label: Text(
                          _blocked ? 'Blocked' : 'Message',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.text,
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                    if (widget.onFollow != null ||
                        widget.onUnfollow != null) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        label: _following
                            ? 'Unfollow ${_displayName(user)}'
                            : 'Follow ${_displayName(user)}',
                        child: SizedBox(
                          height: 36,
                          child: _following
                              ? OutlinedButton(
                                  onPressed: _followBusy ? null : _toggleFollow,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.text,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'Following',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              : FilledButton(
                                  onPressed: _followBusy ? null : _toggleFollow,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.text,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'Follow',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ],
                )
              else
                const SizedBox(height: 36),
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _displayName(user),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (user.isAdmin || user.isModerator || user.isVerified) ...[
                    const SizedBox(width: 5),
                    Icon(
                      Icons.verified_rounded,
                      size: 18,
                      color: user.isAdmin
                          ? AppColors.gold
                          : user.isModerator
                          ? AppColors.green
                          : AppColors.primary,
                    ),
                  ],
                ],
              ),
              if (user.username.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '@${user.username}',
                  style: const TextStyle(
                    color: AppColors.textDim,
                    fontSize: 13.5,
                  ),
                ),
              ],
              if (_tiktokVideos.isNotEmpty) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () {
                    final raw = _tiktokVideos.first.shareUrl;
                    if (raw.isEmpty) return;
                    final m = RegExp(
                      r'https?://[^/]*tiktok\.com/@[^/?#]+',
                    ).firstMatch(raw);
                    final target = m?.group(0) ?? raw;
                    launchUrl(
                      Uri.parse(target),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      color: AppColors.tiktokCoral.withValues(alpha: 0.14),
                      border: Border.all(
                        color: AppColors.tiktokCoral.withValues(alpha: 0.40),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.music_note_rounded,
                          size: 13,
                          color: AppColors.tiktokCoral,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'View on TikTok',
                          style: TextStyle(
                            color: AppColors.tiktokCoral,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 3),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 12,
                          color: AppColors.tiktokCoral,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (user.bio.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  user.bio,
                  key: const ValueKey('profile-bio'),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
              if (_memberSince(user.createdAt).isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: AppColors.textDim,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Member since ${_memberSince(user.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _stat(
                    'Following',
                    user.followingCount,
                    onTap: widget.onOpenSocialList == null
                        ? null
                        : () => widget.onOpenSocialList!(
                            SocialListDirection.following,
                          ),
                  ),
                  _stat(
                    'Followers',
                    _followerCount,
                    onTap: widget.onOpenSocialList == null
                        ? null
                        : () => widget.onOpenSocialList!(
                            SocialListDirection.followers,
                          ),
                  ),
                  _stat('Posts', user.reelCount),
                  _stat('Likes', user.likeCount),
                ],
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 12, AppSpace.lg, 10),
          child: Container(
            height: 42,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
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
            child: Row(
              children: [
                for (final (id, label) in const [
                  ('posts', 'Posts'),
                  ('tiktok', 'TikTok'),
                  ('reposts', 'Reposts'),
                  ('likes', 'Likes'),
                ])
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() => _tab = id);
                        if (id == 'tiktok' && _tiktokVideos.isEmpty) {
                          unawaited(_loadTikTokVideos());
                        }
                      },
                      child: AnimatedContainer(
                        key: id == 'posts' && _tab == 'posts'
                            ? const ValueKey('public-profile-posts-indicator')
                            : null,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          gradient: _tab == id
                              ? LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: 0.28),
                                    Colors.white.withValues(alpha: 0.10),
                                  ],
                                )
                              : null,
                          border: _tab == id
                              ? Border.all(
                                  color: Colors.white.withValues(alpha: 0.36),
                                )
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: _tab == id ? Colors.white : Colors.white60,
                              fontSize: 13,
                              fontWeight: _tab == id
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_tab == 'tiktok')
          _tiktokVideos.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: EmptyState(
                    icon: Icons.music_note_rounded,
                    title: 'No TikTok videos',
                    message: 'This user has not linked TikTok videos yet.',
                  ),
                )
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 2,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: _tiktokVideos.length,
                  itemBuilder: (_, i) {
                    final v = _tiktokVideos[i];
                    return GestureDetector(
                      onTap: v.shareUrl.isEmpty
                          ? null
                          : () => launchUrl(
                              Uri.parse(v.shareUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          v.coverUrl.isEmpty
                              ? const ColoredBox(
                                  color: AppColors.surfaceHigh,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    color: AppColors.textDim,
                                  ),
                                )
                              : CachedNetworkImage(
                                  imageUrl: v.coverUrl,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 400,
                                ),
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${v.viewCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                )
        else if (_tab == 'reposts')
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: EmptyState(
              icon: Icons.repeat_rounded,
              title: 'No reposts yet',
              message: 'Posts this user reposts will appear here.',
            ),
          )
        else if (_tab == 'likes')
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'No public likes yet',
              message: 'Liked posts will appear here.',
            ),
          )
        else
          _reelsSection(),
      ],
    );
  }

  Widget _reelsSection() {
    if (_reelsLoading && _reels.isEmpty) {
      return const SizedBox(
        height: 120,
        child: ColoredBox(color: AppColors.surface),
      );
    }
    if (widget.onOpenReel != null && _reels.isNotEmpty) {
      return GridView.builder(
        controller: _reelScroll,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
          childAspectRatio: 0.75,
        ),
        itemCount: _reels.length,
        itemBuilder: (_, index) {
          final reel = _reels[index];
          return GestureDetector(
            key: ValueKey('profile-reel-${reel.id}'),
            onTap: () => widget.onOpenReel!(reel),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (reel.posterUrl != null)
                  CachedNetworkImage(
                    imageUrl: reel.posterUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => _reelPlaceholder(),
                  )
                else
                  _reelPlaceholder(),
                const Center(
                  child: Icon(Icons.play_arrow_rounded, color: Colors.white),
                ),
              ],
            ),
          );
        },
      );
    }
    if (_reelsFailed && _reels.isEmpty) {
      return Center(
        child: TextButton(
          onPressed: () => _loadReels(reset: true),
          child: const Text('Could not load reels. Retry'),
        ),
      );
    }
    if (_reels.isEmpty) {
      return const GlowCard(
        padding: EdgeInsets.all(AppSpace.xl),
        child: Column(
          children: [
            Icon(
              Icons.movie_outlined,
              color: AppColors.textDim,
              size: AppIcon.xl,
            ),
            SizedBox(height: AppSpace.sm),
            Text('No reels yet', style: AppText.subtitle),
          ],
        ),
      );
    }
    return GridView.builder(
      controller: _reelScroll,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: _reels.length,
      itemBuilder: (_, index) {
        final reel = _reels[index];
        return GestureDetector(
          key: ValueKey('profile-reel-${reel.id}'),
          onTap: widget.onOpenReel == null
              ? null
              : () => widget.onOpenReel!(reel),
          child: SizedBox(
            height: 160,
            child: Semantics(
              label: 'Open reel ${index + 1}',
              button: widget.onOpenReel != null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (reel.posterUrl != null)
                      CachedNetworkImage(
                        imageUrl: reel.posterUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => _reelPlaceholder(),
                      )
                    else
                      _reelPlaceholder(),
                    const Center(
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _reelPlaceholder() => const ColoredBox(
    color: AppColors.surface,
    child: Center(child: Icon(Icons.movie_outlined, color: AppColors.textDim)),
  );

  Widget _header(PublicUser user) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        key: const ValueKey('public-profile-tiktok-header'),
        width: double.infinity,
        height: 120,
        color: AppColors.surface,
        child: user.coverUrl == null || user.coverUrl!.isEmpty
            ? null
            : CachedNetworkImage(
                imageUrl: user.coverUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
      ),
      Positioned(
        left: AppSpace.lg,
        bottom: -38,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Colors.black,
            shape: BoxShape.circle,
          ),
          child: CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.surfaceHigh,
            backgroundImage: user.avatarUrl == null
                ? null
                : CachedNetworkImageProvider(user.avatarUrl!),
            child: user.avatarUrl == null
                ? Text(_initial(user), style: AppText.display)
                : null,
          ),
        ),
      ),
    ],
  );

  Widget _stat(String label, int value, {VoidCallback? onTap}) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Semantics(
          button: onTap != null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                groupDigits(value),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      );

  static String _displayName(PublicUser user) {
    final name = user.displayName.trim();
    if (name.isNotEmpty) return name;
    if (user.username.trim().isNotEmpty) return user.username.trim();
    return 'Member #${user.id}';
  }

  static String _initial(PublicUser user) {
    final name = _displayName(user);
    return name.isEmpty ? 'G' : String.fromCharCode(name.runes.first);
  }

  static String _memberSince(String raw) {
    final date = DateTime.tryParse(raw);
    if (date == null) return '';
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }
}

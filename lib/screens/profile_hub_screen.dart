import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_dialogs.dart';
import '../premium.dart';
import '../services/social_local_store.dart';
import '../services/worker_backend.dart';
import '../theme.dart';
import '../x_icons.dart';
import 'social_list_screen.dart';

class ProfileHubScreen extends StatefulWidget {
  const ProfileHubScreen({
    super.key,
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    required this.isAdmin,
    required this.onOpenKeys,
    required this.onOpenWallet,
    required this.onOpenFeedback,
    required this.onOpenAdmin,
    required this.onOpenSettings,
    required this.onOpenShare,
    this.loadProfile,
    this.loadReels,
    this.onOpenReel,
    this.onOpenUserProfile,
    this.onSaveProfile,
    this.onPickCover,
  });

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final bool isAdmin;
  final VoidCallback onOpenKeys;
  final VoidCallback onOpenWallet;
  final VoidCallback onOpenFeedback;
  final VoidCallback onOpenAdmin;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenShare;
  final Future<PublicUser> Function(String id)? loadProfile;
  final Future<List<Reel>> Function(String id, int offset)? loadReels;
  final ValueChanged<Reel>? onOpenReel;
  final ValueChanged<String>? onOpenUserProfile;
  final Future<void> Function({required String bio, String? cover})?
  onSaveProfile;
  final Future<String> Function()? onPickCover;

  @override
  State<ProfileHubScreen> createState() => _ProfileHubScreenState();
}

class _ProfileHubScreenState extends State<ProfileHubScreen>
    with WidgetsBindingObserver {
  PublicUser? _profile;
  List<Reel> _reels = const [];
  bool _profileLoading = true;
  bool _profileFailed = false;
  bool _reelsLoading = false;
  bool _reelsFailed = false;
  int _reelOffset = 0;
  bool _hasMoreReels = true;
  String _tab = 'posts';
  List<Claim> _claims = const [];
  bool _claimsLoading = false;
  bool _claimsLoaded = false;
  TikTokStatus _tiktok = const TikTokStatus(connected: false);
  List<Reel> _apiReposts = const [];
  bool _repostsLoading = false;
  bool _repostsLoaded = false;
  List<Reel> _apiBookmarks = const [];
  bool _bookmarksLoading = false;
  bool _bookmarksLoaded = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    SocialLocalStore.revision.addListener(_onLocalStoreChanged);
    unawaited(_loadProfile());
    unawaited(_loadReels());
    unawaited(_loadTikTok());
  }

  Future<void> _loadTikTok() async {
    try {
      final st = await Backend.tiktokStatus();
      if (mounted) setState(() => _tiktok = st);
    } catch (_) {}
  }

  Future<void> _handleTikTok() async {
    if (_tiktok.connected) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Disconnect TikTok?'),
          content: Text(
            'Connected as ${_tiktok.displayName}. Unlink this account?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
              child: const Text('Disconnect'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      try {
        await Backend.tiktokDisconnect();
        if (mounted) {
          setState(() => _tiktok = const TikTokStatus(connected: false));
          showAppToast(context, 'TikTok disconnected');
        }
      } catch (e) {
        if (mounted) {
          showAppToast(context, 'Failed: $e', kind: AppDialogKind.error);
        }
      }
      return;
    }
    try {
      final url = await Backend.tiktokAuthUrl();
      if (url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          'Could not start TikTok login: $e',
          kind: AppDialogKind.error,
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadTikTok());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SocialLocalStore.revision.removeListener(_onLocalStoreChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onLocalStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadReposts() async {
    if (_repostsLoading) return;
    setState(() => _repostsLoading = true);
    try {
      final items = await Backend.myReposts();
      if (!mounted) return;
      setState(() {
        _apiReposts = items;
        _repostsLoading = false;
        _repostsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _repostsLoading = false;
        _repostsLoaded = true;
      });
    }
  }

  Future<void> _loadBookmarks() async {
    if (_bookmarksLoading) return;
    setState(() => _bookmarksLoading = true);
    try {
      final items = await Backend.myBookmarks();
      if (!mounted) return;
      setState(() {
        _apiBookmarks = items;
        _bookmarksLoading = false;
        _bookmarksLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _bookmarksLoading = false;
        _bookmarksLoaded = true;
      });
    }
  }

  Future<void> _loadClaims() async {
    if (_claimsLoading) return;
    setState(() => _claimsLoading = true);
    try {
      final items = await Backend.myClaims();
      if (!mounted) return;
      setState(() {
        _claims = items;
        _claimsLoading = false;
        _claimsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _claimsLoading = false;
        _claimsLoaded = true;
      });
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients ||
        !_hasMoreReels ||
        _reelsLoading ||
        _reelsFailed ||
        _scroll.position.extentAfter > 240) {
      return;
    }
    unawaited(_loadReels());
  }

  Future<void> _loadProfile() async {
    setState(() {
      _profileLoading = true;
      _profileFailed = false;
    });
    try {
      final profile = await (widget.loadProfile ?? Backend.publicUser)(
        widget.userId,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _profileLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _profileLoading = false;
        _profileFailed = true;
      });
    }
  }

  Future<void> _loadReels({bool reset = false}) async {
    if (reset) {
      setState(() {
        _reels = const [];
        _reelOffset = 0;
        _hasMoreReels = true;
        _reelsLoading = false;
        _reelsFailed = false;
      });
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
      if (!mounted) return;
      setState(() {
        _reels = [..._reels, ...rows];
        _reelOffset += rows.length;
        _hasMoreReels = rows.length == 20;
        _reelsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reelsLoading = false;
        _reelsFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final name = profile?.displayName ?? widget.displayName;
    final username = profile?.username ?? '';
    final avatar = profile?.avatarUrl ?? widget.avatarUrl;
    final initial = name.trim().isEmpty ? 'G' : name.trim()[0].toUpperCase();

    return Scaffold(
      backgroundColor: Colors.black,
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: () async {
          await _loadProfile();
          await _loadReels(reset: true);
          await _loadTikTok();
        },
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 104),
          children: [
            _header(avatar, initial, profile?.coverUrl),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 10, AppSpace.lg, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: _tiktok.connected
                            ? 'TikTok Connected (${_tiktok.displayName})'
                            : 'Connect TikTok',
                        child: GestureDetector(
                          onTap: () => unawaited(_handleTikTok()),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: _tiktok.connected
                                        ? [
                                            AppColors.green.withValues(
                                              alpha: 0.24,
                                            ),
                                            AppColors.green.withValues(
                                              alpha: 0.08,
                                            ),
                                          ]
                                        : [
                                            Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            Colors.white.withValues(
                                              alpha: 0.05,
                                            ),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: _tiktok.connected
                                        ? AppColors.green.withValues(
                                            alpha: 0.55,
                                          )
                                        : Colors.white.withValues(alpha: 0.24),
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    size: 18,
                                    color: _tiktok.connected
                                        ? AppColors.green
                                        : Colors.white,
                                  ),
                                ),
                              ),
                              if (_tiktok.connected)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: AppColors.green,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.black,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: widget.onOpenKeys,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0.05),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                            ),
                          ),
                          child: const Center(
                            child: XIcon(
                              XIconKind.key,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: GestureDetector(
                          key: const ValueKey('profile-edit'),
                          onTap: _openEditSheet,
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: 0.18),
                                  Colors.white.withValues(alpha: 0.06),
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.26),
                              ),
                            ),
                            child: const Center(
                              widthFactor: 1,
                              child: Text(
                                'Edit profile',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name.isEmpty ? 'Ghosst member' : name,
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
                      if (widget.isAdmin ||
                          (profile?.isAdmin ?? false) ||
                          (profile?.isModerator ?? false) ||
                          (profile?.isVerified ?? false)) ...[
                        const SizedBox(width: 5),
                        Icon(
                          Icons.verified_rounded,
                          size: 18,
                          color: (widget.isAdmin || (profile?.isAdmin ?? false))
                              ? AppColors.gold
                              : (profile?.isModerator ?? false)
                              ? AppColors.green
                              : AppColors.primary,
                        ),
                      ],
                    ],
                  ),
                  if (username.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '@$username',
                      style: const TextStyle(
                        color: AppColors.textDim,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    key: const ValueKey('profile-bio'),
                    (profile?.bio ?? '').trim().isNotEmpty
                        ? (profile?.bio ?? '').trim()
                        : 'Official drops, updates, and community posts.',
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  if (_profileLoading) ...[
                    const SizedBox(height: AppSpace.sm),
                    const LinearProgressIndicator(),
                  ],
                  if (_profileFailed) ...[
                    const SizedBox(height: AppSpace.sm),
                    Row(
                      children: [
                        const Text(
                          'Could not load profile',
                          style: AppText.caption,
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _loadProfile,
                          child: const Text('Retry'),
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
                        profile?.followingCount ?? 0,
                        onTap: () =>
                            _openSocialList(SocialListDirection.following),
                      ),
                      _stat(
                        'Followers',
                        profile?.followerCount ?? 0,
                        onTap: () =>
                            _openSocialList(SocialListDirection.followers),
                      ),
                      _stat('Posts', profile?.reelCount ?? _reels.length),
                      _stat('Likes', profile?.likeCount ?? 0),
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
                      ('reposts', 'Reposts'),
                      ('bookmarks', 'Bookmarks'),
                      ('claimed', 'Claimed'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            setState(() => _tab = id);
                            if (id == 'reposts' && !_repostsLoaded) {
                              unawaited(_loadReposts());
                            }
                            if (id == 'bookmarks' && !_bookmarksLoaded) {
                              unawaited(_loadBookmarks());
                            }
                            if (id == 'claimed' && !_claimsLoaded) {
                              unawaited(_loadClaims());
                            }
                          },
                          child: AnimatedContainer(
                            key: id == 'posts' && _tab == 'posts'
                                ? const ValueKey('profile-posts-indicator')
                                : null,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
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
                                      color: Colors.white.withValues(
                                        alpha: 0.36,
                                      ),
                                    )
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _tab == id
                                      ? Colors.white
                                      : Colors.white60,
                                  fontSize: 12.5,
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
            if (_tab == 'reposts')
              _repostsLoading && _apiReposts.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpace.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _localReelsSection(
                      _apiReposts.isNotEmpty
                          ? _apiReposts
                          : SocialLocalStore.reposts,
                      emptyTitle: 'No reposts yet',
                      emptyMessage: 'Posts you repost will appear here.',
                    )
            else if (_tab == 'bookmarks')
              _bookmarksLoading && _apiBookmarks.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpace.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _localReelsSection(
                      _apiBookmarks.isNotEmpty
                          ? _apiBookmarks
                          : SocialLocalStore.bookmarks,
                      emptyTitle: 'No bookmarks yet',
                      emptyMessage: 'Save posts to find them easily here.',
                    )
            else if (_tab == 'claimed')
              _claimedSection()
            else if (_reelsLoading && _reels.isEmpty)
              const LinearProgressIndicator()
            else if (_reelsFailed && _reels.isEmpty)
              EmptyState(
                icon: Icons.video_library_outlined,
                title: 'Could not load reels',
                message: 'Check your connection and try again.',
                action: TextButton(
                  onPressed: () => _loadReels(reset: true),
                  child: const Text('Retry'),
                ),
              )
            else if (_reels.isEmpty)
              const EmptyState(
                icon: Icons.video_library_outlined,
                title: 'No reels yet',
                message: 'Your image posts will appear here.',
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                  childAspectRatio: 0.75,
                ),
                itemCount: _reels.length,
                itemBuilder: (context, index) {
                  final reel = _reels[index];
                  final imageUrl =
                      reel.posterUrl ??
                      (reel.images.isEmpty ? '' : reel.images.first.url);
                  return Semantics(
                    button: widget.onOpenReel != null,
                    label: 'Reel ${reel.id}',
                    child: InkWell(
                      key: ValueKey('profile-reel-${reel.id}'),
                      onTap: widget.onOpenReel == null
                          ? null
                          : () => widget.onOpenReel!(reel),
                      child: imageUrl.isEmpty
                          ? const ColoredBox(
                              color: AppColors.surfaceHigh,
                              child: Center(
                                child: Icon(
                                  Icons.image_not_supported_outlined,
                                  color: AppColors.textDim,
                                ),
                              ),
                            )
                          : CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => const ColoredBox(
                                color: AppColors.surfaceHigh,
                              ),
                              errorWidget: (_, _, _) => const ColoredBox(
                                color: AppColors.surfaceHigh,
                                child: Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: AppColors.textDim,
                                  ),
                                ),
                              ),
                            ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<String> _pickCover() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = picked?.files.singleOrNull?.path;
    if (path == null) return '';
    return Backend.uploadCover(path);
  }

  Future<void> _openEditSheet() async {
    final result = await showModalBottomSheet<Map<String, String?>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _ProfileEditSheet(
        bio: (_profile?.bio ?? '').trim(),
        onPickCover: widget.onPickCover ?? _pickCover,
      ),
    );
    if (result == null || !mounted) return;
    try {
      final save = widget.onSaveProfile ??
          ({required String bio, String? cover}) async {
            await Backend.updateBio(bio, cover: cover);
          };
      await save(bio: result['bio'] ?? '', cover: result['cover']);
      if (mounted) await _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save profile: $e')),
        );
      }
    }
  }

  Widget _headerIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Key? key,
  }) => Container(
    key: key,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: 0.62),
          Colors.black.withValues(alpha: 0.42),
        ],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
    ),
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    ),
  );

  Widget _header(String? avatar, String initial, String? coverUrl) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        key: const ValueKey('profile-tiktok-header'),
        width: double.infinity,
        height: 148,
        color: AppColors.surface,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              key: const ValueKey('profile-cover-band'),
              child: coverUrl == null || coverUrl.isEmpty
                  ? null
                  : CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
            ),
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, right: AppSpace.lg),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.isAdmin) ...[
                        _headerIconBtn(
                          icon: Icons.admin_panel_settings_outlined,
                          tooltip: 'Admin',
                          onTap: widget.onOpenAdmin,
                        ),
                        const SizedBox(width: 8),
                      ],
                      _headerIconBtn(
                        icon: Icons.share_outlined,
                        tooltip: 'Share app',
                        onTap: widget.onOpenShare,
                      ),
                      const SizedBox(width: 8),
                      _headerIconBtn(
                        key: const ValueKey('profile-menu'),
                        icon: Icons.settings_outlined,
                        tooltip: 'Settings',
                        onTap: widget.onOpenSettings,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
            backgroundImage: avatar == null || avatar.isEmpty
                ? null
                : CachedNetworkImageProvider(avatar),
            child: avatar == null || avatar.isEmpty
                ? Text(initial, style: AppText.display)
                : null,
          ),
        ),
      ),
    ],
  );

  void _openSocialList(SocialListDirection direction) {
    final id = widget.userId;
    if (id.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SocialListScreen(
          userId: id,
          direction: direction,
          onOpenProfile: (uid) async {
            widget.onOpenUserProfile?.call(uid);
          },
        ),
      ),
    );
  }

  Widget _localReelsSection(
    List<Reel> items, {
    required String emptyTitle,
    required String emptyMessage,
  }) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: EmptyState(
          icon: Icons.bookmark_border_rounded,
          title: emptyTitle,
          message: emptyMessage,
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 0.75,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final reel = items[index];
        final imageUrl =
            reel.posterUrl ??
            (reel.images.isEmpty ? '' : reel.images.first.url);
        return InkWell(
          onTap: widget.onOpenReel == null
              ? null
              : () => widget.onOpenReel!(reel),
          child: imageUrl.isEmpty
              ? Container(
                  color: AppColors.surface,
                  padding: const EdgeInsets.all(8),
                  child: Center(
                    child: Text(
                      reel.caption,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                )
              : CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.cover),
        );
      },
    );
  }

  Widget _claimedSection() {
    if (_claimsLoading && _claims.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_claims.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: EmptyState(
          icon: Icons.vpn_key_outlined,
          title: 'No claimed items yet',
          message: 'Keys and APKs you claim from the Shop appear here.',
        ),
      );
    }
    return Column(
      children: [
        for (final claim in _claims)
          Material(
            color: Colors.black,
            child: InkWell(
              onTap: widget.onOpenKeys,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Center(
                        child: XIcon(
                          XIconKind.key,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            claim.productName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            claim.downloadUrl.isEmpty
                                ? 'License Key'
                                : 'APK / File',
                            style: const TextStyle(
                              color: AppColors.textDim,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textDim,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _stat(String label, int value, {VoidCallback? onTap}) {
    final child = Row(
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
          style: const TextStyle(color: AppColors.textDim, fontSize: 13.5),
        ),
      ],
    );
    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }
}

class _ProfileEditSheet extends StatefulWidget {
  const _ProfileEditSheet({required this.bio, required this.onPickCover});

  final String bio;
  final Future<String> Function() onPickCover;

  @override
  State<_ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends State<_ProfileEditSheet> {
  late final TextEditingController _bio = TextEditingController(text: widget.bio);
  String? _cover;

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: AppSpace.lg,
      right: AppSpace.lg,
      top: AppSpace.lg,
      bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Edit profile', style: AppText.title),
        const SizedBox(height: AppSpace.md),
        TextField(
          key: const ValueKey('profile-bio-field'),
          controller: _bio,
          maxLength: 300,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Bio',
            filled: true,
            fillColor: AppColors.surfaceHigh,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        FilledButton.icon(
          key: const ValueKey('profile-cover-pick'),
          onPressed: () async {
            try {
              final url = await widget.onPickCover();
              if (url.isNotEmpty && mounted) setState(() => _cover = url);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not upload cover: $e')),
                );
              }
            }
          },
          icon: const Icon(Icons.image_outlined),
          label: Text(_cover == null ? 'Change cover' : 'Cover updated'),
        ),
        const SizedBox(height: AppSpace.sm),
        FilledButton(
          key: const ValueKey('profile-save'),
          onPressed: () => Navigator.pop(context, {
            'bio': _bio.text.trim(),
            if (_cover != null) 'cover': _cover,
          }),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

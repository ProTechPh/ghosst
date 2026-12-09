import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/worker_backend.dart';
import '../theme.dart';
import '../x_icons.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.searchUsers,
    this.searchReels,
    this.onOpenProfile,
    this.onOpenReel,
  });

  final Future<List<ChatUserSummary>> Function(String)? searchUsers;
  final Future<List<Reel>> Function(String)? searchReels;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<Reel>? onOpenReel;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _input = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _tab = 'For you';
  bool _loadingSuggested = true;
  List<ChatUserSummary> _suggested = const [];
  List<Product> _storeProducts = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadSuggested());
  }

  Future<void> _loadSuggested() async {
    try {
      final results = await Future.wait<Object?>([
        Backend.reels(feed: 'for-you')
            .then<List<Reel>>((p) => p.reels)
            .catchError((_) => <Reel>[]),
        Backend.products().catchError((_) => <Product>[]),
      ]);
      final reels = results[0] as List<Reel>;
      final products = results[1] as List<Product>;
      final seen = <String>{};
      final creators = <ChatUserSummary>[];
      for (final reel in reels) {
        final c = reel.creator;
        if (c.id.isEmpty || !seen.add(c.id)) continue;
        creators.add(
          ChatUserSummary(
            id: c.id,
            name: c.displayName.isNotEmpty ? c.displayName : c.username,
            avatarUrl: c.avatarUrl,
            isVerified: c.isVerified || c.isAdmin || c.isModerator,
          ),
        );
        if (creators.length >= 6) break;
      }
      if (mounted) {
        setState(() {
          _suggested = creators;
          _storeProducts = products;
          _loadingSuggested = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSuggested = false);
    }
  }
  List<ChatUserSummary> _users = const [];
  List<Reel> _reels = const [];
  bool _usersLoading = false;
  bool _reelsLoading = false;
  bool _usersFailed = false;
  bool _reelsFailed = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() {
      _query = query;
      _users = const [];
      _reels = const [];
      _usersLoading = false;
      _reelsLoading = false;
      _usersFailed = false;
      _reelsFailed = false;
    });
    if (query.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runUsers(query));
      unawaited(_runReels(query));
    });
  }

  Future<void> _runUsers(String query) async {
    setState(() {
      _usersLoading = true;
      _usersFailed = false;
    });
    try {
      final rows = await (widget.searchUsers ?? Backend.searchUsers)(query);
      if (!mounted) return;
      setState(() {
        _users = rows;
        _usersLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _usersLoading = false;
          _usersFailed = true;
        });
      }
    }
  }

  Future<void> _runReels(String query) async {
    setState(() {
      _reelsLoading = true;
      _reelsFailed = false;
    });
    try {
      final rows = await (widget.searchReels ?? Backend.searchReels)(query);
      if (!mounted) return;
      setState(() {
        _reels = rows;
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

  void _openUser(ChatUserSummary user) {
    Navigator.of(context).pop();
    widget.onOpenProfile?.call(user.id);
  }

  void _openReel(Reel reel) {
    Navigator.of(context).pop();
    widget.onOpenReel?.call(reel);
  }

  Widget _section({
    required String title,
    required bool loading,
    required bool failed,
    required bool empty,
    required String emptyKey,
    required String retryKey,
    required VoidCallback onRetry,
    required Widget child,
  }) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            AppSpace.xs,
          ),
          child: Text(
            title,
            style: AppText.caption.copyWith(color: AppColors.primary),
          ),
        ),
        if (loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (failed)
          Expanded(
            child: Center(
              key: ValueKey(retryKey.replaceFirst('-retry', '-error')),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load results'),
                  TextButton(
                    key: ValueKey(retryKey),
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        else if (empty)
          Expanded(child: Center(child: Text('Nothing here', key: ValueKey(emptyKey))))
        else
          Expanded(child: child),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Container(
          height: 38,
          margin: const EdgeInsets.only(right: AppSpace.sm),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const XIcon(
                XIconKind.search,
                size: 16,
                color: AppColors.textDim,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const ValueKey('search-input'),
                  controller: _input,
                  autofocus: true,
                  onChanged: _onChanged,
                  style: AppText.body.copyWith(fontSize: 13.5),
                  decoration: const InputDecoration(
                    hintText: 'Search Ghosst',
                    hintStyle: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 13.5,
                    ),
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('search-clear'),
            tooltip: 'Clear search',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () {
              _input.clear();
              _onChanged('');
            },
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          // X-style For you | Trending | Store | People underline tabs
          Container(
            color: Colors.black,
            child: Row(
              children: [
                for (final t in const ['For you', 'Trending', 'Store', 'People'])
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _tab = t),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              t,
                              style: TextStyle(
                                color: _tab == t
                                    ? Colors.white
                                    : AppColors.textDim,
                                fontSize: 12.5,
                                fontWeight: _tab == t
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            width: 40,
                            height: 3,
                            decoration: BoxDecoration(
                              color: _tab == t
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          if (_query.length < 2)
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (_loadingSuggested)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: AppColors.primary,
                      backgroundColor: Colors.transparent,
                    ),
                  if (_tab == 'For you' || _tab == 'Trending') ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        AppSpace.sm,
                      ),
                      child: Text(
                        'Trending on Ghosst',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    for (final item in const [
                      ('Store Drop · Trending', 'Panel', 'Popular license key'),
                      ('Gaming · Trending', 'FPS', 'Booster & configs'),
                      ('Community · Trending', 'Coins', 'Earn & tips'),
                    ])
                      InkWell(
                        onTap: () {
                          _input.text = item.$2;
                          _onChanged(item.$2);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.lg,
                            vertical: AppSpace.md,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.$1,
                                style: AppText.caption.copyWith(fontSize: 11),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.$2,
                                style: AppText.subtitle.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.$3,
                                style: AppText.caption.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (_tab == 'Store') ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        AppSpace.sm,
                      ),
                      child: Text(
                        'Popular in Store',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    for (final p in _storeProducts)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                          vertical: AppSpace.md,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.subtitle.copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.isKey ? 'License Key' : 'Direct APK'} · ${p.claimedCount} claimed',
                                    style: AppText.caption.copyWith(
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${p.cost} coins',
                              style: AppText.figure.copyWith(
                                color: AppColors.tiktokCoral,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if ((_tab == 'For you' || _tab == 'People') &&
                      _suggested.isNotEmpty) ...[
                    if (_tab == 'For you')
                      const Divider(height: 1, color: AppColors.border),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        AppSpace.xs,
                      ),
                      child: Text(
                        'Who to follow',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    for (final u in _suggested)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                        ),
                        child: _userRow(u),
                      ),
                  ],
                ],
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (_usersLoading || _reelsLoading)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: AppColors.primary,
                      backgroundColor: Colors.transparent,
                    ),
                  if (_tab != 'Store' && _users.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        AppSpace.xs,
                      ),
                      child: Text(
                        'People',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    for (var i = 0; i < _users.length; i++) ...[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          indent: AppSpace.lg,
                          endIndent: AppSpace.lg,
                          color: AppColors.border,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                        ),
                        child: _userRow(_users[i]),
                      ),
                    ],
                    const Divider(height: 1, color: AppColors.border),
                  ],
                  if (_tab != 'People' && _reels.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        AppSpace.xs,
                      ),
                      child: Text(
                        'Posts',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    for (var i = 0; i < _reels.length; i++) ...[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          indent: AppSpace.lg,
                          endIndent: AppSpace.lg,
                          color: AppColors.border,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                        ),
                        child: _reelRow(_reels[i]),
                      ),
                    ],
                  ],
                  if (!_usersLoading &&
                      !_reelsLoading &&
                      _users.isEmpty &&
                      _reels.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpace.huge),
                      child: EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No results',
                        message: 'Try searching for another name or keyword.',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _userRow(ChatUserSummary user) => InkWell(
    key: ValueKey('search-user-${user.id}'),
    onTap: () => _openUser(user),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.surfaceHigh,
            backgroundImage:
                user.avatarUrl == null || user.avatarUrl!.isEmpty
                ? null
                : CachedNetworkImageProvider(user.avatarUrl!),
            child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                ? Text(user.initial, style: AppText.caption)
                : null,
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subtitle.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (user.isVerified)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
                Text(
                  '@${user.name.toLowerCase()}',
                  style: AppText.caption.copyWith(color: AppColors.textDim),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF3F4),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: const Text(
              'View',
              style: TextStyle(
                color: Color(0xFF0F1419),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _reelRow(Reel reel) => InkWell(
    key: ValueKey('search-reel-${reel.id}'),
    onTap: () => _openReel(reel),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: SizedBox(
            width: 64,
            height: 64,
            child: reel.posterUrl == null || reel.posterUrl!.isEmpty
                ? const ColoredBox(color: AppColors.surfaceHigh)
                : CachedNetworkImage(
                    imageUrl: reel.posterUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        const ColoredBox(color: AppColors.surfaceHigh),
                  ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reel.caption.isEmpty ? 'Reel' : reel.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(fontSize: 13),
              ),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Icon(
                    Icons.favorite_border,
                    size: 14,
                    color: AppColors.textDim,
                  ),
                  Text(' ${reel.likeCount}', style: AppText.caption),
                  const SizedBox(width: AppSpace.md),
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 14,
                    color: AppColors.textDim,
                  ),
                  Text(' ${reel.commentCount}', style: AppText.caption),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
    ),
  );
}

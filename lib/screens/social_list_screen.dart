import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

enum SocialListDirection { followers, following }

class SocialListScreen extends StatefulWidget {
  const SocialListScreen({
    super.key,
    required this.userId,
    required this.direction,
    this.load,
    this.onOpenProfile,
  });

  final String userId;
  final SocialListDirection direction;
  final Future<List<PublicUser>> Function(int offset)? load;
  final Future<void> Function(String id)? onOpenProfile;

  @override
  State<SocialListScreen> createState() => _SocialListScreenState();
}

class _SocialListScreenState extends State<SocialListScreen> {
  static const _pageSize = 20;
  final _scroll = ScrollController();
  final _ids = <String>{};
  List<PublicUser> _users = [];
  int _offset = 0;
  bool _loading = false;
  bool _failed = false;
  bool _hasMore = true;

  String get _title => widget.direction == SocialListDirection.followers
      ? 'Followers'
      : 'Following';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _loading || _failed || !_hasMore) return;
    if (_scroll.position.extentAfter < 240) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final List<PublicUser> page;
      if (widget.load != null) {
        page = await widget.load!(_offset);
      } else if (widget.direction == SocialListDirection.followers) {
        page = await Backend.followers(widget.userId, offset: _offset);
      } else {
        page = await Backend.following(widget.userId, offset: _offset);
      }
      final fresh = page.where((user) => _ids.add(user.id)).toList();
      if (!mounted) return;
      setState(() {
        _users = [..._users, ...fresh];
        _offset += page.length;
        _hasMore = page.length >= _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _ids.clear();
      _users = [];
      _offset = 0;
      _hasMore = true;
      _failed = false;
    });
    await _load();
  }

  Future<void> _openProfile(String id) async {
    await widget.onOpenProfile?.call(id);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: SocialAppBar(title: _title),
      body: _loading && _users.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _failed && _users.isEmpty
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load ${_title.toLowerCase()}',
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            )
          : _users.isEmpty
          ? EmptyState(
              icon: Icons.people_outline,
              title: widget.direction == SocialListDirection.followers
                  ? 'No followers yet'
                  : 'Not following anyone yet',
            )
          : ListView.separated(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: AppSpace.xxl),
              itemCount:
                  _users.length + (_failed || (_hasMore && _loading) ? 1 : 0),
              separatorBuilder: (_, i) => i < _users.length - 1
                  ? const Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.border,
                    )
                  : const SizedBox.shrink(),
              itemBuilder: (_, i) {
                if (i >= _users.length) {
                  if (_failed) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpace.lg),
                      child: Column(
                        children: [
                          const Text(
                            'Could not load more',
                            style: AppText.caption,
                          ),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }
                  return const Padding(
                    padding: EdgeInsets.all(AppSpace.lg),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final user = _users[i];
                return InkWell(
                  onTap: widget.onOpenProfile == null
                      ? null
                      : () => unawaited(_openProfile(user.id)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: AppSpace.md,
                    ),
                    child: Row(
                      children: [
                        _avatar(user),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.subtitle.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              if (user.username.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '@${user.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(
                                    color: AppColors.textDim,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: AppIcon.md,
                          color: AppColors.textDim,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _avatar(PublicUser user) {
    final photo = user.avatarUrl;
    return Container(
      width: 44,
      height: 44,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
      ),
      child: photo == null
          ? Center(
              child: Text(
                user.initial,
                style: AppText.subtitle.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            )
          : CachedNetworkImage(
              imageUrl: photo,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => Center(
                child: Text(
                  user.initial,
                  style: AppText.subtitle.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
    );
  }
}

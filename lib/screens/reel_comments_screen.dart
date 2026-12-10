import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

class ReelCommentsScreen extends StatefulWidget {
  const ReelCommentsScreen({
    super.key,
    required this.reelId,
    this.post,
    this.userAvatarUrl,
    this.userDisplayName = '',
    this.load,
    this.submit,
    this.submitReply,
    this.onOpenProfile,
    this.onReport,
  });

  final String reelId;
  final Reel? post;
  final String? userAvatarUrl;
  final String userDisplayName;
  final Future<List<ReelComment>> Function(int offset)? load;
  final Future<void> Function(String)? submit;
  final Future<void> Function(String parentId, String text)? submitReply;
  final ValueChanged<String>? onOpenProfile;
  final Future<void> Function({
    required String targetType,
    required String targetId,
    required String reason,
    String details,
    String? snapshot,
  })? onReport;

  @override
  State<ReelCommentsScreen> createState() => _ReelCommentsScreenState();
}

class _ReelCommentsScreenState extends State<ReelCommentsScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ReelComment> _comments = [];
  int _offset = 0;
  bool _loading = false;
  bool _failed = false;
  bool _hasMore = true;
  bool _sending = false;
  String? _error;
  String? _replyToId;
  String _replyToName = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _input.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _hasMore &&
        _scroll.position.extentAfter < 200 &&
        !_loading &&
        !_failed) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final loaded = await (widget.load != null
          ? widget.load!(_offset)
          : Backend.reelComments(widget.reelId, offset: _offset));
      if (!mounted) return;
      setState(() {
        _comments = [..._comments, ...loaded];
        _offset += loaded.length;
        _hasMore = loaded.length == 20;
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

  Future<void> _submit() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final parentId = _replyToId;
      if (parentId != null && widget.submitReply != null) {
        await widget.submitReply!(parentId, text);
      } else if (widget.submit != null) {
        await widget.submit!(text);
      } else {
        await Backend.postReelComment(
          widget.reelId,
          text,
          parentId: parentId,
        );
      }
      if (!mounted) return;
      _input.clear();
      setState(() {
        _replyToId = null;
        _replyToName = '';
        _comments = [];
        _offset = 0;
        _hasMore = true;
        _failed = false;
        _error = null;
      });
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not post comment. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    if (post != null) {
      return Scaffold(
        key: const ValueKey('reel-comments-sheet'),
        backgroundColor: AppColors.bg,
        appBar: const SocialAppBar(title: 'Post'),
        body: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(child: _expandedPost(post)),
                  if (_loading && _comments.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_failed && _comments.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load comments'),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_comments.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          'No replies yet',
                          style: AppText.caption,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.xs,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      sliver: SliverList.separated(
                        itemCount: _comments.length + (_hasMore ? 1 : 0),
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (_, i) {
                          if (i >= _comments.length) {
                            return Padding(
                              padding: const EdgeInsets.all(AppSpace.md),
                              child: Center(
                                child: TextButton(
                                  onPressed: _loading ? null : _load,
                                  child: const Text('Load more replies'),
                                ),
                              ),
                            );
                          }
                          return _commentRow(_comments[i]);
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.xs,
                  AppSpace.lg,
                  0,
                ),
                child: Text(
                  _error!,
                  style: AppText.caption.copyWith(color: AppColors.red),
                ),
              ),
            SafeArea(top: false, child: _composer()),
          ],
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Container(
          key: const ValueKey('reel-comments-sheet'),
          decoration: const BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24),
            ),
            border: Border(
              top: BorderSide(color: AppColors.border),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  key: const ValueKey('reel-comments-handle'),
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: AppSpace.sm),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Text('Comments', style: AppText.subtitle),
                ),
                const Divider(height: 1, color: AppColors.border),
                Expanded(child: _buildList()),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.xs,
                      AppSpace.lg,
                      0,
                    ),
                    child: Text(
                      _error!,
                      style: AppText.caption.copyWith(color: AppColors.red),
                    ),
                  ),
                _composer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _expandedPost(Reel post) {
    final creator = post.creator;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.surfaceHigh,
                backgroundImage:
                    creator.avatarUrl == null || creator.avatarUrl!.isEmpty
                    ? null
                    : CachedNetworkImageProvider(creator.avatarUrl!),
                child: creator.avatarUrl == null || creator.avatarUrl!.isEmpty
                    ? Text(creator.initial, style: AppText.caption)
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
                            creator.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subtitle.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (creator.isAdmin ||
                            creator.isModerator ||
                            creator.isVerified)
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
                      ],
                    ),
                    Text(
                      '@${creator.username}',
                      style: AppText.caption.copyWith(color: AppColors.textDim),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (post.caption.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Text(
              post.caption,
              style: AppText.body.copyWith(fontSize: 16, height: 1.45),
            ),
          ],
          if (post.images.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CachedNetworkImage(
                    imageUrl: post.images.first.url,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          if (post.createdAt.isNotEmpty) ...[
            Text(
              _formatFullDateTime(post.createdAt),
              style: AppText.caption.copyWith(
                color: AppColors.textDim,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Text(
                '${_comments.isNotEmpty ? _comments.length : post.commentCount}',
                style: AppText.figure.copyWith(fontSize: 13),
              ),
              const SizedBox(width: 4),
              Text('Replies', style: AppText.caption),
              const SizedBox(width: AppSpace.lg),
              Text(
                '${post.likeCount}',
                style: AppText.figure.copyWith(fontSize: 13),
              ),
              const SizedBox(width: 4),
              Text('Likes', style: AppText.caption),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading && _comments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed && _comments.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load comments'),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (_comments.isEmpty) {
      return const Center(child: Text('No comments yet'));
    }
    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.xs,
        AppSpace.lg,
        AppSpace.md,
      ),
      itemCount: _comments.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AppColors.border),
      itemBuilder: (_, i) {
        if (i >= _comments.length) {
          return Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Center(
              child: TextButton(
                onPressed: _loading ? null : _load,
                child: const Text('Load more comments'),
              ),
            ),
          );
        }
        return _commentRow(_comments[i]);
      },
    );
  }

  Widget _commentRow(ReelComment comment) {
    final isReply = comment.parentId.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isReply ? AppSpace.xl : 0,
        AppSpace.sm,
        0,
        AppSpace.sm,
      ),
      child: Row(
        key: ValueKey('comment-row-${comment.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isReply)
            Container(
              width: 2,
              height: 72,
              margin: const EdgeInsets.only(right: AppSpace.sm),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          Semantics(
            key: ValueKey('comment-profile-${comment.id}'),
            button: widget.onOpenProfile != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpenProfile == null
                  ? null
                  : () => widget.onOpenProfile!(comment.user.id),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.surfaceHigh,
                backgroundImage:
                    comment.user.avatarUrl == null ||
                        comment.user.avatarUrl!.isEmpty
                    ? null
                    : CachedNetworkImageProvider(comment.user.avatarUrl!),
                child: comment.user.avatarUrl == null ||
                        comment.user.avatarUrl!.isEmpty
                    ? Text(comment.user.initial)
                    : null,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        comment.user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          color: AppColors.textDim,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Text(
                      _relativeTime(comment.createdAt),
                      style: AppText.caption.copyWith(
                        fontSize: 11,
                        color: AppColors.textDim,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                if (comment.replyTo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: Text(
                      'Replying to @${comment.replyTo}',
                      key: ValueKey('comment-reply-label-${comment.id}'),
                      style: AppText.caption.copyWith(color: AppColors.cyan),
                    ),
                  ),
                Text(comment.text, style: AppText.body.copyWith(fontSize: 14)),
                SizedBox(
                  height: kTouchMin,
                  child: Wrap(
                    spacing: 4,
                    children: [
                      if (!isReply)
                        TextButton.icon(
                          key: ValueKey('comment-reply-${comment.id}'),
                          onPressed: () => setState(() {
                            _replyToId = comment.id;
                            _replyToName = comment.user.displayName;
                          }),
                          icon: const Icon(Icons.reply_outlined, size: 16),
                          label: const Text('Reply'),
                        ),
                      TextButton.icon(
                        key: ValueKey('comment-report-${comment.id}'),
                        onPressed: () => _reportComment(comment),
                        icon: const Icon(Icons.flag_outlined, size: 16),
                        label: const Text('Report'),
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
  }

  Future<void> _reportComment(ReelComment comment) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => _CommentReportDialog(),
    );
    if (result == null || !mounted) return;
    try {
      await (widget.onReport ?? _defaultReport)(
        targetType: 'comment',
        targetId: comment.id,
        reason: result['reason'] ?? 'spam',
        details: result['details'] ?? '',
        snapshot: comment.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not submit report. Try again.')),
        );
      }
    }
  }

  Future<void> _defaultReport({
    required String targetType,
    required String targetId,
    required String reason,
    String details = '',
    String? snapshot,
  }) =>
      Backend.reportContent(
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        details: details,
        snapshot: snapshot,
      );

  Widget _composer() {
    final emojis = ['❤️', '🔥', '👏', '😮'];
    return Container(
      key: const ValueKey('reel-comments-composer'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.sm,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.09),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyToId != null)
            Padding(
              key: const ValueKey('comment-reply-banner'),
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Replying to @$_replyToName',
                      style: AppText.caption.copyWith(color: AppColors.cyan),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('comment-reply-cancel'),
                    tooltip: 'Cancel reply',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _replyToId = null;
                      _replyToName = '';
                    }),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: kTouchMin,
            child: Row(
              children: [
                for (var i = 0; i < emojis.length; i++)
                  SizedBox(
                    width: kTouchMin,
                    height: kTouchMin,
                    child: IconButton(
                      key: ValueKey('reel-comments-emoji-$i'),
                      onPressed: () => _insertEmoji(emojis[i]),
                      icon: Text(
                        emojis[i],
                        style: const TextStyle(fontSize: 19),
                      ),
                      tooltip: 'Add ${emojis[i]}',
                    ),
                  ),
                const Spacer(),
              ],
            ),
          ),
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.surface,
                backgroundImage:
                    widget.userAvatarUrl != null &&
                        widget.userAvatarUrl!.isNotEmpty
                    ? CachedNetworkImageProvider(widget.userAvatarUrl!)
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
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: TextField(
                  controller: _input,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: _replyToId == null
                        ? 'Post your reply...'
                        : 'Reply to @$_replyToName...',
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              FilledButton(
                key: const ValueKey('reel-comments-send'),
                onPressed: _sending ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.sm,
                  ),
                  minimumSize: const Size(0, 38),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Reply',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _insertEmoji(String emoji) {
    final text = _input.text;
    _input.text = '$text$emoji';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
  }

  String _formatFullDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $ampm · ${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _relativeTime(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '';
    final days = DateTime.now().difference(parsed).inDays;
    if (days >= 7) return '${days ~/ 7}w';
    if (days > 0) return '${days}d';
    final hours = DateTime.now().difference(parsed).inHours;
    if (hours > 0) return '${hours}h';
    final minutes = DateTime.now().difference(parsed).inMinutes;
    if (minutes > 0) return '${minutes}m';
    return 'now';
  }
}

class _CommentReportDialog extends StatefulWidget {
  @override
  State<_CommentReportDialog> createState() => _CommentReportDialogState();
}

class _CommentReportDialogState extends State<_CommentReportDialog> {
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
      title: const Text('Report comment'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _reason,
            items: const [
              DropdownMenuItem(value: 'spam', child: Text('Spam')),
              DropdownMenuItem(value: 'abuse', child: Text('Abuse')),
              DropdownMenuItem(value: 'other', child: Text('Other')),
            ],
            onChanged: (v) => setState(() => _reason = v ?? 'spam'),
            decoration: const InputDecoration(labelText: 'Reason'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
            decoration: const InputDecoration(labelText: 'Details (optional)'),
            maxLines: 3,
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
            'details': _details.text,
          }),
          child: const Text('Report'),
        ),
      ],
    );
  }
}

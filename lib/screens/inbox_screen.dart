import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../announcement_banner.dart';
import '../app_dialogs.dart';
import '../services/direct_chat_service.dart';
import '../services/worker_backend.dart';
import '../theme.dart';
import '../x_icons.dart';
import 'chat_screen.dart';
import 'direct_chat_screen.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({
    super.key,
    this.client,
    this.loadUsers,
    this.searchUsers,
    this.onOpenThread,
    this.embedded = false,
    this.onOpenWorldChat,
    this.onUnreadChanged,
    this.loadAnnouncements,
    this.loadReelNotifications,
    this.markReelNotificationsRead,
    this.onOpenReelNotification,
    this.onOpenProfile,
  });

  /// Latest app announcements, shown as the Inbox notification card.
  final Future<List<Announcement>> Function()? loadAnnouncements;

  /// Reel activity on the separate Activity page of this inbox.
  final Future<
    ({List<ReelNotification> notifications, int unreadCount, int nextOffset})
  >
  Function()?
  loadReelNotifications;
  final Future<int> Function({String? id})? markReelNotificationsRead;
  final void Function(String reelId, {required bool openComments})?
  onOpenReelNotification;
  final ValueChanged<String>? onOpenProfile;

  final DirectChatClient? client;
  final Future<List<ChatUserSummary>> Function(List<String> ids)? loadUsers;
  final Future<List<ChatUserSummary>> Function(String query)? searchUsers;
  final void Function(DirectThread thread, ChatUserSummary peer)? onOpenThread;
  final bool embedded;
  final VoidCallback? onOpenWorldChat;
  final ValueChanged<int>? onUnreadChanged;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late final DirectChatClient _client = widget.client ?? DirectChatService();
  StreamSubscription<List<DirectThread>>? _sub;
  List<DirectThread> _threads = const [];
  final Map<String, ChatUserSummary> _users = {};
  String? _myId;
  bool _loading = true;
  bool _failed = false;
  List<Announcement> _notifications = const [];
  List<WebAlert> _webAlerts = const [];
  String _notificationsSeenAt = '';
  String _page = 'messages';
  List<ReelNotification> _activity = const [];
  int _activityUnread = 0;
  bool _activityLoading = true;
  bool _activityFailed = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
    unawaited(_loadNotifications());
    unawaited(_loadWebAlerts());
    unawaited(_loadActivity());
  }

  Future<void> _loadWebAlerts() async {
    try {
      final list = await Backend.webAlerts();
      if (mounted) setState(() => _webAlerts = list);
    } catch (_) {
      // Optional: never block the inbox.
    }
  }

  Future<void> _loadActivity() async {
    setState(() {
      _activityLoading = true;
      _activityFailed = false;
    });
    try {
      final page =
          await (widget.loadReelNotifications ?? Backend.reelNotifications)();
      if (!mounted) return;
      setState(() {
        _activity = page.notifications;
        _activityUnread = page.unreadCount;
        _activityLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _activityLoading = false;
          _activityFailed = true;
        });
      }
    }
  }

  void _openActivityNotification(ReelNotification item) {
    widget.onOpenReelNotification?.call(
      item.reelId,
      openComments: item.type != 'like',
    );
    unawaited(_markActivityNotificationRead(item));
  }

  Future<void> _markActivityNotificationRead(ReelNotification item) async {
    try {
      final unread =
          await (widget.markReelNotificationsRead ??
              Backend.markReelNotificationsRead)(id: item.id);
      if (!mounted) return;
      setState(() {
        _activityUnread = unread;
        _activity = [
          for (final row in _activity)
            row.id == item.id
                ? ReelNotification(
                    id: row.id,
                    type: row.type,
                    actor: row.actor,
                    reelId: row.reelId,
                    commentId: row.commentId,
                    text: row.text,
                    createdAt: row.createdAt,
                    isRead: true,
                  )
                : row,
        ];
      });
    } catch (_) {
      // Best effort: the row stays unread until the next reload.
    }
  }

  Future<void> _markActivityRead() async {
    try {
      final unread =
          await (widget.markReelNotificationsRead ??
              Backend.markReelNotificationsRead)();
      if (mounted) {
        setState(() {
          _activityUnread = unread;
          _activity = [
            for (final row in _activity)
              ReelNotification(
                id: row.id,
                type: row.type,
                actor: row.actor,
                reelId: row.reelId,
                commentId: row.commentId,
                text: row.text,
                createdAt: row.createdAt,
                isRead: true,
              ),
          ];
        });
      }
      final now = DateTime.now().toUtc().toIso8601String();
      await Backend.markReads(
        announcementsSeenAt: now,
      ).catchError((Object _) {});
      if (mounted) setState(() => _notificationsSeenAt = now);
    } catch (_) {
      // Best effort: the page keeps its unread state for the next retry.
    }
  }

  bool _announcementUnread(Announcement item, String seen) {
    final created = Backend.readTimestamp(item.createdAt);
    if (created.isEmpty || seen.isEmpty) return true;
    return created.compareTo(seen) > 0;
  }

  Future<void> _loadNotifications() async {
    try {
      final items = await (widget.loadAnnouncements ?? Backend.announcements)();
      if (!mounted) return;
      setState(() => _notifications = items);
      if (items.isEmpty) return;
      try {
        final seen = (await Backend.reads())?.announcementsSeenAt ?? '';
        if (mounted) {
          setState(() => _notificationsSeenAt = seen);
        }
      } catch (_) {
        // Reads are optional — never block the inbox.
      }
    } catch (_) {
      // Notifications are optional — never block the inbox.
    }
  }

  Future<void> _openNotification(Announcement item) async {
    await showAnnouncementSheet(context, item);
    await Backend.markReads(
      announcementsSeenAt: DateTime.now().toUtc().toIso8601String(),
    ).catchError((Object _) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _sub?.cancel();
    setState(() {
      _loading = true;
      _failed = false;
    });
    _client
        .currentUid()
        .then((id) {
          if (!mounted) return;
          if (id == null || id.isEmpty) {
            setState(() {
              _loading = false;
              _failed = true;
            });
            widget.onUnreadChanged?.call(0);
            return;
          }
          setState(() => _myId = id);
          _sub = _client.threads().listen(
            (threads) {
              if (!mounted) return;
              final sorted = [...threads]
                ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
              setState(() {
                _threads = sorted;
                _loading = false;
                _failed = false;
              });
              widget.onUnreadChanged?.call(
                sorted.where((thread) => thread.isUnread(id)).length,
              );
              _loadPeers(sorted);
            },
            onError: (Object _) {
              if (!mounted) return;
              setState(() {
                _loading = false;
                _failed = true;
              });
              widget.onUnreadChanged?.call(0);
            },
          );
        })
        .catchError((Object _) {
          if (mounted) {
            setState(() {
              _loading = false;
              _failed = true;
            });
            widget.onUnreadChanged?.call(0);
          }
        });
  }

  Future<void> _loadPeers(List<DirectThread> threads) async {
    final myId = _myId;
    if (myId == null) return;
    final missing = <String>{
      for (final thread in threads)
        if (thread.peerId(myId).isNotEmpty &&
            !_users.containsKey(thread.peerId(myId)))
          thread.peerId(myId),
    }.toList();
    if (missing.isEmpty) return;
    try {
      final users = await (widget.loadUsers ?? Backend.chatUsers)(missing);
      if (mounted) {
        setState(() {
          for (final user in users) {
            _users[user.id] = user;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          for (final id in missing) {
            _users[id] = ChatUserSummary(id: id, name: 'Member #$id');
          }
        });
      }
    }
  }

  Future<void> _newMessage() async {
    final peer = await showModalBottomSheet<ChatUserSummary>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg,
      builder: (_) =>
          _NewMessageSheet(search: widget.searchUsers ?? Backend.searchUsers),
    );
    if (peer == null || !mounted) return;
    _openPeer(peer);
  }

  void _openPeer(ChatUserSummary peer) {
    final myId = _myId;
    if (myId == null || peer.id == myId) return;
    final id = directThreadId(myId, peer.id);
    final thread = DirectThread(
      id: id,
      participants: id.split('__'),
      lastMessage: '',
      lastMessageAt: 0,
      lastSenderId: '',
      lastReadAt: const {},
      createdAt: 0,
      updatedAt: 0,
    );
    _openThread(thread, peer);
  }

  Future<void> _openThread(DirectThread thread, ChatUserSummary peer) async {
    unawaited(_client.markRead(thread.id).catchError((_) {}));
    if (!mounted) return;
    final callback = widget.onOpenThread;
    if (callback != null) {
      callback(thread, peer);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DirectChatScreen(
          peerId: peer.id,
          peerName: peer.name,
          peerAvatarUrl: peer.avatarUrl,
          client: _client,
        ),
      ),
    );
  }

  Widget _circle({
    required String label,
    required VoidCallback onTap,
    Key? key,
    String? avatarUrl,
    String? initial,
    IconData? icon,
    Color ring = AppColors.primary,
    double itemWidth = 68,
  }) => GestureDetector(
    key: key,
    onTap: onTap,
    child: SizedBox(
      width: itemWidth,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: icon != null ? 0.24 : 0.16),
                    Colors.white.withValues(alpha: 0.04),
                  ],
                ),
                border: Border.all(
                  color: icon != null
                      ? Colors.white.withValues(alpha: 0.34)
                      : Colors.white.withValues(alpha: 0.20),
                  width: 1.5,
                ),
              ),
              child: CircleAvatar(
                backgroundColor: icon != null
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppColors.surfaceHigh,
                backgroundImage: avatarUrl == null || avatarUrl.isEmpty
                    ? null
                    : CachedNetworkImageProvider(avatarUrl),
                child: icon != null
                    ? Icon(icon, color: Colors.white, size: 22)
                    : Text(initial ?? '?', style: AppText.subtitle),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _circleShelf() => LayoutBuilder(
    key: const ValueKey('inbox-circles'),
    builder: (context, constraints) {
      final raw = (constraints.maxWidth - AppSpace.lg * 2) / 4;
      final itemWidth = raw < 72 ? 72.0 : raw;
      return SizedBox(
        height: 104,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: AppSpace.sm,
          ),
          children: [
            _circle(
              label: 'New',
              icon: Icons.add,
              onTap: _newMessage,
              itemWidth: itemWidth,
            ),
            for (final thread in _threads.take(12)) ...[
              _circle(
                label: _users[thread.peerId(_myId ?? '')]?.name ?? 'Member',
                avatarUrl: _users[thread.peerId(_myId ?? '')]?.avatarUrl,
                initial: () {
                  final name = _users[thread.peerId(_myId ?? '')]?.name ?? 'M';
                  return name.isEmpty
                      ? 'M'
                      : name.substring(0, 1).toUpperCase();
                }(),
                ring: AppColors.border,
                itemWidth: itemWidth,
                onTap: () => _openThread(
                  thread,
                  _users[thread.peerId(_myId ?? '')] ??
                      ChatUserSummary(
                        id: thread.peerId(_myId ?? ''),
                        name: 'Member',
                      ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  int _worldOnlineCount = 0;

  Widget _onlinePill() {
    if (_page == 'activity') return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: Backend.onlineCount,
      builder: (_, apiOnline, _) {
        final count = apiOnline > _worldOnlineCount
            ? apiOnline
            : _worldOnlineCount;
        if (count <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(right: AppSpace.lg),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.green.withValues(alpha: 0.18),
                  AppColors.green.withValues(alpha: 0.06),
                ],
              ),
              border: Border.all(
                color: AppColors.green.withValues(alpha: 0.36),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count online',
                  style: const TextStyle(
                    color: AppColors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _embeddedHeader() {
    return Container(
      color: Colors.black,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              const SizedBox(width: AppSpace.lg),
              const Text(
                'Messages',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              _onlinePill(),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        if (widget.embedded) _embeddedHeader(),
        _pageTabs(),
        Expanded(
          child: _page == 'world'
              ? ChatScreen(
                  embedded: true,
                  active: true,
                  onOpenProfile: widget.onOpenProfile,
                  onOnlineCountChanged: (count) {
                    if (mounted && count != _worldOnlineCount) {
                      setState(() => _worldOnlineCount = count);
                    }
                  },
                )
              : _page == 'activity'
              ? _activityContent()
              : _messagesContent(),
        ),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('inbox-add'),
          tooltip: 'New message',
          onPressed: _newMessage,
          icon: const Icon(Icons.edit_square, size: 20, color: AppColors.text),
        ),
        title: const Text(
          'Messages',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          Center(child: _onlinePill()),
          IconButton(
            key: const ValueKey('inbox-search'),
            tooltip: 'Search people',
            onPressed: _newMessage,
            icon: const XIcon(XIconKind.search, size: 20, color: AppColors.text),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: body,
    );
  }

  Widget _messagesContent() {
    return Column(
      children: [
        _messagesSearchBar(),
        _circleShelf(),
        const SizedBox(height: 4),
        Expanded(child: _threadContent()),
      ],
    );
  }

  Widget _messagesSearchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.lg,
      AppSpace.sm,
      AppSpace.lg,
      AppSpace.xs,
    ),
    child: GestureDetector(
      onTap: _newMessage,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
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
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            child: const Row(
              children: [
                XIcon(XIconKind.search, size: 15, color: Colors.white60),
                SizedBox(width: 8),
                Text(
                  'Search Direct Messages',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _webAlertsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, 14, AppSpace.lg, 8),
        child: Text(
          'Top-Ups & Promos',
          style: TextStyle(
            color: AppColors.textDim,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ),
      for (final a in _webAlerts) _webAlertCard(a),
    ],
  );

  Widget _webAlertCard(WebAlert a) {
    final isPromo = a.kind == 'promo_code';
    final isApproved = a.kind == 'topup_approved';
    final accent = isPromo
        ? AppColors.gold
        : isApproved
        ? AppColors.green
        : AppColors.red;
    final icon = isPromo
        ? Icons.confirmation_number_rounded
        : isApproved
        ? Icons.check_circle_rounded
        : Icons.cancel_rounded;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isPromo && a.code.isNotEmpty
                ? () {
                    HapticFeedback.lightImpact().ignore();
                    Clipboard.setData(ClipboardData(text: a.code));
                    showAppToast(context, 'Promo code ${a.code} copied!');
                  }
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.16),
                    accent.withValues(alpha: 0.04),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: 0.32)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: accent.withValues(alpha: 0.34)),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.title,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.body,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isPromo && a.code.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        color: AppColors.gold.withValues(alpha: 0.18),
                        border: Border.all(
                          color: AppColors.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Text(
                        'Copy',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _announcementSection() => Column(
    key: const ValueKey('inbox-notifications'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, 14, AppSpace.lg, 8),
        child: Text(
          'Announcements',
          style: TextStyle(
            color: AppColors.textDim,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ),
      for (final item in _notifications) _announcementCard(item),
    ],
  );

  Widget _announcementCard(Announcement item) {
    final unread = _announcementUnread(item, _notificationsSeenAt);
    return Padding(
      key: ValueKey('inbox-notification-${item.id}'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => unawaited(_openNotification(item)),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: unread
                      ? [
                          AppColors.primary.withValues(alpha: 0.16),
                          AppColors.primary.withValues(alpha: 0.05),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.09),
                          Colors.white.withValues(alpha: 0.03),
                        ],
                ),
                border: Border.all(
                  color: unread
                      ? AppColors.primary.withValues(alpha: 0.32)
                      : Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.30),
                      ),
                    ),
                    child: const Icon(
                      Icons.campaign_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.body,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 13,
                            height: 1.35,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (unread)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(left: 8, top: 6),
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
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

  Widget _pageTabs() {
    final pages = [
      if (widget.onOpenWorldChat != null) 'world',
      'messages',
      'activity',
    ];
    final activeIndex = pages.indexOf(_page).clamp(0, pages.length - 1);
    final alignX = pages.length <= 1
        ? 0.0
        : -1.0 + (2.0 * activeIndex / (pages.length - 1));
    return Padding(
      key: const ValueKey('inbox-page-tabs'),
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 4, AppSpace.lg, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            height: 42,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.14),
                  Colors.white.withValues(alpha: 0.05),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  alignment: Alignment(alignX, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / pages.length,
                    heightFactor: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.28),
                            Colors.white.withValues(alpha: 0.10),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.36),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final page in pages)
                      Expanded(
                        child: Semantics(
                          key: ValueKey('inbox-tab-$page'),
                          button: true,
                          selected: _page == page,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setState(() => _page = page);
                              if (page == 'activity') unawaited(_loadActivity());
                            },
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    page == 'world'
                                        ? 'World Chat'
                                        : page == 'messages'
                                        ? 'Messages'
                                        : 'Alerts',
                                    style: AppText.subtitle.copyWith(
                                      fontSize: 13,
                                      fontWeight: _page == page
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: _page == page
                                          ? Colors.white
                                          : Colors.white60,
                                    ),
                                  ),
                                  if (page == 'activity' &&
                                      _activityUnread > 0) ...[
                                    const SizedBox(width: AppSpace.xs),
                                    Container(
                                      key: const ValueKey(
                                        'inbox-activity-badge',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '$_activityUnread',
                                        style: AppText.caption.copyWith(
                                          color: Colors.white,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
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
      ),
    );
  }

  Widget _activityContent() {
    if (_activity.isEmpty &&
        _notifications.isEmpty &&
        _webAlerts.isEmpty &&
        !_activityLoading &&
        !_activityFailed) {
      return EmptyState(
        key: const ValueKey('inbox-notifications-empty'),
        icon: Icons.favorite_border,
        title: 'No activity yet',
        message: 'Announcements and likes on your reels show up here.',
      );
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 6,
          ),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              const Text(
                'All Notifications',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton(
                key: const ValueKey('inbox-notifications-read-all'),
                onPressed: () => unawaited(_markActivityRead()),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Mark all read',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              if (_webAlerts.isNotEmpty) _webAlertsSection(),
              if (_notifications.isNotEmpty) _announcementSection(),
              if (_activityLoading && _activity.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_activityFailed)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.xl),
                  child: Column(
                    children: [
                      const Text(
                        'Could not load activity',
                        style: TextStyle(color: AppColors.textDim),
                      ),
                      TextButton(
                        key: const ValueKey('inbox-notifications-retry'),
                        onPressed: () => unawaited(_loadActivity()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_activity.isEmpty && _notifications.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.xl),
                  child: Text(
                    'No activity yet.',
                    style: TextStyle(color: AppColors.textDim),
                  ),
                )
              else
                for (final item in _activity) _activityRow(item),
            ],
          ),
        ),
      ],
    );
  }

  String _activityTime(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '';
    final age = DateTime.now().difference(parsed.toLocal());
    if (age.inDays >= 7) return '${age.inDays ~/ 7}w';
    if (age.inDays > 0) return '${age.inDays}d';
    if (age.inHours > 0) return '${age.inHours}h';
    if (age.inMinutes > 0) return '${age.inMinutes}m';
    return 'now';
  }

  Widget _activityRow(ReelNotification item) {
    final name = item.actor.displayName.isEmpty
        ? 'Member'
        : item.actor.displayName;
    final action = switch (item.type) {
      'like' => 'liked your post',
      'comment' => 'commented on your post',
      'reply' => 'replied to your comment',
      _ => 'interacted with your post',
    };
    final isLike = item.type == 'like';
    return Padding(
      key: ValueKey('inbox-notification-${item.id}'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openActivityNotification(item),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: item.isRead
                      ? [
                          Colors.white.withValues(alpha: 0.08),
                          Colors.white.withValues(alpha: 0.025),
                        ]
                      : [
                          AppColors.primary.withValues(alpha: 0.16),
                          AppColors.primary.withValues(alpha: 0.05),
                        ],
                ),
                border: Border.all(
                  color: item.isRead
                      ? Colors.white.withValues(alpha: 0.13)
                      : AppColors.primary.withValues(alpha: 0.30),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: XIcon(
                        isLike ? XIconKind.heart : XIconKind.reply,
                        size: 18,
                        filled: isLike,
                        color: isLike
                            ? const Color(0xFFF91880)
                            : AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.surfaceHigh,
                    backgroundImage:
                        item.actor.avatarUrl == null ||
                            item.actor.avatarUrl!.isEmpty
                        ? null
                        : CachedNetworkImageProvider(item.actor.avatarUrl!),
                    child:
                        item.actor.avatarUrl == null ||
                            item.actor.avatarUrl!.isEmpty
                        ? Text(
                            name.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 13,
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
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                            children: [
                              TextSpan(
                                text: name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: ' $action',
                                style: const TextStyle(
                                  color: AppColors.textDim,
                                ),
                              ),
                              TextSpan(
                                text: ' · ${_activityTime(item.createdAt)}',
                                style: const TextStyle(
                                  color: AppColors.textDim,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (item.text.isNotEmpty && !isLike) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.text,
                            style: const TextStyle(
                              color: AppColors.textDim,
                              fontSize: 13,
                              height: 1.35,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!item.isRead)
                    Semantics(
                      label: 'Unread activity',
                      child: Container(
                        key: ValueKey('inbox-notification-unread-${item.id}'),
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 8, top: 6),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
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

  Widget _threadContent() {
    return _loading
        ? const Center(child: CircularProgressIndicator())
        : _failed
        ? SingleChildScrollView(
            child: EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load messages',
              message: 'Check your connection and try again.',
              action: TextButton(
                onPressed: _subscribe,
                child: const Text('Retry'),
              ),
            ),
          )
        : _threads.isEmpty
        ? SingleChildScrollView(
            child: EmptyState(
              icon: Icons.forum_outlined,
              title: 'No private messages yet',
              message: 'Start a conversation with another Ghosst member.',
              action: TextButton(
                onPressed: _newMessage,
                child: const Text('New message'),
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 104),
            itemCount: _threads.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _row(_threads[i]),
          );
  }

  Widget _row(DirectThread thread) {
    final myId = _myId ?? '';
    final peerId = thread.peerId(myId);
    final peer =
        _users[peerId] ?? ChatUserSummary(id: peerId, name: 'Member #$peerId');
    final unread = thread.isUnread(myId);
    return ClipRRect(
      key: ValueKey('thread-${thread.id}'),
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openThread(thread, peer),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: unread
                    ? [
                        AppColors.primary.withValues(alpha: 0.15),
                        AppColors.primary.withValues(alpha: 0.04),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.09),
                        Colors.white.withValues(alpha: 0.03),
                      ],
              ),
              border: Border.all(
                color: unread
                    ? AppColors.primary.withValues(alpha: 0.30)
                    : Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              children: [
                _avatar(peer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              peer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.text,
                                fontSize: 14.5,
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (peer.isAdmin ||
                              peer.isModerator ||
                              peer.isVerified) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: peer.isAdmin
                                  ? AppColors.gold
                                  : peer.isModerator
                                  ? AppColors.green
                                  : AppColors.primary,
                            ),
                          ],
                          const SizedBox(width: 6),
                          Text(
                            '· ${_timeLabel(thread.updatedAt)}',
                            style: const TextStyle(
                              color: AppColors.textDim,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        thread.lastMessage.isEmpty
                            ? 'Start a conversation'
                            : thread.lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: unread ? AppColors.text : AppColors.textDim,
                          fontSize: 13.5,
                          fontWeight: unread
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                if (unread) ...[
                  const SizedBox(width: AppSpace.sm),
                  Semantics(
                    label: 'Unread messages',
                    child: Container(
                      key: ValueKey('unread-${thread.id}'),
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(ChatUserSummary user) {
    final photo = user.avatarUrl;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 48,
          height: 48,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: photo == null
              ? Center(child: Text(user.initial, style: AppText.subtitle))
              : CachedNetworkImage(
                  imageUrl: photo,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Center(child: Text(user.initial)),
                ),
        ),
        if (user.isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: AppColors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  static String _timeLabel(int millis) {
    if (millis <= 0) return '';
    final time = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    if (time.year == now.year &&
        time.month == now.month &&
        time.day == now.day) {
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
    return '${time.month}/${time.day}';
  }
}

class _NewMessageSheet extends StatefulWidget {
  const _NewMessageSheet({required this.search});

  final Future<List<ChatUserSummary>> Function(String query) search;

  @override
  State<_NewMessageSheet> createState() => _NewMessageSheetState();
}

class _NewMessageSheetState extends State<_NewMessageSheet> {
  final _query = TextEditingController();
  List<ChatUserSummary> _results = const [];
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.length < 2) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await widget.search(query);
      if (mounted) setState(() => _results = results);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpace.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('New message', style: AppText.title),
              const SizedBox(height: AppSpace.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        hintText: 'Name or username',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  FilledButton(
                    onPressed: _loading ? null : _search,
                    child: const Text('Search'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_failed)
                const Text(
                  'Search failed. Try again.',
                  style: TextStyle(color: AppColors.red),
                )
              else if (_results.isEmpty)
                const Text(
                  'Search for at least 2 characters.',
                  style: TextStyle(color: AppColors.textDim),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _results.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(_results[i].name),
                    subtitle: Text('@${_results[i].name}'),
                    onTap: () => Navigator.pop(context, _results[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

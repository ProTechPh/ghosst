import 'dart:async';

import 'package:flutter/material.dart';

import '../services/chat_service.dart';
import '../services/read_store.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';


/// World chat room. Identity is the backend UUID (see [ChatService]); there
/// is no Firebase login UI. Fail-open: when Firebase is not configured or
/// offline, the tab says "Chat unavailable" instead of breaking the shell.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.embedded = true,
    this.client,
    this.active = true,
    this.isAdmin = false,
    this.isModerator = false,
    this.onUnreadChanged,
    this.onOpenProfile,
    this.onOnlineCountChanged,
  });

  /// True when shown as a shell tab (the shell supplies the bar).
  final bool embedded;

  /// Injectable for tests; defaults to [ChatService].
  final ChatClient? client;

  /// True when this tab is the selected one. IndexedStack builds every tab,
  /// so the listener waits for the first visit instead of billing a read on
  /// every app open (Spark daily cap).
  final bool active;

  /// True kapag admin ang naka-sign-in — lumalabas ang long-press mute menu.
  final bool isAdmin;
  final bool isModerator;

  /// Tab badge: messages from other users newer than the last seen marker.
  final ValueChanged<int>? onUnreadChanged;

  final ValueChanged<String>? onOpenProfile;

  /// Reports the active online count so parent headers can display it.
  final ValueChanged<int>? onOnlineCountChanged;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatClient _client = widget.client ?? ChatService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<ChatFeed>? _sub;
  Timer? _retryTimer;
  Timer? _cacheTimer;
  List<ChatMessage> _messages = const [];
  bool _sending = false;
  bool _booting = false;
  bool _unavailable = false;
  bool _booted = false; // true pagkatapos ng unang snapshot (hindi empty state)
  bool _muted = false;
  String? _myUid;
  String? _myPhotoUrl;
  ChatMessage? _replyTo;
  bool _loadingMore = false;
  bool _hasMore = true;

  /// Newest message ts the user has seen; drives the unread badge.
  int _lastSeenMs = 0;

  /// Chat link state: CONNECTING hanggang may server snapshot, tapos LIVE.
  /// Cache-only snapshots ay CONNECTING pa rin — hindi natin ipinapakita ang
  /// "cached". SENDING kapag may pending write.
  // ignore: unused_field
  bool _connecting = true;
  bool _fromCache = false;
  // ignore: unused_field
  bool _pendingWrites = false;

  /// Ang ids ng mga naka-mute user (admin lang) — pangtanggal ng hula sa
  /// long-press dialog. Ni-refresh pagbalik sa tab at pagkatapos ng action.
  Set<String> _mutedIds = {};

  @override
  void initState() {
    super.initState();
    if (widget.active) _boot();
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _boot();
      if (widget.isAdmin && _sub != null) _refreshMuted();
      // Ang mute status ay pwedeng nagbago habang wala sa tab (admin
      // nag-unmute/mute) — i-recheck sa bawat pagbalik, hindi sa restart.
      if (_sub != null) _recheckMuted();
      // Nalimutan na ang unread reply kapag binuksan ang tab.
      _markChatSeen(_messages);
    }
  }

  /// Best-effort muted list refresh (admin lang); silent failure.
  Future<void> _refreshMuted() async {
    final users = await _client.mutedUsers();
    if (!mounted) return;
    setState(() => _mutedIds = {for (final u in users) u.id});
  }

  /// I-recheck ang sariling mute status mula sa backend (fresh /me + re-mint
  /// kung nagbago) — para makita agad ang unmute/mute nang hindi nagre-restart.
  Future<void> _recheckMuted() async {
    final muted = await _client.refreshMuted();
    if (!mounted) return;
    if (muted != _muted) setState(() => _muted = muted);
  }

  /// Sign in before listening: the rules deny reads to an anonymous client,
  /// and a denied snapshot listener never recovers. Failures show the same
  /// fallback as a dead Firebase init.
  ///
  /// Optimized: sa fast path (may session), subscribe agad at resolve ang
  /// muted state sa background — hindi na hinihintay ang getIdTokenResult
  /// bago mag-paint ng messages.
  Future<void> _boot() async {
    if (_sub != null || _booting) return;
    _booting = true;
    _connecting = true;
    final sw = Stopwatch()..start();
    if (widget.client == null) {
      // `main()` starts the init; the tab may mount before it settles. The
      // future never completes in widget tests, so the fallback stays up.
      await ChatService.started;
    }
    if (!mounted) return;
    _booting = false;
    if (!_client.ready) {
      if (mounted) {
        setState(() {
          _unavailable = true;
          _connecting = false;
        });
      }
      return;
    }

    // Load the seen marker without blocking the first paint/subscribe — a
    // slow or absent keychain must never leave the chat on "Loading".
    unawaited(
      ReadStore.chatSeenAtMs()
          .then((v) {
            if (v > _lastSeenMs) _lastSeenMs = v;
          })
          .catchError((_) {}),
    );
    unawaited(
      Backend.photoUrl()
          .then((p) {
            if (mounted && p != null && p.isNotEmpty) {
              setState(() => _myPhotoUrl = p);
            }
          })
          .catchError((_) {}),
    );

    if (_client.hasSession) {
      // Fast path: may persisted session na. Subscribe AGAD — ang uid ay
      // sync (Firebase uid == backend UUID), at ang muted state ay i-resolve
      // sa background para hindi mag-block ng first paint.
      final uid = await _client.currentUid();
      debugPrint(
        '[ChatScreen] subscribing (session) in ${sw.elapsedMilliseconds}ms',
      );
      if (mounted) {
        setState(() {
          _myUid = uid;
          // Default to not muted — enforcement is server-side anyway.
          // The real state will arrive in a few hundred ms.
          _subscribe();
        });
        // Resolve muted state in background — updates the composer bar
        // without blocking the message list.
        _client.isMuted().then((muted) {
          if (mounted && muted != _muted) setState(() => _muted = muted);
        });
        // Ang muted list ay dialog state lang — pagkatapos ng subscribe para
        // hindi nito i-delay ang unang paint.
        if (widget.isAdmin) _refreshMuted();
      }
      // Background validation: nire-mint kung stale ang claims (walang signOut
      // kaya nabubuhay ang stream). Kung pumalya ito, ang send path ang
      // magre-validate ulit — hindi ito critical para sa pagbasa.
      unawaited(_client.ensureSignedIn());
      return;
    }

    // Slow path (bagong device): buong sign-in muna bago mag-subscribe, at
    // 25s timeout para hindi maging infinite loading ang mabagal na network.
    final ok = await _client.ensureSignedIn().timeout(
      const Duration(seconds: 25),
      onTimeout: () {
        debugPrint(
          '[ChatScreen] boot timed out after ${sw.elapsedMilliseconds}ms',
        );
        return false;
      },
    );
    if (!ok) {
      if (mounted) {
        setState(() {
          _unavailable = true;
          _connecting = false;
        });
      }
      return;
    }
    // On slow path, parallelize uid + muted since we already waited for sign-in.
    final results = await Future.wait([
      _client.currentUid(),
      _client.isMuted(),
    ]);
    debugPrint(
      '[ChatScreen] signed in + subscribing in ${sw.elapsedMilliseconds}ms',
    );
    if (mounted) {
      setState(() {
        _myUid = results[0] as String?;
        _muted = results[1] as bool;
        _subscribe();
      });
      // Ang muted list ay dialog state lang — pagkatapos ng subscribe para
      // hindi nito i-delay ang unang paint.
      if (widget.isAdmin) _refreshMuted();
    }
  }

  void _subscribe() {
    final sw = Stopwatch()..start();
    _connecting = true;
    _sub?.cancel();
    _sub = _client.messages().listen(
      (feed) {
        final list = feed.messages;
        if (!mounted) return;
        if (!_booted) {
          debugPrint(
            '[ChatScreen] first snapshot (${list.length} msgs) in ${sw.elapsedMilliseconds}ms',
          );
        }
        // Badge = messages from other people newer than the last seen marker.
        // While this tab is open everything counts as seen.
        if (widget.active) {
          _markChatSeen(list);
        } else {
          final unread = list
              .where((m) => m.uid != _myUid && m.tsMillis > _lastSeenMs)
              .length;
          widget.onUnreadChanged?.call(unread);
        }
        setState(() {
          _messages = list;
          _booted = true;
          _unavailable = false;
          _applyFeedMeta(feed);
        });
        widget.onOnlineCountChanged?.call(_onlineCount);
      },
      onError: (Object e) {
        debugPrint('[ChatScreen] stream failed: $e');
        _sub?.cancel();
        _sub = null; // payagan ang re-boot pagbalik sa tab (retry)
        if (mounted) {
          setState(() {
            _unavailable = true;
            _connecting = false;
          });
          // Auto-reconnect: subukang mag-re-auth at mag-subscribe muli
          _retryTimer?.cancel();
          _retryTimer = Timer(const Duration(seconds: 3), () {
            if (mounted && widget.active && _sub == null) {
              _client.ensureSignedIn().then((ok) {
                if (mounted && ok && _sub == null) {
                  setState(() => _unavailable = false);
                  _subscribe();
                }
              });
            }
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _cacheTimer?.cancel();
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Marks every loaded message as seen, persists the marker, clears the badge.
  void _markChatSeen(List<ChatMessage> list) {
    if (list.isNotEmpty) {
      final newest = list.first.tsMillis;
      if (newest > _lastSeenMs) {
        _lastSeenMs = newest;
        unawaited(ReadStore.markChatSeen(newest));
      }
    }
    widget.onUnreadChanged?.call(0);
  }

  /// Cache-only snapshots are normal while a local write waits for its ack
  /// (Firestore marks the optimistic snapshot as from-cache), so a 2 s grace
  /// period keeps a send from flashing CONNECTING. Only a cache state that
  /// persists means we are actually offline.
  void _applyFeedMeta(ChatFeed feed) {
    _fromCache = feed.fromCache;
    _pendingWrites = feed.hasPendingWrites;
    if (!feed.fromCache) {
      _cacheTimer?.cancel();
      _cacheTimer = null;
      _connecting = false;
      return;
    }
    _cacheTimer ??= Timer(const Duration(seconds: 2), () {
      if (!mounted || !_fromCache) return;
      setState(() => _connecting = true);
    });
  }

  /// Unique senders in the loaded window, plus you. Firestore has no presence
  /// without a rules change, so this is "active in the last 10 minutes".
  static const Duration _onlineWindow = Duration(minutes: 10);

  int get _onlineCount {
    final cutoff = DateTime.now()
        .subtract(_onlineWindow)
        .millisecondsSinceEpoch;
    final uids = <String>{
      for (final m in _messages)
        if (m.uid.isNotEmpty && m.tsMillis >= cutoff) m.uid,
    };
    if (_myUid != null) uids.add(_myUid!);
    return uids.length;
  }

  /// Long-press sa message ng ibang user (admin lang): mute/unmute dialog.
  /// Ang enforcement ay server-side (muted claim sa rules); ito ay UI lang.
  /// Isang action button lang ang pinapakita, batay sa totoong mute state.
  Future<void> _onLongPress(ChatMessage m) async {
    if (!(widget.isAdmin || widget.isModerator) ||
        m.uid == _myUid ||
        m.name.isEmpty) {
      return;
    }
    final muted = _mutedIds.contains(m.uid);
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chat moderation'),
        content: Text(
          muted ? '${m.name} is muted.' : 'Mute ${m.name} in world chat?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'cancel'),
            child: const Text('Cancel'),
          ),
          if (muted)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'unmute'),
              child: const Text('Unmute'),
            )
          else
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'mute'),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
              child: const Text('Mute'),
            ),
        ],
      ),
    );
    if (action != 'mute' && action != 'unmute') return;
    if (!mounted) return;
    final toMuted = action == 'mute';
    final problem = await _client.setUserMuted(m.uid, toMuted);
    if (!mounted) return;
    if (problem == null) {
      setState(() {
        if (toMuted) {
          _mutedIds.add(m.uid);
        } else {
          _mutedIds.remove(m.uid);
        }
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(problem ?? (toMuted ? 'User muted.' : 'User unmuted.')),
      ),
    );
  }

  Future<void> _send() async {
    if (_input.text.trim().isEmpty || _sending) return;
    final text = _input.text;
    final reply = _replyTo;

    // Optimistic: linisin agad ang input at reply preview para responsive ang UI.
    _input.clear();
    setState(() {
      _sending = true;
      _replyTo = null;
    });

    final problem = await _client.send(text, replyTo: reply);
    if (!mounted) return;
    setState(() => _sending = false);
    if (problem != null) {
      // Kung pumalya, ibalik ang tinype at ang ni-re-reply-an para makapag-retry.
      _input.text = text;
      setState(() => _replyTo = reply);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(problem)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _unavailable || !_client.ready
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Chat unavailable',
                  style: TextStyle(color: AppColors.textDim),
                ),
                if (_client.ready) ...[
                  const SizedBox(height: AppSpace.sm),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _unavailable = false;
                        _booting = false;
                        _connecting = true;
                      });
                      _boot();
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ],
            ),
          )
        : Column(
            children: [
              if (!widget.embedded) _connectionBar(),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: _messageList(),
                ),
              ),
              _composer(),
            ],
          );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const SocialAppBar(title: 'World chat'),
      body: body,
    );
  }

  /// Status bar sa taas ng standalone chat: online count lang (walang LIVE pill).
  Widget _connectionBar() {
    if (!_booted) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.xs,
        AppSpace.lg,
        0,
      ),
      child: Row(
        children: [
          Semantics(
            label: '$_onlineCount online',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: AppColors.green.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$_onlineCount online',
                    style: const TextStyle(
                      color: AppColors.green,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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

  Widget _messageList() {
    // Hanggang sa unang snapshot: loading, hindi ang empty state — kung hindi,
    // mukhang "walang history" ang tab sa bagong device habang nag-sign-in.
    if (!_booted) {
      return const Center(
        child: Text(
          'Loading chat…',
          style: TextStyle(color: AppColors.textDim),
        ),
      );
    }
    if (_messages.isEmpty) {
      return const EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No messages yet. Be the first.',
      );
    }
    // Firestore returns newest first; reversing puts the newest at the bottom.
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxBubble = constraints.maxWidth * 0.78;
        return ListView.separated(
          controller: _scroll,
          reverse: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.lg,
            AppSpace.lg,
            AppSpace.sm,
          ),
          itemCount: _messages.length + (_hasMore ? 1 : 0),
          // Stable key lookup: kapag may bagong message sa snapshot,
          // hinahanap ng framework ang lumang widget gamit ang key nito sa
          // halip na i-rebuild lahat mula sa index 0.
          findItemIndexCallback: (key) {
            if (key is ValueKey<String>) {
              final idx = _messages.indexWhere((m) => m.id == key.value);
              return idx >= 0 ? idx : null;
            }
            return null;
          },
          separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
          itemBuilder: (_, i) {
            if (i >= _messages.length) {
              return Center(
                child: TextButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  child: _loadingMore
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Load older messages'),
                ),
              );
            }
            // RepaintBoundary: isolate ang bawat bubble para hindi ma-repaint
            // ang buong list kapag isang item lang ang nagbago.
            return RepaintBoundary(child: _swipeable(_messages[i], maxBubble));
          },
        );
      },
    );
  }

  /// Swipe (kaliwa o kanan) = reply target. `confirmDismiss` ay laging false
  /// kaya nananatili ang bubble — Dismissible ang gesture, hindi ang delete.
  Widget _swipeable(ChatMessage m, double maxBubble) {
    final mine = m.uid == _myUid;
    return Dismissible(
      key: ValueKey(m.id),
      direction: DismissDirection.horizontal,
      background: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Icon(Icons.reply, color: AppColors.cyan),
        ),
      ),
      confirmDismiss: (_) async {
        setState(() => _replyTo = m);
        return false;
      },
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[
              GestureDetector(
                key: ValueKey('avatar-${m.uid}'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onOpenProfile == null
                    ? null
                    : () => widget.onOpenProfile!(m.uid),
                child: Semantics(
                  button: widget.onOpenProfile != null,
                  label: 'Open ${m.name} profile',
                  child: _avatar(m.name, mine, photoUrl: m.photoUrl),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubble - 36),
              child: Semantics(
                hint: 'Long press for message actions',
                child: GestureDetector(
                  onLongPress: () => _onLongPress(m),
                  onTap: mine || widget.onOpenProfile == null
                      ? null
                      : () => widget.onOpenProfile!(m.uid),
                  child: _bubble(m, mine),
                ),
              ),
            ),
            if (mine) ...[
              const SizedBox(width: AppSpace.sm),
              KeyedSubtree(
                key: ValueKey('avatar-${m.uid}'),
                child: _avatar(m.name, mine, photoUrl: m.photoUrl),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _jumpToReply(String? replyToId) {
    if (replyToId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Original message not available')),
      );
      return;
    }
    final idx = _messages.indexWhere((m) => m.id == replyToId);
    if (idx < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Original message not loaded')),
      );
      return;
    }
    // reversed list: index in ListView = (_messages.length - 1 - idx) + (hasMore?1:0)
    final listIndex = (_messages.length - 1 - idx);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        listIndex * 80.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _messages.isEmpty) return;
    setState(() => _loadingMore = true);
    final older = await _client.loadOlder(_messages.last.tsMillis);
    if (!mounted) return;
    setState(() {
      if (older.isEmpty) {
        _hasMore = false;
      } else {
        final ids = _messages.map((m) => m.id).toSet();
        final newOnes = older.where((m) => !ids.contains(m.id)).toList();
        _messages = [..._messages, ...newOnes];
        if (newOnes.length < 50) _hasMore = false;
      }
      _loadingMore = false;
    });
  }

  Widget _avatar(String name, bool mine, {String? photoUrl}) {
    final photo = (photoUrl != null && photoUrl.isNotEmpty)
        ? photoUrl
        : (mine ? _myPhotoUrl : null);
    final letter = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: mine ? AppColors.primary : AppColors.surfaceHigh,
        shape: BoxShape.circle,
        border: Border.all(color: mine ? Colors.transparent : AppColors.border),
      ),
      child: (photo != null && photo.isNotEmpty)
          ? Image.network(
              photo,
              fit: BoxFit.cover,
              width: 28,
              height: 28,
              errorBuilder: (_, _, _) => _avatarFallback(letter, mine),
            )
          : _avatarFallback(letter, mine),
    );
  }

  Widget _avatarFallback(String letter, bool mine) {
    return Text(
      letter,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: mine ? const Color(0xFF04212A) : AppColors.text,
      ),
    );
  }

  Widget _bubble(ChatMessage m, bool mine) {
    final at = DateTime.fromMillisecondsSinceEpoch(m.tsMillis);
    final hour12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final period = at.hour >= 12 ? 'PM' : 'AM';
    final clock = '$hour12:${at.minute.toString().padLeft(2, '0')} $period';
    final ink = Colors.white;
    final dim = mine
        ? Colors.white.withValues(alpha: 0.72)
        : AppColors.textDim;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
      decoration: BoxDecoration(
        gradient: mine
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1D9BF0), Color(0xFF147BC7)],
              )
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.035),
                ],
              ),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(mine ? 20 : 5),
          bottomRight: Radius.circular(mine ? 5 : 20),
        ),
        border: Border.all(
          color: mine
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.replyName != null || m.replyText != null)
            Semantics(
              button: true,
              label: 'Jump to replied message',
              child: GestureDetector(
                onTap: () => _jumpToReply(m.replyToId),
                child: _quote(m, mine),
              ),
            ),
          if (!mine) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    m.name.isEmpty ? 'Deleted user' : m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: m.admin ? AppColors.gold : AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (m.admin) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Text(
                      'ADMIN',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
          ],
          Text(
            m.text,
            style: AppText.body.copyWith(fontSize: 14, height: 1.38, color: ink),
          ),
          const SizedBox(height: 3),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              clock,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: dim,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Quote block sa loob ng bubble: sleek translucent glass reply strip.
  Widget _quote(ChatMessage m, bool mine) {
    final bar = mine ? Colors.white : AppColors.primary;
    final nameColor = mine ? Colors.white : AppColors.primary;
    final textColor = mine
        ? Colors.white.withValues(alpha: 0.80)
        : Colors.white70;
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: mine
            ? Colors.black.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: bar, width: 2.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (m.replyName == null || m.replyName!.isEmpty)
                ? 'Deleted user'
                : m.replyName!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: nameColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (m.replyText != null)
            Text(
              m.replyText!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: textColor, fontSize: 12),
            ),
        ],
      ),
    );
  }

  /// "You are muted" bar kapalit ng composer (enforcement ay nasa rules).
  Widget _mutedBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.sm,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.block, size: 18, color: AppColors.red),
          SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text('You are muted in this chat.', style: AppText.caption),
          ),
        ],
      ),
    );
  }

  /// "Reply to ..." preview bar sa ibabaw ng input (tulad ng screenshot).
  Widget _replyPreview() {
    final target = _replyTo!;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        0,
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.xs,
        AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply, size: 18, color: AppColors.cyan),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reply to ${target.name.isEmpty ? 'Deleted user' : target.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  target.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            color: AppColors.textDim,
            tooltip: 'Cancel reply',
            onPressed: () => setState(() => _replyTo = null),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    Widget content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyTo != null && !_muted) _replyPreview(),
          if (_muted)
            _mutedBar()
          else
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.sm,
                AppSpace.md,
                AppSpace.sm,
              ),
              decoration: const BoxDecoration(
                color: Colors.black,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: AppText.body.copyWith(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Message World Chat...',
                        hintStyle: AppText.caption.copyWith(
                          color: AppColors.textDim,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.07),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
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
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: IconButton(
                      onPressed: _sending ? null : _send,
                      padding: EdgeInsets.zero,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: AppColors.surfaceHigh,
                        foregroundColor: Colors.white,
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      tooltip: 'Send',
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    if (!widget.embedded) {
      return SafeArea(top: false, child: content);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: bottomNavVisible,
      builder: (context, navVisible, child) {
        final mq = MediaQuery.of(context);
        final bottomInset = navVisible
            ? mq.padding.bottom
            : mq.viewPadding.bottom;
        return AnimatedPadding(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: bottomInset),
          child: child,
        );
      },
      child: content,
    );
  }
}

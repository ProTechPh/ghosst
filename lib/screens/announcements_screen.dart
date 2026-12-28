import 'package:flutter/material.dart';

import '../announcement_banner.dart';
import '../services/worker_backend.dart';
import '../theme.dart';

/// Every announcement still published, so a user can re-read the ones the
/// banner already rotated out.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({
    super.key,
    this.load,
    this.embedded = false,
    this.active = true,
  });

  /// Injectable for tests; defaults to the API.
  final Future<List<Announcement>> Function()? load;

  /// True when shown as a shell tab (the shell supplies the bar).
  final bool embedded;

  /// False when hidden inside `IndexedStack` — defers the fetch until the
  /// tab is first opened (same gate as `ChatScreen`/`MyKeysScreen`).
  final bool active;

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  List<Announcement> items = const [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    // IndexedStack mounts every tab at once — skip the fetch for a hidden
    // tab so shell open does not pay for News when the user never taps it.
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant AnnouncementsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    final loaded = await (widget.load ?? Backend.announcements)();
    if (!mounted) return;
    setState(() {
      items = loaded;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = loading
        ? const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          )
        : items.isEmpty
        ? const EmptyState(
            icon: Icons.campaign_outlined,
            title: 'No announcements yet',
            message: 'Check back later for updates.',
          )
        : ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: widget.embedded ? 104 : AppSpace.xxl,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(
              height: 1,
              thickness: 0.7,
              color: Color(0xFF2F3336),
            ),
            itemBuilder: (_, i) => _AnnouncementPost(item: items[i]),
          );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Announcements')),
      body: body,
    );
  }
}

/// Feed-style announcement row — same grammar as a Reels post.
class _AnnouncementPost extends StatelessWidget {
  const _AnnouncementPost({required this.item});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Announcement: ${item.title}',
      child: GestureDetector(
        key: ValueKey('announcement-post-${item.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showAnnouncementSheet(context, item),
        child: Container(
          color: Colors.black,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LogoBadge(size: 44),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Ghosst',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subtitle.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.verified,
                            size: 15,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '@ghosst',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.textDim,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subtitle.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (item.body.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.body.trim(),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          fontSize: 14.5,
                          height: 1.38,
                        ),
                      ),
                    ],
                    if (item.createdAt.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.createdAt,
                        style: AppText.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.textDim.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.xs),
                    Row(
                      children: [
                        const Icon(
                          Icons.campaign_outlined,
                          size: 17,
                          color: AppColors.textDim,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Announcement',
                          style: AppText.caption.copyWith(
                            fontSize: 12,
                            color: AppColors.textDim,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Read',
                          style: AppText.caption.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.primary,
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
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../services/youtube.dart';
import '../social_shell.dart';
import '../theme.dart';

/// 16:9 YouTube poster (or a text-guide fallback) with a play affordance.
class TutorialThumb extends StatelessWidget {
  const TutorialThumb({super.key, required this.videoUrl, this.playSize = 46});

  final String videoUrl;
  final double playSize;

  @override
  Widget build(BuildContext context) {
    final id = youtubeId(videoUrl);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (id != null)
            CachedNetworkImage(
              imageUrl: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
              fit: BoxFit.cover,
              memCacheWidth: 480,
              memCacheHeight: 360,
              errorWidget: (context, url, error) =>
                  const ColoredBox(color: Colors.black),
            )
          else
            ColoredBox(
              color: AppColors.surfaceHigh,
              child: Center(
                child: Icon(
                  Icons.article_outlined,
                  size: 30,
                  color: AppColors.cyan.withValues(alpha: 0.7),
                ),
              ),
            ),
          if (id != null) ...[
            const ColoredBox(color: Color(0x2E000000)),
            Center(
              child: Container(
                width: playSize,
                height: playSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.62),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: playSize * 0.6,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One tutorial tile: poster + category + title + reads.
class TutorialCard extends StatelessWidget {
  const TutorialCard({super.key, required this.tutorial, this.width});

  final Tutorial tutorial;

  /// Fixed width for the horizontal shelf on the home tab.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TutorialDetailScreen(tutorial: tutorial),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TutorialThumb(videoUrl: tutorial.videoUrl),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tutorial.category.toUpperCase(),
                    style: AppText.label.copyWith(
                      fontSize: 9,
                      letterSpacing: 1.4,
                      color: AppColors.cyan,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tutorial.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subtitle.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${groupDigits(tutorial.views)} reads',
                    style: AppText.caption.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return width == null ? card : SizedBox(width: width, child: card);
  }
}

/// Tutorials ni-publish sa website CMS (`/v1/tutorials`) — isang lugar lang
/// ang ina-update ng admin, automatic na lumalabas dito at sa home shelf.
class TutorialsScreen extends StatefulWidget {
  const TutorialsScreen({
    super.key,
    this.load,
    this.embedded = false,
    this.active = true,
  });

  /// Injectable for tests; defaults to the API.
  final Future<List<Tutorial>> Function()? load;

  /// True when shown as a shell tab (the shell supplies the bar).
  final bool embedded;

  /// False while hidden inside `IndexedStack` — defers the fetch until the
  /// tab is first opened (same gate as the News/Chat tabs).
  final bool active;

  @override
  State<TutorialsScreen> createState() => _TutorialsScreenState();
}

class _TutorialsScreenState extends State<TutorialsScreen> {
  List<Tutorial> items = const [];
  bool loading = true;
  String _category = 'All';

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant TutorialsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    final loaded = await (widget.load ?? Backend.tutorials)();
    if (!mounted) return;
    setState(() {
      items = loaded;
      loading = false;
    });
  }

  void _openDetail(Tutorial t) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TutorialDetailScreen(tutorial: t)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>{
      'All',
      for (final t in items)
        if (t.category.trim().isNotEmpty) t.category.trim(),
    }.toList(growable: false);

    final filtered = _category == 'All'
        ? items
        : items.where((t) => t.category.trim() == _category).toList();
    final featured = filtered.isNotEmpty ? filtered.first : null;
    final rest = filtered.length > 1 ? filtered.sublist(1) : const <Tutorial>[];

    final body = loading
        ? const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          )
        : items.isEmpty
        ? const EmptyState(
            icon: Icons.play_circle_outline_rounded,
            title: 'No tutorials yet',
            message: 'Check back later for guides.',
          )
        : ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xxl),
            children: [
              if (categories.length > 1)
                Container(
                  height: 50,
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: 9,
                    ),
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final cat = categories[i];
                      final active = _category == cat;
                      return GestureDetector(
                        onTap: () => setState(() => _category = cat),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: active
                                  ? [
                                      Colors.white.withValues(alpha: 0.26),
                                      Colors.white.withValues(alpha: 0.10),
                                    ]
                                  : [
                                      Colors.white.withValues(alpha: 0.08),
                                      Colors.white.withValues(alpha: 0.03),
                                    ],
                            ),
                            border: Border.all(
                              color: active
                                  ? Colors.white.withValues(alpha: 0.36)
                                  : Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              color: active ? Colors.white : Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (featured != null) _featuredCard(featured),
              for (var i = 0; i < rest.length; i++)
                _compactRow(rest[i], topBorder: i > 0),
            ],
          );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: const SocialAppBar(title: 'Tutorials'),
      body: body,
    );
  }

  Widget _featuredCard(Tutorial t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openDetail(t),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.095),
                    Colors.white.withValues(alpha: 0.03),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.15),
                ),
              ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    TutorialThumb(videoUrl: t.videoUrl, playSize: 48),
                    if (t.category.trim().isNotEmpty)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            t.category.trim(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.text,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'G',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Text(
                              'Ghosst Official',
                              style: TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified_rounded,
                              size: 13,
                              color: AppColors.gold,
                            ),
                            Text(
                              ' · ${groupDigits(t.views)} views',
                              style: const TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
        ),
      ),
    );
  }

  Widget _compactRow(Tutorial t, {required bool topBorder}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openDetail(t),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.085),
                    Colors.white.withValues(alpha: 0.025),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.13),
                ),
              ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 128,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: TutorialThumb(videoUrl: t.videoUrl, playSize: 30),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${t.category.trim().isEmpty ? 'Guide' : t.category.trim()} · ${groupDigits(t.views)} views',
                      style: const TextStyle(
                        color: AppColors.textDim,
                        fontSize: 11.5,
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

/// One tutorial: poster (tap = YouTube), title, meta, and the CMS body text.
class TutorialDetailScreen extends StatelessWidget {
  const TutorialDetailScreen({super.key, required this.tutorial});

  final Tutorial tutorial;

  Future<void> _openVideo() async {
    final raw = tutorial.videoUrl.trim();
    if (raw.isEmpty) return;
    try {
      await launchUrl(Uri.parse(raw), mode: LaunchMode.externalApplication);
    } catch (_) {
      // No handler — the text guide below still works.
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasVideo = youtubeId(tutorial.videoUrl) != null;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const SocialAppBar(title: 'Tutorial'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.xxl,
        ),
        children: [
          if (hasVideo)
            Pressable(
              semanticLabel: 'Play tutorial on YouTube',
              onTap: _openVideo,
              child: GlowCard(
                padding: const EdgeInsets.all(6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.input + 2),
                  child: TutorialThumb(
                    videoUrl: tutorial.videoUrl,
                    playSize: 58,
                  ),
                ),
              ),
            ),
          if (hasVideo) const SizedBox(height: AppSpace.lg),
          Eyebrow(text: tutorial.category.toUpperCase()),
          const SizedBox(height: AppSpace.sm),
          Text(tutorial.title, style: AppText.headline),
          const SizedBox(height: AppSpace.sm),
          Text('${groupDigits(tutorial.views)} reads', style: AppText.caption),
          const SizedBox(height: AppSpace.lg),
          if (hasVideo) ...[
            NeonButton(
              expand: true,
              onPressed: _openVideo,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_circle_fill_rounded,
                    size: 19,
                    color: Color(0xFF04212A),
                  ),
                  SizedBox(width: AppSpace.sm),
                  Text('Watch tutorial'),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
          Text(
            tutorial.content.replaceAll('\r\n', '\n'),
            style: AppText.body.copyWith(height: 1.6, color: AppColors.text),
          ),
        ],
      ),
    );
  }
}

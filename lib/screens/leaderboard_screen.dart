import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, this.load});

  final Future<List<LeaderboardEntry>> Function()? load;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  List<LeaderboardEntry> _entries = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await (widget.load ?? Backend.leaderboard)();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final top3 = _entries.take(3).toList(growable: false);
    final rest = _entries.length > 3
        ? _entries.sublist(3)
        : const <LeaderboardEntry>[];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: const SocialAppBar(title: 'Leaderboard'),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _failed
          ? EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'Could not load leaderboard',
              message: 'Check your connection and try again.',
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            )
          : _entries.isEmpty
          ? const EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'No rankings yet',
              message: 'Earn coins to climb the Ghosst leaderboard.',
            )
          : RefreshIndicator(
              color: AppColors.primary,
              backgroundColor: AppColors.surface,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpace.xxl),
                children: [
                  if (top3.isNotEmpty) _podium(top3),
                  if (rest.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        16,
                        AppSpace.lg,
                        8,
                      ),
                      child: Text(
                        'TOP EARNERS',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  for (final entry in rest) _rankRow(entry),
                ],
              ),
            ),
    );
  }

  Widget _podium(List<LeaderboardEntry> top3) {
    final first = top3.isNotEmpty ? top3[0] : null;
    final second = top3.length > 1 ? top3[1] : null;
    final third = top3.length > 2 ? top3[2] : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 20, AppSpace.lg, 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (second != null)
            Expanded(
              child: _podiumCard(
                second,
                accent: const Color(0xFFC0C0C0),
                avatarSize: 48,
                elevated: false,
              ),
            ),
          if (second != null) const SizedBox(width: 8),
          if (first != null)
            Expanded(
              child: _podiumCard(
                first,
                accent: AppColors.gold,
                avatarSize: 58,
                elevated: true,
              ),
            ),
          if (third != null) const SizedBox(width: 8),
          if (third != null)
            Expanded(
              child: _podiumCard(
                third,
                accent: const Color(0xFFCD7F32),
                avatarSize: 48,
                elevated: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _podiumCard(
    LeaderboardEntry entry, {
    required Color accent,
    required double avatarSize,
    required bool elevated,
  }) {
    final initial = entry.name.trim().isEmpty
        ? 'G'
        : entry.name.trim()[0].toUpperCase();
    return Container(
      padding: EdgeInsets.fromLTRB(10, elevated ? 16 : 12, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: elevated ? accent.withValues(alpha: 0.6) : AppColors.border,
          width: elevated ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (elevated) ...[
            Icon(Icons.workspace_premium_rounded, color: accent, size: 22),
            const SizedBox(height: 4),
          ],
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 2),
                ),
                child: CircleAvatar(
                  backgroundColor: AppColors.surfaceHigh,
                  backgroundImage:
                      entry.avatarUrl == null || entry.avatarUrl!.isEmpty
                      ? null
                      : CachedNetworkImageProvider(entry.avatarUrl!),
                  child: entry.avatarUrl == null || entry.avatarUrl!.isEmpty
                      ? Text(
                          initial,
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: elevated ? 20 : 17,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : null,
                ),
              ),
              Positioned(
                bottom: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '#${entry.rank}',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${groupDigits(entry.coins)}',
            style: TextStyle(
              color: accent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankRow(LeaderboardEntry entry) {
    final initial = entry.name.trim().isEmpty
        ? 'G'
        : entry.name.trim()[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '#${entry.rank}',
              style: const TextStyle(
                color: AppColors.textDim,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.surfaceHigh,
            backgroundImage:
                entry.avatarUrl == null || entry.avatarUrl!.isEmpty
                ? null
                : CachedNetworkImageProvider(entry.avatarUrl!),
            child: entry.avatarUrl == null || entry.avatarUrl!.isEmpty
                ? Text(
                    initial,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${groupDigits(entry.coins)} coins',
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

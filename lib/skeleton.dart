import 'package:flutter/material.dart';

import 'theme.dart';

/// Smooth pulsing placeholder box for X Lights Out & TikTok Shop skeletons.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final color = Color.lerp(
          AppColors.surface,
          AppColors.surfaceHigh,
          _ctrl.value,
        );
        return Container(
          width: widget.circle ? widget.height : widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.circle
                ? null
                : BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// X-style feed skeleton matching HomeScreen (optional top/bottom chrome for boot).
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({
    super.key,
    this.topPadding = 16,
    this.includeChrome = false,
  });

  final double topPadding;
  final bool includeChrome;

  @override
  Widget build(BuildContext context) {
    final list = ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        top: includeChrome ? 0 : topPadding,
        bottom: 24,
      ),
      itemCount: 3,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, thickness: 1, color: AppColors.border),
      itemBuilder: (_, _) => const Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 40, circle: true),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SkeletonBox(width: 96, height: 12),
                      SizedBox(width: 6),
                      SkeletonBox(width: 64, height: 11),
                      SizedBox(width: 6),
                      SkeletonBox(width: 24, height: 11),
                    ],
                  ),
                  SizedBox(height: 8),
                  SkeletonBox(width: double.infinity, height: 12),
                  SizedBox(height: 6),
                  SkeletonBox(width: 200, height: 12),
                  SizedBox(height: 10),
                  SkeletonBox(width: double.infinity, height: 165, radius: 16),
                  SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 34, height: 12, radius: 6),
                      SkeletonBox(width: 34, height: 12, radius: 6),
                      SkeletonBox(width: 34, height: 12, radius: 6),
                      SkeletonBox(width: 24, height: 12, radius: 6),
                      SizedBox(width: 8),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!includeChrome) return list;

    return Column(
      children: [
        // Home Top Bar skeleton (Avatar | GHOSST | CoinPill)
        Container(
          color: Colors.black,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: const Row(
            children: [
              SkeletonBox(height: 32, circle: true),
              Spacer(),
              Text(
                'GHOSST',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              Spacer(),
              SkeletonBox(width: 64, height: 28, radius: 999),
            ],
          ),
        ),
        // For You | Following tab bar skeleton
        Container(
          height: 44,
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Text(
                      'For You',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      child: Container(
                        width: 56,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Following',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: list),
        // Bottom 5-icon nav bar skeleton
        Container(
          height: 56,
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(top: BorderSide(color: AppColors.border, width: 0.8)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              SkeletonBox(width: 24, height: 24, radius: 6),
              SkeletonBox(width: 24, height: 24, radius: 6),
              SkeletonBox(width: 24, height: 24, radius: 6),
              SkeletonBox(width: 24, height: 24, radius: 6),
              SkeletonBox(width: 24, height: 24, radius: 6),
            ],
          ),
        ),
      ],
    );
  }
}

/// 2-column TikTok Shop product grid skeleton.
class ShopGridSkeleton extends StatelessWidget {
  const ShopGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.72,
      ),
      itemCount: 4,
      itemBuilder: (_, _) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SkeletonBox(width: double.infinity, height: double.infinity, radius: 0),
            ),
            Padding(
              padding: EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 110, height: 12),
                  SizedBox(height: 6),
                  SkeletonBox(width: 72, height: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Edge-to-edge X list skeleton (Leaderboard, Messages, Alerts).
class ListRowSkeleton extends StatelessWidget {
  const ListRowSkeleton({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      itemCount: count,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, thickness: 1, color: AppColors.border),
      itemBuilder: (_, _) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            SkeletonBox(height: 40, circle: true),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 130, height: 13),
                  SizedBox(height: 6),
                  SkeletonBox(width: 190, height: 11),
                ],
              ),
            ),
            SkeletonBox(width: 56, height: 13),
          ],
        ),
      ),
    );
  }
}

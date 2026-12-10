import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'x_icons.dart';

/// Shared visibility state for the auto-hiding Liquid Glass bottom nav bar.
final ValueNotifier<bool> bottomNavVisible = ValueNotifier<bool>(true);

enum SocialTab { home, shop, create, inbox, profile }

extension SocialTabPage on SocialTab {
  int get pageIndex => switch (this) {
    SocialTab.home => 0,
    SocialTab.shop => 1,
    SocialTab.inbox => 2,
    SocialTab.profile => 3,
    SocialTab.create => -1,
  };
}

class FiveTabBar extends StatefulWidget {
  const FiveTabBar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onCreate,
    this.unread = const {},
  });

  final SocialTab selected;
  final ValueChanged<SocialTab> onSelected;
  final VoidCallback onCreate;
  final Map<SocialTab, int> unread;

  @override
  State<FiveTabBar> createState() => _FiveTabBarState();
}

class _FiveTabBarState extends State<FiveTabBar> {
  static const double _pad = 6;
  static const double _barHeight = 62;
  static const double _lensHeight = 50;

  bool _pressing = false;
  bool _dragging = false;
  double? _dragLeft;
  int? _hoveredIdx;

  int get _selectedIdx => SocialTab.values.indexOf(widget.selected);

  void _triggerTab(int idx) {
    final tab = SocialTab.values[idx.clamp(0, SocialTab.values.length - 1)];
    if (tab == SocialTab.create) {
      widget.onCreate();
    } else {
      widget.onSelected(tab);
    }
  }

  void _updateDrag(double localDx, double innerWidth) {
    final slotW = innerWidth / 5;
    final maxLeft = slotW * 4;
    final clamped = (localDx - _pad - slotW / 2).clamp(0.0, maxLeft);
    final nextIdx = (clamped / slotW).round().clamp(0, 4);
    if (nextIdx != _hoveredIdx) {
      HapticFeedback.selectionClick().ignore();
    }
    setState(() {
      _dragging = true;
      _pressing = true;
      _dragLeft = clamped;
      _hoveredIdx = nextIdx;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = _hoveredIdx ?? _selectedIdx;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalW = constraints.maxWidth;
            final innerW = (totalW - _pad * 2).clamp(1.0, double.infinity);
            final slotW = innerW / 5;
            final targetLeft = _dragging && _dragLeft != null
                ? _dragLeft!
                : _selectedIdx * slotW;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) =>
                  _updateDrag(d.localPosition.dx, innerW),
              onHorizontalDragUpdate: (d) =>
                  _updateDrag(d.localPosition.dx, innerW),
              onHorizontalDragEnd: (_) {
                final dest = _hoveredIdx ?? _selectedIdx;
                setState(() {
                  _dragging = false;
                  _pressing = false;
                  _dragLeft = null;
                  _hoveredIdx = null;
                });
                _triggerTab(dest);
              },
              onHorizontalDragCancel: () {
                setState(() {
                  _dragging = false;
                  _pressing = false;
                  _dragLeft = null;
                  _hoveredIdx = null;
                });
              },
              onLongPressStart: (d) => _updateDrag(d.localPosition.dx, innerW),
              onLongPressMoveUpdate: (d) =>
                  _updateDrag(d.localPosition.dx, innerW),
              onLongPressEnd: (_) {
                final dest = _hoveredIdx ?? _selectedIdx;
                setState(() {
                  _dragging = false;
                  _pressing = false;
                  _dragLeft = null;
                  _hoveredIdx = null;
                });
                _triggerTab(dest);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    height: _barHeight,
                    padding: const EdgeInsets.symmetric(horizontal: _pad),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.12),
                          Colors.white.withValues(alpha: 0.05),
                          Colors.white.withValues(alpha: 0.09),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // Sliding Tactile 3D Liquid Glass Lens
                        AnimatedPositioned(
                          duration: _dragging
                              ? Duration.zero
                              : const Duration(milliseconds: 320),
                          curve: Curves.easeOutBack,
                          left: targetLeft,
                          top: (_barHeight - _lensHeight) / 2 - 1,
                          width: slotW,
                          height: _lensHeight,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 180),
                            scale: _pressing ? 1.07 : 1.0,
                            child: _GlassLens(pressing: _pressing),
                          ),
                        ),
                        // 5 Icons Row
                        Row(
                          children: [
                            for (var i = 0; i < SocialTab.values.length; i++)
                              Expanded(
                                child: _TabItem(
                                  tab: SocialTab.values[i],
                                  bar: widget,
                                  highlighted: i == activeIdx,
                                  pressing: _pressing && i == activeIdx,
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
          },
        ),
      ),
    );
  }
}

class _GlassLens extends StatelessWidget {
  const _GlassLens({required this.pressing});

  final bool pressing;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: pressing ? 0.42 : 0.30),
              Colors.white.withValues(alpha: pressing ? 0.16 : 0.11),
              Colors.white.withValues(alpha: pressing ? 0.26 : 0.18),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: pressing ? 0.68 : 0.44),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Curved upper mirror dome highlight
            Positioned(
              top: 2,
              left: 8,
              right: 8,
              height: 20,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: pressing ? 0.62 : 0.48),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.bar,
    required this.highlighted,
    required this.pressing,
  });

  final SocialTab tab;
  final FiveTabBar bar;
  final bool highlighted;
  final bool pressing;

  @override
  Widget build(BuildContext context) {
    final selected = tab == bar.selected;
    final label = switch (tab) {
      SocialTab.home => 'Home',
      SocialTab.shop => 'Shop',
      SocialTab.create => 'Create',
      SocialTab.inbox => 'Inbox',
      SocialTab.profile => 'Profile',
    };
    final xIcon = switch (tab) {
      SocialTab.home => XIconKind.home,
      SocialTab.shop => XIconKind.shop,
      SocialTab.create => XIconKind.search,
      SocialTab.inbox => XIconKind.mail,
      SocialTab.profile => XIconKind.profile,
    };
    final unread = bar.unread[tab] ?? 0;

    return Semantics(
      key: ValueKey('social-tab-semantics-${tab.name}'),
      button: true,
      selected: selected,
      label: tab == SocialTab.create ? 'Create reel' : label,
      child: SizedBox(
        key: ValueKey('social-tab-${tab.name}'),
        width: kTouchMin,
        height: kTouchMin,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tab == SocialTab.create
              ? bar.onCreate
              : () => bar.onSelected(tab),
          child: Center(
            child: AnimatedScale(
              duration: const Duration(milliseconds: 180),
              scale: pressing
                  ? 1.18
                  : highlighted
                  ? 1.08
                  : 1.0,
              child: tab == SocialTab.create
                  ? XIcon(
                      XIconKind.search,
                      size: 22,
                      color: highlighted ? Colors.white : AppColors.textDim,
                    )
                  : Stack(
                      clipBehavior: Clip.none,
                      children: [
                        XIcon(
                          xIcon,
                          size: 22,
                          filled: selected,
                          color: highlighted ? Colors.white : AppColors.textDim,
                        ),
                        if (unread > 0)
                          Positioned(
                            top: -4,
                            right: -6,
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 16),
                              height: 16,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.black,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                ),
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
}

class SocialAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SocialAppBar({
    super.key,
    required this.title,
    this.titleContent,
    this.actions = const [],
  });

  final String title;
  final Widget? titleContent;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
      title: titleContent ?? Text(title),
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: AppColors.border),
      ),
    );
  }
}

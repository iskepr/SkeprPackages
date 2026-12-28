import "dart:async";

import "package:flutter/material.dart";
import "package:skepr_ui/skepr_ui.dart";
import "package:skepr_ui/widgets/nav_bar/nav_bar_button.dart";
import "package:skepr_ui/widgets/nav_bar/nav_bar_entity.dart";

class NavBar extends StatefulWidget {
  const NavBar({
    super.key,
    required this.currentIndex,
    required this.onPageChanged,
    required this.items,
    this.hasRightAction = false,
    this.screenHostName,
  });

  final int currentIndex;
  final Function(int) onPageChanged;
  final List<NavBarEntity> items;
  final bool hasRightAction;
  final String? screenHostName;

  @override
  State<NavBar> createState() => _NavBarState();
}

class _NavBarState extends State<NavBar> {
  Timer? _trackTimer;
  int? _lastTrackedIndex;
  bool _wasCurrent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _notifyTracked(widget.currentIndex, immediate: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrent) {
      _lastTrackedIndex = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyTracked(widget.currentIndex, immediate: true);
      });
    }
    _wasCurrent = isCurrent;
  }

  @override
  void didUpdateWidget(covariant NavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _notifyTracked(widget.currentIndex);
    }
  }

  void _notifyTracked(int index, {bool immediate = false}) {
    if (index < 0 || index >= widget.items.length) return;
    _trackTimer?.cancel();
    final entity = widget.items[index];
    final screenName = entity.screenName?.trim() ?? "";
    if (entity.widget == null || screenName.isEmpty) {
      _lastTrackedIndex = null;
      SkeprMaterial.onScreenTracked?.call("", widget.screenHostName);
      return;
    }

    void send() {
      if (!mounted || _lastTrackedIndex == index) return;
      _lastTrackedIndex = index;
      SkeprMaterial.onScreenTracked?.call(screenName, widget.screenHostName);
    }

    if (immediate) {
      send();
    } else {
      _trackTimer = Timer(const Duration(milliseconds: 250), send);
    }
  }

  void handleTap(NavBarEntity entity, int index) {
    if (entity.widget != null) {
      widget.onPageChanged(index);
    } else {
      entity.onPressed?.call();
    }
  }

  @override
  void dispose() {
    _trackTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rightEntity = widget.hasRightAction ? widget.items.first : null;
    final leftItems = widget.hasRightAction
        ? widget.items.sublist(1)
        : widget.items;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [context.background, context.background.withValues(alpha: 0)],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: kLargePadding),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: kDefaultPadding),
        child: Row(
          mainAxisAlignment: widget.hasRightAction
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          children: [
            if (rightEntity != null)
              MyMaterial(
                width: kDefaultPadding * 3.2,
                height: kDefaultPadding * 3.2,
                borderRadius: BorderRadiusGeometry.circular(
                  kCircleBorderRadius,
                ),
                child: BarButton(
                  icon: rightEntity.icon,
                  buttonsLength: 1,
                  badge: rightEntity.badge,
                  isActive: rightEntity.isWidget && widget.currentIndex == 0,
                  onPressed: () => handleTap(rightEntity, 0),
                ),
              ),

            MyMaterial(
              padding: const EdgeInsets.symmetric(horizontal: kMediumPadding),
              borderRadius: BorderRadiusGeometry.circular(kCircleBorderRadius),
              height: 65,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: widget.hasRightAction
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceAround,
                children: leftItems.asMap().entries.map((entry) {
                  final int actualIndex = widget.hasRightAction
                      ? entry.key + 1
                      : entry.key;
                  final entity = entry.value;

                  return BarButton(
                    icon: entity.icon,
                    title: entity.title,
                    badgeColor: entity.badgeColor,
                    badge: entity.badge,
                    buttonsLength: leftItems.length,
                    isActive:
                        entity.isWidget && widget.currentIndex == actualIndex,
                    onPressed: () => handleTap(entity, actualIndex),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

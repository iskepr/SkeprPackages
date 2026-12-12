import "package:flutter/material.dart";
import "package:skepr_ui/skepr_ui.dart";

class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.icon,
    this.title,
    required this.onPressed,
    this.isActive = false,
    required this.buttonsLength,
    this.badgeColor,
    this.badge,
  });

  final IconData icon;
  final String? title;
  final Function() onPressed;
  final bool isActive;
  final int buttonsLength;
  final Color? badgeColor;
  final int? Function(BuildContext context)? badge;

  @override
  Widget build(BuildContext context) {
    final finalColor = (isActive
        ? context.text.withValues(alpha: 0.8)
        : Colors.grey);

    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: kAnimationFasterDuration,
        curve: kCurveEaseInOut,
        padding: const EdgeInsets.symmetric(
          horizontal: kMediumPadding * 1.2,
          vertical: kSmallPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isActive
                  ? (title != null ? 1.1 : 1.6)
                  : (title != null ? 1.0 : 1.4),
              duration: kAnimationFasterDuration,
              curve: kCurveEaseOutBack,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    textDirection: TextDirection.ltr,
                    size: kSoLargeFont,
                    color: finalColor,
                  ),
                  if (badge != null)
                    Positioned(
                      top: -5,
                      right: -7,
                      child: Builder(
                        builder: (context) {
                          final count = badge!(context) ?? 0;
                          final hasBadge = count > 0;
                          final badgeText = count > 99 ? "99+" : "$count";

                          return AnimatedScale(
                            scale: hasBadge ? 1.0 : 0.0,
                            duration: kAnimationFasterDuration,
                            curve: kCurveEaseOutBack,
                            child: AnimatedOpacity(
                              opacity: hasBadge ? 1.0 : 0.0,
                              duration: kAnimationFasterDuration,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.5,
                                  vertical: 1.5,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor ?? context.error,
                                  borderRadius: BorderRadius.circular(
                                    kCircleBorderRadius,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: AnimatedSwitcher(
                                  duration: kAnimationFasterDuration,
                                  transitionBuilder: (child, animation) =>
                                      ScaleTransition(
                                        scale: animation,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      ),
                                  child: Text(
                                    badgeText,
                                    key: ValueKey(badgeText),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (title != null)
              AnimatedSize(
                duration: kAnimationDuration,
                curve: kCurveEaseInOut,
                child: isActive
                    ? Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          title!,
                          style: TextStyle(
                            color: finalColor,
                            fontSize: kSoLargeFont / 2,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

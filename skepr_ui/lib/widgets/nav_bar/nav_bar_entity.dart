import "package:flutter/material.dart";

class NavBarEntity {
  final String title;
  final String? screenName;
  final IconData icon;
  final Widget? widget;
  final bool isRight;
  final bool isWidget;
  final Function? onPressed;
  final Color? badgeColor;
  final int? Function(BuildContext context)? badge;

  NavBarEntity({
    required this.title,
    this.screenName,
    required this.icon,
    this.widget,
    this.isRight = false,
    this.isWidget = true,
    this.onPressed,
    this.badgeColor,
    this.badge,
  });
}

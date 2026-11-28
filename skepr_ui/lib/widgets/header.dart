import "dart:math" as math;
import "package:flutter/material.dart";
import "package:flutter/rendering.dart";
import "package:skepr_ui/skepr_ui.dart";

class Header extends StatelessWidget {
  const Header({
    super.key,
    this.start,
    required this.title,
    this.center,
    this.withBackButton,
    this.end,
    this.bg,
  }) : assert(
         title is String || title is Widget,
         "title must be a String or a Widget",
       );

  final List<Widget>? start;
  final Object? title;
  final Widget? center;
  final List<Widget>? end;
  final bool? withBackButton;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    final canPop = withBackButton ?? Navigator.of(context).canPop();
    final statusBarHeight = MediaQuery.of(context).padding.top;
    final bg = this.bg ?? context.background;

    final leftSide = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (start != null) MyMaterial(child: Row(children: start!)),
        if (title != null) ...[
          if (start != null) const SizedBox(width: kSmallPadding),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: title is String
                  ? Text(
                      title as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: kLargeFont,
                        height: 2,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : title as Widget,
            ),
          ),
        ],
      ],
    );

    final rightSide = (end == null && !canPop)
        ? null
        : MyMaterial(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...?end,
                if (canPop)
                  IconButton(
                    icon: const Icon(LucideIcons.chevronRight),
                    onPressed: () => context.close(),
                  ),
              ],
            ),
          );

    final middle = center == null
        ? null
        : DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: center!,
          );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [bg.withOpacity(0), bg],
        ),
      ),
      padding: EdgeInsets.symmetric(
        vertical: statusBarHeight == 0 ? kDefaultPadding : kSmallPadding,
        horizontal: kDefaultPadding,
      ),
      child: SafeArea(
        bottom: false,
        child: _AppleHeaderBar(
          leading: leftSide,
          middle: middle,
          trailing: rightSide,
          spacing: kSmallPadding,
        ),
      ),
    );
  }
}

enum _HeaderSlot { leading, middle, trailing }

class _AppleHeaderBar
    extends SlottedMultiChildRenderObjectWidget<_HeaderSlot, RenderBox> {
  const _AppleHeaderBar({
    required this.leading,
    this.middle,
    this.trailing,
    required this.spacing,
  });

  final Widget leading;
  final Widget? middle;
  final Widget? trailing;
  final double spacing;

  @override
  Iterable<_HeaderSlot> get slots => _HeaderSlot.values;

  @override
  Widget? childForSlot(_HeaderSlot slot) => switch (slot) {
    _HeaderSlot.leading => leading,
    _HeaderSlot.middle => middle,
    _HeaderSlot.trailing => trailing,
  };

  @override
  SlottedContainerRenderObjectMixin<_HeaderSlot, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderAppleHeader(
    spacing: spacing,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderAppleHeader renderObject,
  ) {
    renderObject
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}

class _RenderAppleHeader extends RenderBox
    with SlottedContainerRenderObjectMixin<_HeaderSlot, RenderBox> {
  _RenderAppleHeader({
    required double spacing,
    required TextDirection textDirection,
  }) : _spacing = spacing,
       _textDirection = textDirection;

  double _spacing;
  double get spacing => _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final maxWidth = constraints.maxWidth;
    final maxHeight = constraints.maxHeight;
    final isRtl = textDirection == TextDirection.rtl;

    final leading = childForSlot(_HeaderSlot.leading);
    final middle = childForSlot(_HeaderSlot.middle);
    final trailing = childForSlot(_HeaderSlot.trailing);

    Size layout(RenderBox? child, double width) {
      if (child == null) return Size.zero;
      child.layout(
        BoxConstraints(
          maxWidth: width.clamp(0.0, maxWidth),
          maxHeight: maxHeight,
        ),
        parentUsesSize: true,
      );
      return child.size;
    }

    final trailingSize = layout(trailing, maxWidth * 0.45);
    final trailingSpace = trailing != null ? trailingSize.width + spacing : 0.0;

    final leadingWidth = middle != null
        ? (maxWidth - trailingSpace - spacing).clamp(0.0, maxWidth * 0.45)
        : maxWidth - trailingSpace;
    final leadingSize = layout(leading, leadingWidth);

    final startOccupied = leading != null ? leadingSize.width + spacing : 0.0;
    final endOccupied = trailing != null ? trailingSize.width + spacing : 0.0;
    final middleSize = layout(middle, maxWidth - startOccupied - endOccupied);

    final finalHeight = constraints.constrainHeight(
      [
        leadingSize.height,
        middleSize.height,
        trailingSize.height,
      ].reduce(math.max),
    );
    size = Size(maxWidth, finalHeight);

    void place(RenderBox? child, Size childSize, double x) {
      if (child == null) return;
      (child.parentData as BoxParentData).offset = Offset(
        x,
        (finalHeight - childSize.height) / 2,
      );
    }

    place(leading, leadingSize, isRtl ? maxWidth - leadingSize.width : 0.0);
    place(trailing, trailingSize, isRtl ? 0.0 : maxWidth - trailingSize.width);

    if (middle != null) {
      final idealX = (maxWidth - middleSize.width) / 2;
      final minX = isRtl ? endOccupied : startOccupied;
      final maxX = isRtl
          ? maxWidth - startOccupied - middleSize.width
          : maxWidth - endOccupied - middleSize.width;
      place(middle, middleSize, minX <= maxX ? idealX.clamp(minX, maxX) : minX);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      final parentData = child.parentData as BoxParentData;
      context.paintChild(child, parentData.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final parentData = child.parentData as BoxParentData;
      if (result.addWithPaintOffset(
        offset: parentData.offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      )) {
        return true;
      }
    }
    return false;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      children.fold(0.0, (h, c) => math.max(h, c.getMinIntrinsicHeight(width)));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      children.fold(0.0, (h, c) => math.max(h, c.getMaxIntrinsicHeight(width)));
}

import "dart:math" as math;
import "dart:ui" as ui;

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
    this.bottom,
    this.bg,
  }) : assert(
         title is String || title is Widget,
         "title must be a String or a Widget",
       );

  final List<Widget>? start;
  final Object title;
  final Widget? center;
  final Widget? bottom;
  final List<Widget>? end;
  final bool? withBackButton;
  final Color? bg;

  static const double _kPillHeight = kMinInteractiveDimension;
  static const double _kPillPadding = 4.0;
  static const double _kInnerButtonSize = _kPillHeight - (_kPillPadding * 2);

  Widget _buildPill(List<Widget> items) {
    final isSingle = items.length == 1;
    return MyMaterial(
      height: _kPillHeight,
      width: isSingle ? _kPillHeight : null,
      padding: const EdgeInsets.all(_kPillPadding),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            fixedSize: const Size.square(_kInnerButtonSize),
            minimumSize: const Size.square(_kInnerButtonSize),
            maximumSize: const Size.square(_kInnerButtonSize),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        child: isSingle
            ? Center(child: items.first)
            : Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: items,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = withBackButton ?? Navigator.of(context).canPop();
    final statusBarHeight = MediaQuery.of(context).padding.top;
    final bg = this.bg ?? context.background;

    final hasStart = start != null && start!.isNotEmpty;
    final leftSide = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (hasStart) ...[
          _buildPill(start!),
          const SizedBox(width: kSmallPadding),
        ],
        Flexible(
          child: switch (title) {
            final String text => Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: kLargeFont,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
            final Widget widget => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: widget,
            ),
            _ => const SizedBox.shrink(),
          },
        ),
      ],
    );

    final endItems = <Widget>[
      ...?end,
      if (canPop)
        IconButton(
          icon: const Icon(LucideIcons.chevronRight),
          onPressed: () => context.close(),
        ),
    ];

    final rightSide = endItems.isEmpty ? null : _buildPill(endItems);

    final middle = switch (center) {
      null => null,
      final DynamicIsland island => island,
      final Widget other => DynamicIsland(compact: other),
    };

    return Stack(
      children: [
        // الخلفية الشفافة لا تستقبل أي لمس نهائياً
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [bg.withValues(alpha: 0), bg],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: statusBarHeight == 0 ? kDefaultPadding : kSmallPadding,
              horizontal: kDefaultPadding,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HeaderBar(
                  leading: leftSide,
                  middle: middle,
                  trailing: rightSide,
                  spacing: kSmallPadding,
                ),
                if (bottom != null) ...[
                  const SizedBox(height: kSmallPadding),
                  bottom!,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _HeaderSlot { leading, middle, trailing }

class _HeaderBar
    extends SlottedMultiChildRenderObjectWidget<_HeaderSlot, RenderBox> {
  const _HeaderBar({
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
  ) => _RenderHeaderBar(
    spacing: spacing,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderHeaderBar renderObject,
  ) {
    renderObject
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}

class _RenderHeaderBar extends RenderBox
    with SlottedContainerRenderObjectMixin<_HeaderSlot, RenderBox> {
  _RenderHeaderBar({required this._spacing, required this._textDirection});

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

    void place(RenderBox? child, double x, double y) {
      if (child == null) return;
      (child.parentData as BoxParentData).offset = Offset(x, y);
    }

    final trailingSize = layout(trailing, maxWidth);
    final trailingOccupied = trailingSize.width > 0
        ? trailingSize.width + spacing
        : 0.0;

    final island = findDynamicIslandMetrics(middle);
    // The title leaves at least a tappable pill's width for the island.
    final islandReserve = island != null ? kMinInteractiveDimension : 0.0;
    final leadingSize = layout(
      leading,
      middle != null
          ? (maxWidth - trailingOccupied - spacing - islandReserve).clamp(
              0.0,
              maxWidth * 0.45,
            )
          : maxWidth - trailingOccupied,
    );
    final startOccupied = leadingSize.width > 0
        ? leadingSize.width + spacing
        : 0.0;
    final gap = math.max(0.0, maxWidth - startOccupied - trailingOccupied);

    final rowHeight = math.max(leadingSize.height, trailingSize.height);

    final middleProgress = island?.expansionProgress ?? 0.0;
    var middleCompactWidth = 0.0;
    var openWidth = maxWidth;
    var middleSize = Size.zero;
    if (middle != null && island != null) {
      // The island keeps its compact width, then grows to the full bar width
      // and covers whatever sits beside it while expanded.
      middleCompactWidth = math.min(island.compactExtent, gap);
      // Opened, it fills a phone-width bar; on wider bars it is only as wide
      // as its content needs.
      openWidth = math.max(
        middleCompactWidth,
        maxWidth <= island.maxExpandedWidth
            ? maxWidth
            : math.min(maxWidth, island.expandedExtent),
      );
      final width = ui.lerpDouble(
        middleCompactWidth,
        openWidth,
        middleProgress,
      )!;
      middle.layout(
        BoxConstraints(minWidth: width, maxWidth: width, maxHeight: maxHeight),
        parentUsesSize: true,
      );
      middleSize = middle.size;
    } else {
      middleSize = layout(middle, gap);
      middleCompactWidth = middleSize.width;
    }

    final barHeight = constraints.constrainHeight(
      math.max(
        kMinInteractiveDimension,
        math.max(rowHeight, middleSize.height),
      ),
    );
    size = Size(maxWidth, barHeight);

    place(
      leading,
      isRtl ? maxWidth - leadingSize.width : 0.0,
      (barHeight - leadingSize.height) / 2,
    );
    place(
      trailing,
      isRtl ? 0.0 : maxWidth - trailingSize.width,
      (barHeight - trailingSize.height) / 2,
    );

    if (middle != null) {
      final ideal = (maxWidth - middleCompactWidth) / 2;
      final minX = isRtl ? trailingOccupied : startOccupied;
      final maxX = isRtl
          ? maxWidth - startOccupied - middleCompactWidth
          : maxWidth - trailingOccupied - middleCompactWidth;
      final compactX = minX <= maxX ? ideal.clamp(minX, maxX) : minX;
      // Opened, it sits centered in the bar (edge to edge when it fills it).
      final openX = (maxWidth - openWidth) / 2;
      place(
        middle,
        ui.lerpDouble(compactX, openX, middleProgress)!,
        (barHeight - middleSize.height) / 2,
      );
    }
  }

  // The middle slot is painted last and hit-tested first so an expanded
  // island sits above the header buttons.
  List<RenderBox> get _paintOrder => [
    ?childForSlot(_HeaderSlot.leading),
    ?childForSlot(_HeaderSlot.trailing),
    ?childForSlot(_HeaderSlot.middle),
  ];

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _paintOrder) {
      final parentData = child.parentData as BoxParentData;
      context.paintChild(child, parentData.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _paintOrder.reversed) {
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
  double computeMinIntrinsicHeight(double width) => children.fold(
    kMinInteractiveDimension,
    (h, c) => math.max(h, c.getMinIntrinsicHeight(width)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => children.fold(
    kMinInteractiveDimension,
    (h, c) => math.max(h, c.getMaxIntrinsicHeight(width)),
  );
}

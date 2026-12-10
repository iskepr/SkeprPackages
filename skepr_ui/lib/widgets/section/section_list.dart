import "package:flutter/material.dart";
import "package:skepr_ui/skepr_ui.dart";

const int kDefaultSectionListInitialItems = 30;
const int kDefaultSectionListIncrement = 30;

class SectionList<T> extends StatefulWidget {
  final List<T> listItems;
  final String? errorMessage;
  final String? emptyMessage;
  final EdgeInsets? padding;
  final int? lengthLimit;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final int initialItemCount;
  final int loadMoreIncrement;
  final String? showMoreText;
  final bool autoGrid;
  final double minGridItemWidth;
  final double gridSpacing;
  final int? maxGridColumns;

  const SectionList({
    super.key,
    required this.listItems,
    this.errorMessage,
    this.emptyMessage,
    this.padding,
    this.lengthLimit,
    required this.itemBuilder,
    this.initialItemCount = kDefaultSectionListInitialItems,
    this.loadMoreIncrement = kDefaultSectionListIncrement,
    this.showMoreText,
    this.autoGrid = false,
    this.minGridItemWidth = 300,
    this.gridSpacing = kSmallPadding,
    this.maxGridColumns,
  });

  @override
  State<SectionList<T>> createState() => _SectionListState<T>();
}

class _SectionListState<T> extends State<SectionList<T>> {
  late int _visibleCount;

  @override
  void initState() {
    super.initState();
    _visibleCount = widget.initialItemCount;
  }

  @override
  void didUpdateWidget(covariant SectionList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.listItems.length < _visibleCount) {
      final baseLimit = widget.initialItemCount;
      _visibleCount = widget.listItems.length > baseLimit
          ? widget.listItems.length
          : baseLimit;
    }
  }

  void _showMore() {
    setState(() {
      _visibleCount += widget.loadMoreIncrement;
    });
  }

  Widget _buildShowMoreButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSmallPadding),
      child: Center(
        child: TextButton(
          onPressed: _showMore,
          child: Text(widget.showMoreText ?? "عرض المزيد"),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.listItems.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(kSmallPadding),
        child: Center(
          child: Text(
            widget.errorMessage ?? widget.emptyMessage ?? "لا يوجد بيانات",
          ),
        ),
      );
    }

    final int visibleCount = _visibleCount < widget.listItems.length
        ? _visibleCount
        : widget.listItems.length;
    final bool hasMore = visibleCount < widget.listItems.length;
    final EdgeInsets listPadding =
        widget.padding ?? const EdgeInsets.all(kSmallPadding);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth =
            (constraints.maxWidth - listPadding.horizontal).clamp(
              0.0,
              double.infinity,
            );
        final double spacing = widget.gridSpacing;

        int columns = 1;
        if (widget.autoGrid && availableWidth > 0) {
          columns =
              ((availableWidth + spacing) / (widget.minGridItemWidth + spacing))
                  .floor()
                  .clamp(1, widget.maxGridColumns ?? 6);
        }

        final int rowCount = columns == 1
            ? visibleCount
            : (visibleCount / columns).ceil();
        final int totalItems = rowCount + (hasMore ? 1 : 0);

        Widget buildRow(BuildContext context, int index) {
          if (hasMore && index == rowCount) {
            return _buildShowMoreButton();
          }

          if (columns == 1) {
            return widget.itemBuilder(context, widget.listItems[index], index);
          }

          final int startIndex = index * columns;
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < rowCount - 1 ? spacing : 0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: spacing,
              children: [
                for (int col = 0; col < columns; col++)
                  Expanded(
                    child: (startIndex + col) < visibleCount
                        ? widget.itemBuilder(
                            context,
                            widget.listItems[startIndex + col],
                            startIndex + col,
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          );
        }

        if (widget.lengthLimit != null) {
          return _LimitedListView(
            lengthLimit: widget.lengthLimit!,
            itemCount: totalItems,
            padding: listPadding,
            itemBuilder: buildRow,
          );
        }

        return ListView.builder(
          padding: listPadding,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalItems,
          itemBuilder: buildRow,
        );
      },
    );
  }
}

class _LimitedListView extends StatelessWidget {
  final int lengthLimit;
  final int itemCount;
  final EdgeInsets padding;
  final NullableIndexedWidgetBuilder itemBuilder;

  const _LimitedListView({
    required this.lengthLimit,
    required this.itemCount,
    required this.padding,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    const double kEstimatedTileHeight = 50;
    final double calculatedMaxHeight =
        (kEstimatedTileHeight * lengthLimit) + padding.vertical;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: calculatedMaxHeight),
      child: ListView.builder(
        padding: padding,
        shrinkWrap: true,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    );
  }
}

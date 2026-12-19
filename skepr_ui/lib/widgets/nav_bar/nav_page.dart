import "package:flutter/material.dart";
import "package:flutter/rendering.dart";
import "package:skepr_ui/skepr_ui.dart";
import "package:skepr_ui/widgets/nav_bar/pull_refresh_wrapper.dart";
import "package:url_launcher/url_launcher.dart";

export "package:skepr_ui/widgets/header.dart";
export "package:skepr_ui/widgets/nav_bar/nav_bar.dart";
export "package:skepr_ui/widgets/nav_bar/nav_bar_entity.dart";
export "package:skepr_ui/widgets/nav_bar/pull_refresh_wrapper.dart";

class NavPageLayout {
  const NavPageLayout({
    this.isScrollable = true,
    this.overlapHeader = false,
    this.withMyLink = true,
    this.pullToRefresh = true,
    this.padding,
  });

  final bool isScrollable, overlapHeader, withMyLink, pullToRefresh;
  final EdgeInsets? padding;
}

class NavPage extends StatelessWidget {
  const NavPage({
    super.key,
    this.child,
    this.pages,
    this.pageController,
    this.onPageChanged,
    required this.header,
    this.reverse = false,
    this.isScrollable = true,
    this.overlapHeader = false,
    this.withMyLink = true,
    this.onRefresh,
    this.padding,
    this.layoutBuilder,
  });

  final Widget header;
  final Widget? child;
  final List<Widget>? pages;
  final PageController? pageController;
  final Function(int)? onPageChanged;
  final bool reverse, isScrollable, overlapHeader;
  final bool withMyLink;
  final EdgeInsets? padding;
  final Future<void> Function()? onRefresh;
  final NavPageLayout Function(int index)? layoutBuilder;

  bool get enableRefresh => onRefresh != null;

  NavPageLayout _layoutFor(int index) {
    return layoutBuilder?.call(index) ??
        NavPageLayout(
          isScrollable: isScrollable,
          overlapHeader: overlapHeader,
          withMyLink: withMyLink,
          pullToRefresh: enableRefresh,
          padding: padding,
        );
  }

  @override
  Widget build(BuildContext context) {
    return _IslandCollapseHost(
      builder: (context, collapse) => DynamicIslandCollapseScope(
        signal: collapse,
        child: Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<UserScrollNotification>(
                // Only scrolls the user drives (finger, wheel, trackpad)
                // collapse the island, not scrolls made from code.
                onNotification: (notification) {
                  if (notification.direction != ScrollDirection.idle) {
                    collapse.collapseAll();
                  }
                  return false;
                },
                child: _buildBody(context),
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: header),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final double statusBarHeight = MediaQuery.of(context).padding.top;
    final double totalTopPadding = statusBarHeight + 65;

    final Widget finalBody = pages != null
        ? PageView.builder(
            controller: pageController,
            onPageChanged: onPageChanged,
            itemCount: pages!.length,
            itemBuilder: (context, index) {
              final layout = _layoutFor(index);
              return _buildScrollablePage(
                _buildContent(pages![index], totalTopPadding, layout),
                totalTopPadding,
                layout,
              );
            },
          )
        : _buildSinglePage(totalTopPadding);

    return finalBody;
  }

  Widget _buildSinglePage(double totalTopPadding) {
    final layout = _layoutFor(0);
    return _buildScrollablePage(
      _buildContent(child!, totalTopPadding, layout),
      totalTopPadding,
      layout,
    );
  }

  Widget _buildScrollablePage(
    Widget pageContent,
    double totalTopPadding,
    NavPageLayout layout,
  ) {
    final bool canRefresh = enableRefresh && layout.pullToRefresh;

    if (!layout.isScrollable) {
      if (!canRefresh || reverse) return pageContent;

      return PullRefreshWrapper(
        topOffset: totalTopPadding,
        onRefresh: onRefresh!,
        builder: (_) => SizedBox.expand(child: pageContent),
      );
    }

    if (!canRefresh || reverse) {
      return SingleChildScrollView(
        reverse: reverse,
        padding: EdgeInsets.only(top: totalTopPadding),
        child: pageContent,
      );
    }

    return PullRefreshWrapper(
      topOffset: totalTopPadding,
      onRefresh: onRefresh!,
      builder: (controller) => SingleChildScrollView(
        controller: controller,
        physics: const ClampingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.only(top: totalTopPadding),
        child: pageContent,
      ),
    );
  }

  Widget _buildFooter(bool showLink) {
    if (!showLink) return const SizedBox.shrink();
    return Column(
      children: [
        TextButton(
          onPressed: () => launchUrl(Uri.parse("$kSkeprWebsite?from=Hodor")),
          child: Center(
            child: TextIcon(
              l10n.codeBySkepr,
              icon: LucideIcons.codeXml,
              disabled: false,
              size: kLargeFont,
            ),
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildContent(
    Widget content,
    double topPadding,
    NavPageLayout layout,
  ) {
    final paddedContent = Padding(
      padding:
          layout.padding ??
          const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Column(
        children: [
          if (!layout.isScrollable && !layout.overlapHeader)
            SizedBox(height: topPadding),
          layout.isScrollable ? content : Expanded(child: content),
          _buildFooter(layout.withMyLink),
        ],
      ),
    );

    return layout.isScrollable
        ? paddedContent
        : SizedBox.expand(child: paddedContent);
  }
}

/// Owns the signal that collapses the page's islands when the user scrolls.
class _IslandCollapseHost extends StatefulWidget {
  const _IslandCollapseHost({required this.builder});

  final Widget Function(
    BuildContext context,
    DynamicIslandCollapseSignal collapse,
  )
  builder;

  @override
  State<_IslandCollapseHost> createState() => _IslandCollapseHostState();
}

class _IslandCollapseHostState extends State<_IslandCollapseHost> {
  final DynamicIslandCollapseSignal _collapse = DynamicIslandCollapseSignal();

  @override
  void dispose() {
    _collapse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _collapse);
}

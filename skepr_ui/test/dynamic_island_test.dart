import "package:flutter/gestures.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:skepr_ui/skepr_ui.dart";
import "package:skepr_ui/widgets/nav_bar/nav_page.dart";

const Key _islandKey = Key("island");
const Key _endButtonKey = Key("end");

Widget _app({
  required DynamicIslandController controller,
  bool isLoading = false,
  DynamicIslandLoadingStyle loadingStyle = DynamicIslandLoadingStyle.sweep,
  VoidCallback? onEndPressed,
  VoidCallback? onDetailTap,
}) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Header(
                title: "Page",
                withBackButton: false,
                end: [
                  IconButton(
                    key: _endButtonKey,
                    onPressed: onEndPressed,
                    icon: const Icon(Icons.close),
                  ),
                ],
                center: DynamicIsland(
                  key: _islandKey,
                  controller: controller,
                  isLoading: isLoading,
                  loadingStyle: loadingStyle,
                  loadingColor: Colors.red,
                  autoCollapseAfter: const Duration(seconds: 2),
                  compact: const Text("compact"),
                  expanded: Builder(
                    builder: (context) => TextButton(
                      onPressed: () {
                        onDetailTap?.call();
                        DynamicIsland.of(context).collapse();
                      },
                      child: const Text("detail"),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets("expands to full width over the buttons and collapses", (
    tester,
  ) async {
    // A phone-sized screen, narrower than the island's max open width.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = DynamicIslandController();
    addTearDown(controller.dispose);
    var endPressed = 0;
    await tester.pumpWidget(
      _app(controller: controller, onEndPressed: () => endPressed++),
    );

    final compactRect = tester.getRect(find.byKey(_islandKey));
    final buttonRect = tester.getRect(find.byKey(_endButtonKey));
    expect(compactRect.overlaps(buttonRect), isFalse);
    expect(find.text("detail"), findsNothing);

    await tester.tap(find.text("compact"));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);

    final expandedRect = tester.getRect(find.byKey(_islandKey));
    expect(expandedRect.width, greaterThan(compactRect.width));
    expect(expandedRect.overlaps(buttonRect), isTrue);
    expect(expandedRect.height, greaterThan(compactRect.height));

    // The expanded island is hit-tested above the header button.
    await tester.tapAt(buttonRect.center);
    await tester.pump();
    expect(endPressed, 0);

    // Content can collapse the island through DynamicIsland.of.
    await tester.tap(find.text("detail"));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
    expect(find.text("detail"), findsNothing);
    expect(tester.getRect(find.byKey(_islandKey)).width, compactRect.width);

    // Collapsed: the header button is reachable again.
    await tester.tapAt(buttonRect.center);
    await tester.pump();
    expect(endPressed, 1);
  });

  testWidgets("collapses on outside tap and after the idle timeout", (
    tester,
  ) async {
    final controller = DynamicIslandController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller: controller));

    controller.expand();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 500));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);

    controller.expand();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets("effects ticker runs only while active", (tester) async {
    final controller = DynamicIslandController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(controller: controller, isLoading: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      _app(
        controller: controller,
        isLoading: true,
        loadingStyle: DynamicIslandLoadingStyle.wave,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(_app(controller: controller));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("activity changes during a sibling build are deferred", (
    tester,
  ) async {
    final activity = ValueNotifier(false);
    DynamicIsland.activity = activity;
    addTearDown(() {
      DynamicIsland.activity = null;
      activity.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const DynamicIsland(compact: Text("compact")),
              Builder(
                builder: (_) {
                  if (!activity.value) activity.value = true;
                  return const Text("trigger");
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets("stays in the button row when the summary is long", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const summary = "A summary far too long for the gap";
    final controller = DynamicIslandController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: NavPage(
              withMyLink: false,
              header: Header(
                title: "My lectures",
                withBackButton: false,
                end: [
                  for (final key in const ["a", "b", "c"])
                    IconButton(
                      key: Key(key),
                      onPressed: () {},
                      icon: const Icon(Icons.home),
                    ),
                ],
                center: DynamicIsland(
                  key: _islandKey,
                  controller: controller,
                  compact: const Text(summary),
                  expanded: const Text("detail"),
                ),
              ),
              child: const Text("content", key: Key("content")),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // It never drops under the buttons, and it stays between them and the
    // title instead of covering either.
    final islandRect = tester.getRect(find.byKey(_islandKey));
    final buttonRect = tester.getRect(find.byKey(const Key("c")));
    final titleRect = tester.getRect(find.text("My lectures"));
    expect(islandRect.top, lessThan(buttonRect.bottom));
    expect(islandRect.left, greaterThanOrEqualTo(buttonRect.right));
    expect(islandRect.right, lessThanOrEqualTo(titleRect.left));
    expect(islandRect.width, greaterThanOrEqualTo(kMinInteractiveDimension));

    // The page content keeps its usual start under the header row.
    final contentTop = tester.getTopLeft(find.byKey(const Key("content"))).dy;
    expect(contentTop, closeTo(65, 0.01));

    // Tapping still opens it to the full width over the buttons.
    await tester.tap(find.byKey(_islandKey));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
    expect(find.text("detail"), findsOneWidget);
    expect(
      tester.getRect(find.byKey(_islandKey)).width,
      greaterThan(islandRect.width),
    );
    controller.collapse();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_islandKey)), islandRect);
  });

  testWidgets("opens as wide as its content on large screens", (tester) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<Rect> openRect(Widget expanded) async {
      final controller = DynamicIslandController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Header(
              title: "Page",
              withBackButton: false,
              center: DynamicIsland(
                key: _islandKey,
                controller: controller,
                compact: const Text("compact"),
                expanded: expanded,
              ),
            ),
          ),
        ),
      );
      controller.expand();
      await tester.pumpAndSettle();
      return tester.getRect(find.byKey(_islandKey));
    }

    // Short details open no wider than the comfortable minimum, centered.
    final small = await openRect(
      const DynamicIslandRow(icon: Icons.person, label: "Users", value: "5"),
    );
    expect(small.width, closeTo(300, 0.01));
    expect(small.center.dx, closeTo(700, 0.01));

    // Long details grow until the max width.
    final large = await openRect(Text("long detail " * 40));
    expect(large.width, closeTo(560, 0.01));
  });

  testWidgets("collapses when the user scrolls the page", (tester) async {
    final controller = DynamicIslandController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NavPage(
            withMyLink: false,
            isScrollable: false,
            header: Header(
              title: "Page",
              withBackButton: false,
              center: DynamicIsland(
                controller: controller,
                compact: const Text("compact"),
                expanded: const Text("detail"),
              ),
            ),
            child: ListView(
              controller: scroll,
              children: [
                for (var i = 0; i < 60; i++)
                  SizedBox(height: 50, child: Text("row $i")),
              ],
            ),
          ),
        ),
      ),
    );

    controller.expand();
    await tester.pumpAndSettle();

    // Scrolling from code, such as a chat jumping to a new message, keeps it.
    scroll.jumpTo(300);
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);

    // A mouse wheel scroll has no pointer down, so only the scroll signal
    // can collapse it.
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(200, 500)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(300));
    expect(controller.isExpanded, isFalse);
  });
}

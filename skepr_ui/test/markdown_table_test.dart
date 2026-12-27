import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:skepr_ui/widgets/markdown/markdown.dart";

void main() {
  Widget wrap(String data, {double width = 320}) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: width,
        child: SkeprMarkdown(data, selectable: false),
      ),
    ),
  );

  testWidgets("جدول عربي عريض بيسكرول أفقي من غير أخطاء", (tester) async {
    await tester.pumpWidget(
      wrap(
        "| حدود الفئات | 37 - 49 | 50 - 62 | 63 - 75 | 76 - 88 | 89 - 101 |\n"
        "|---|---|---|---|---|---|\n"
        "| التكرار | 4 | 8 | 11 | 12 | 5 |",
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(Table), findsOneWidget);
    final table = tester.widget<Table>(find.byType(Table));
    expect(table.defaultColumnWidth, isA<IntrinsicColumnWidth>());
    expect(table.defaultVerticalAlignment, TableCellVerticalAlignment.middle);

    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    expect(scroll.scrollDirection, Axis.horizontal);
    expect(scroll.controller!.position.maxScrollExtent, greaterThan(0));
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(-180, 0),
    );
    await tester.pumpAndSettle();
    expect(scroll.controller!.offset, greaterThan(0));

    final decoratedBoxes = find.descendant(
      of: find.byType(SingleChildScrollView).first,
      matching: find.byType(DecoratedBox),
    );
    expect(decoratedBoxes, findsOneWidget);
    final decoration =
        tester.widget<DecoratedBox>(decoratedBoxes).decoration as BoxDecoration;
    expect(decoration.borderRadius, isA<BorderRadius>());
    expect((decoration.borderRadius as BorderRadius).topLeft.x, greaterThan(0));
  });

  testWidgets("جدول ضيق بيملا عرض المكان", (tester) async {
    await tester.pumpWidget(
      wrap("| أ | ب |\n|---|---|\n| 1 | 2 |", width: 360),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(Table), findsOneWidget);
    final tableWidth = tester.getSize(find.byType(Table)).width;
    expect(tableWidth, closeTo(360 - 40, 0.5));
  });

  testWidgets("ماث جوا خلايا الجدول ما بيكسرش العرض", (tester) async {
    await tester.pumpWidget(
      wrap(
        "| القانون | القيمة | Q3 | أ |\n"
        "|---|---|---|---|\n"
        r"| $r = 1 - \frac{6\sum d^2}{n(n^2 - 1)}$ | 0.9 | $Q_3$ | $x^2 + a_1$ |",
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(Table), findsOneWidget);
    final table = tester.widget<Table>(find.byType(Table));
    expect(table.defaultColumnWidth, isA<IntrinsicColumnWidth>());
    final scrollViews = find.descendant(
      of: find.byType(Table),
      matching: find.byType(SingleChildScrollView),
    );
    expect(scrollViews, findsNothing);
  });
}

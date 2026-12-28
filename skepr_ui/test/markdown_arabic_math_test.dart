import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:skepr_ui/widgets/markdown/markdown.dart";

void main() {
  testWidgets("كسر بسطه عربي يتعرض كامل باتجاهه الصحيح", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SkeprMarkdown(
            r"$$x_i = \frac{الحد الأدنى الظاهري + الحد الأعلى الظاهري}{2}$$",
            selectable: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // النص العربي موجود بترتيبه الطبيعي، مش معكوس ولا ملفوف بـ \text{}
    expect(
      find.textContaining("الحد الأدنى الظاهري + الحد الأعلى الظاهري"),
      findsOneWidget,
    );
    expect(find.byType(Divider), findsOneWidget);
  });
}

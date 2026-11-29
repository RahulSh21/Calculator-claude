import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/tools/domain/everyday.dart';
import 'package:calculator/features/tools/presentation/everyday_tools.dart';
import 'package:calculator/features/tools/presentation/tools_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Future<ProviderContainer> openTool(
  WidgetTester tester,
  ToolId tool, {
  KeyValueStore? store,
  Size size = const Size(400, 860),
}) async {
  final c = await pumpApp(
    tester,
    store: store,
    size: size,
    overrides: [todayProvider.overrideWithValue(const Date(2026, 11, 29))],
  );
  await tester.tap(find.byKey(const Key('tab_tools')));
  await tester.pumpAndSettle();
  GoRouter.of(tester.element(find.byKey(const Key('tools_list'))))
      .go('/tools/${tool.name}');
  await tester.pumpAndSettle();
  return c;
}

String result(WidgetTester tester, String label) =>
    tester.widget<Text>(find.byKey(Key('result_$label'))).data!;

Future<void> type(WidgetTester tester, String inputKey, String text) async {
  await tester.enterText(find.byKey(Key('field_$inputKey')), text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tools tab lists every tool', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab_tools')));
    await tester.pumpAndSettle();
    final list = find
        .descendant(
          of: find.byKey(const Key('tools_list')),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final t in ToolId.values) {
      await tester.scrollUntilVisible(
        find.byKey(Key('tool_${t.name}')),
        150,
        scrollable: list,
      );
    }
    // Back to the top, then open a tool by tapping it.
    await tester.fling(list, const Offset(0, 3000), 5000);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tool_gst')));
    await tester.pumpAndSettle();
    expect(find.text('Add GST'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tools_list')), findsOneWidget);
  });

  testWidgets('EMI: defaults, monthly schedule, months unit', (tester) async {
    await openTool(tester, ToolId.emi);
    expect(result(tester, 'Monthly EMI'), '8,678.23');
    expect(result(tester, 'Total interest'), '1,082,775.76');
    expect(find.text('20'), findsWidgets, reason: 'yearly rows 1–20');

    final body = find
        .descendant(
          of: find.byKey(const Key('tool_body')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('emi_monthly')),
      200,
      scrollable: body,
    );
    await tester.tap(find.byKey(const Key('emi_monthly')));
    await tester.pumpAndSettle();
    expect(find.text('7,083.33'), findsOneWidget, reason: 'month 1 interest');

    await tester.scrollUntilVisible(
      find.text('Months'),
      -200,
      scrollable: body,
    );
    await tester.tap(find.text('Months'));
    await tester.pumpAndSettle();
    await type(tester, 'emi.tenure', '240');
    expect(result(tester, 'Monthly EMI'), '8,678.23');
    await type(tester, 'emi.tenure', '');
    expect(result(tester, 'Monthly EMI'), '—');
  });

  testWidgets('GST: add and remove, quick-pick rates', (tester) async {
    await openTool(tester, ToolId.gst);
    expect(result(tester, 'Total'), '1,180.00');
    await tester.tap(find.byKey(const Key('pick_gst.rate_5')));
    await tester.pumpAndSettle();
    expect(result(tester, 'Total'), '1,050.00');
    await tester.tap(find.text('Remove GST'));
    await tester.pumpAndSettle();
    await type(tester, 'gst.amount', '1,050');
    expect(result(tester, 'Amount before GST'), '1,000.00');
    expect(result(tester, 'CGST'), '25.00');
  });

  testWidgets('discount with and without the extra discount', (tester) async {
    await openTool(tester, ToolId.discount);
    expect(result(tester, 'You pay'), '1,600.00');
    await type(tester, 'discount.extra', '10');
    expect(result(tester, 'You pay'), '1,440.00');
    expect(result(tester, 'You save'), '560.00');
  });

  testWidgets('tip split, and invalid people count shows a dash', (
    tester,
  ) async {
    await openTool(tester, ToolId.tip);
    expect(result(tester, 'Each person pays'), '673.75');
    await type(tester, 'tip.people', '0');
    expect(result(tester, 'Each person pays'), '—');
    await type(tester, 'tip.people', '2.5');
    expect(result(tester, 'Each person pays'), '—');
  });

  testWidgets('SIP, FD, RD and interest defaults (golden)', (tester) async {
    await openTool(tester, ToolId.sip);
    expect(result(tester, 'Total value'), '1,161,695.38');
    final router = GoRouter.of(tester.element(find.byType(Scaffold).last))
      ..go('/tools/fd');
    await tester.pumpAndSettle();
    expect(result(tester, 'Total value'), '107,185.90');
    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    expect(result(tester, 'Total value'), '107,229.01');
    await type(tester, 'fd.months', '6');
    expect(result(tester, 'Invested'), '100,000.00');

    router.go('/tools/rd');
    await tester.pumpAndSettle();
    expect(result(tester, 'Total value'), '12,462.13');

    router.go('/tools/interest');
    await tester.pumpAndSettle();
    expect(result(tester, 'Interest earned'), '2,000.00');
    await tester.tap(find.text('Compound'));
    await tester.pumpAndSettle();
    expect(result(tester, 'Interest earned'), '2,100.00');
  });

  testWidgets('age via the date picker', (tester) async {
    await openTool(tester, ToolId.age);
    expect(result(tester, 'Years'), '—');
    await tester.tap(find.byKey(const Key('age_birth')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '08/15/1990');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result(tester, 'Years'), '36');
    expect(result(tester, 'Months'), '3');
    expect(result(tester, 'Days'), '14');
    expect(result(tester, 'Days to next birthday'), '259');
  });

  testWidgets('dates: difference and add days', (tester) async {
    await openTool(tester, ToolId.dates);
    expect(result(tester, 'Days between'), '30');
    expect(result(tester, 'Weeks'), '4 + 2');
    await tester.scrollUntilVisible(
      find.byKey(const Key('field_dates.add')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('tool_body')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(result(tester, 'Result date'), 'Tue, Mar 9, 2027');
    await type(tester, 'dates.add', '-29');
    expect(result(tester, 'Result date'), 'Sat, Oct 31, 2026');
    await type(tester, 'dates.add', 'x');
    expect(result(tester, 'Result date'), '—');
  });

  testWidgets('BMI and % change', (tester) async {
    await openTool(tester, ToolId.bmi);
    expect(result(tester, 'BMI'), '22.86');
    expect(find.text('Normal'), findsWidgets);
    await type(tester, 'bmi.weight', '0');
    expect(result(tester, 'BMI'), '—');

    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .go('/tools/percent');
    await tester.pumpAndSettle();
    expect(result(tester, 'Change'), '+25.00 %');
    await type(tester, 'pct.new', '60');
    expect(result(tester, 'Change'), '−25.00 %');
    expect(result(tester, 'Difference'), '−20');
    await type(tester, 'pct.old', '0');
    expect(result(tester, 'Change'), '—');
  });

  testWidgets('inputs are remembered; unknown tools go to the list', (
    tester,
  ) async {
    final store = InMemoryKeyValueStore();
    await openTool(tester, ToolId.tip, store: store);
    await type(tester, 'tip.bill', '1000');
    await openTool(tester, ToolId.tip, store: store);
    expect(result(tester, 'Each person pays'), '275.00');

    GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/tools/nope');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tools_list')), findsOneWidget);
  });

  testWidgets('corrupt saved inputs are ignored', (tester) async {
    await openTool(
      tester,
      ToolId.gst,
      store: InMemoryKeyValueStore({'tools.inputs': '{bad'}),
    );
    expect(result(tester, 'Total'), '1,180.00');
  });

  for (final size in const [Size(320, 568), Size(860, 400)]) {
    testWidgets('EMI fits on $size', (tester) async {
      await openTool(tester, ToolId.emi, size: size);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Hindi labels', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('hi')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab_tools')));
    await tester.pumpAndSettle();
    expect(find.text('लोन EMI'), findsOneWidget);
    expect(find.text('टूल्स'), findsWidgets);
  });
}

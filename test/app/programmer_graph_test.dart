import 'package:calculator/features/tools/presentation/graph_page.dart';
import 'package:calculator/features/tools/presentation/tools_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'tools_page_test.dart' show openTool, type;

Future<void> press(WidgetTester tester, String keys) async {
  for (final k in keys.split(' ')) {
    await tester.tap(find.byKey(ValueKey('prog_$k')));
    await tester.pump();
  }
}

String radixText(WidgetTester tester, String radix) =>
    tester.widget<Text>(find.byKey(Key('radix_value_$radix'))).data!;

void main() {
  group('programmer', () {
    testWidgets('shows every base at once', (tester) async {
      await openTool(tester, ToolId.programmer);
      await press(tester, '2 5 5');
      expect(radixText(tester, 'dec'), '255');
      expect(radixText(tester, 'hex'), 'FF');
      expect(radixText(tester, 'oct'), '377');
      expect(radixText(tester, 'bin'), '1111 1111');
    });

    testWidgets('bitwise with a pending-operation line', (tester) async {
      await openTool(tester, ToolId.programmer);
      await press(tester, '1 2 AND');
      expect(find.text('12 AND'), findsOneWidget);
      await press(tester, '1 0 =');
      expect(radixText(tester, 'dec'), '8');
      await press(tester, 'NOT');
      expect(radixText(tester, 'dec'), '−9');
      expect(radixText(tester, 'hex'), 'FF FF FF F7');
    });

    testWidgets('hex input: letters enabled only in HEX', (tester) async {
      await openTool(tester, ToolId.programmer);
      await tester.tap(
        find.byKey(const ValueKey('prog_F')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(radixText(tester, 'dec'), '0', reason: 'F is disabled in DEC');
      await tester.tap(find.byKey(const Key('radix_hex')));
      await tester.pump();
      await press(tester, 'F F ⌫ A');
      expect(radixText(tester, 'dec'), '250');
    });

    testWidgets('word size, signed toggle and divide by zero', (tester) async {
      await openTool(tester, ToolId.programmer);
      await press(tester, '3 0 0');
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('word_size')),
          matching: find.text('8'),
        ),
      );
      await tester.pumpAndSettle();
      expect(radixText(tester, 'dec'), '44');
      await press(tester, '±');
      expect(radixText(tester, 'dec'), '−44');
      await tester.tap(find.byKey(const Key('signed')));
      await tester.pumpAndSettle();
      expect(radixText(tester, 'dec'), '212');
      await press(tester, 'AC 5 ÷ 0 =');
      expect(find.text("Can't divide by zero"), findsOneWidget);
      await press(
        tester,
        '7 MOD 4 = << 2 = >> 1 = XOR 1 = OR 8 = × 2 = − 1 = + 1 =',
      );
      expect(radixText(tester, 'dec'), '30');
    });

    testWidgets('fits on a small phone', (tester) async {
      await openTool(tester, ToolId.programmer, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
    });
  });

  group('graph', () {
    testWidgets('plots, flags invalid input, traces, pans, zooms, resets', (
      tester,
    ) async {
      await openTool(tester, ToolId.graph);
      expect(find.byKey(const Key('graph_canvas')), findsOneWidget);
      expect(find.text('Invalid expression'), findsNothing);

      await type(tester, 'graph.f3', '1/x +');
      expect(find.text('Invalid expression'), findsOneWidget);
      await type(tester, 'graph.f3', 'tan(x)');
      expect(find.text('Invalid expression'), findsNothing);

      final canvas = find.byKey(const Key('graph_canvas'));
      final gesture = await tester.startGesture(tester.getCenter(canvas));
      await tester.pump(const Duration(milliseconds: 600)); // long press
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(find.byKey(const Key('trace_label')), findsOneWidget);
      expect(find.textContaining('x = '), findsOneWidget);
      await gesture.up();
      await tester.pump();

      await tester.drag(canvas, const Offset(-80, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trace_label')), findsNothing);

      // Pinch to zoom.
      final center = tester.getCenter(canvas);
      final a = await tester.startGesture(center - const Offset(20, 0));
      final b = await tester.startGesture(center + const Offset(20, 0));
      await tester.pump();
      await a.moveBy(const Offset(-40, 0));
      await b.moveBy(const Offset(40, 0));
      await tester.pump();
      await a.up();
      await b.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('graph_reset')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('graph_unit')));
      await tester.pumpAndSettle();
      expect(find.text('DEG'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final size in const [Size(320, 568), Size(860, 400)]) {
      testWidgets('graph fits on $size', (tester) async {
        await openTool(tester, ToolId.graph, size: size);
        expect(tester.takeException(), isNull);
      });
    }

    test('axis number format', () {
      expect(formatAxis(0), '0');
      expect(formatAxis(2.5), '2.5');
      expect(formatAxis(-3), '−3');
      expect(formatAxis(123456789), '1.235E8');
      expect(formatAxis(0.00001), '1.000E-5');
      expect(formatAxis(1 / 3), '0.333333');
    });
  });
}

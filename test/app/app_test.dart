import 'package:calculator/app/flavor.dart';
import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/calculator/presentation/widgets/keypad.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  testWidgets('boots to the calculator showing 0', (tester) async {
    await pumpApp(tester);
    expect(displayText(tester), '0');
  });

  testWidgets('app title is "Calculator"', (tester) async {
    await pumpApp(tester, flavor: Flavor.prod);
    expect(tester.widget<Title>(find.byType(Title)).title, 'Calculator');
  });

  testWidgets('shows no login, vault, PIN, permission or paywall UI', (
    tester,
  ) async {
    await pumpApp(tester, flavor: Flavor.prod);
    await tester.tap(find.byKey(const Key('toggle_scientific')));
    await tester.pumpAndSettle();
    for (final word in [
      'Login',
      'Sign in',
      'Vault',
      'Permission',
      'PIN',
      'Premium',
      'Subscribe',
    ]) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('typing a calculation with live preview and result', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapKeys(tester, [
      CalcKey.d1,
      CalcKey.d2,
      CalcKey.d0,
      CalcKey.d0,
      CalcKey.plus,
      CalcKey.d3,
      CalcKey.d4,
    ]);
    expect(expressionText(tester), '1,200+34');
    expect(displayText(tester), '1,234');
    await tapKeys(tester, [CalcKey.equals]);
    expect(displayText(tester), '1,234');
    expect(expressionText(tester), '1,200+34');
  });

  testWidgets('Indian number format', (tester) async {
    await pumpApp(
      tester,
      store: InMemoryKeyValueStore({'settings.numberFormat': 'indian'}),
    );
    await tapKeys(tester, [
      CalcKey.d1,
      CalcKey.d0,
      CalcKey.d0,
      CalcKey.d0,
      CalcKey.d0,
      CalcKey.d0,
      CalcKey.times,
      CalcKey.d1,
      CalcKey.d0,
      CalcKey.equals,
    ]);
    expect(displayText(tester), '10,00,000');
  });

  testWidgets('errors are shown in words', (tester) async {
    await pumpApp(tester);
    await tapKeys(tester, [CalcKey.d1, CalcKey.divide, CalcKey.d0]);
    await tapKeys(tester, [CalcKey.equals]);
    expect(displayText(tester), "Can't divide by zero");
  });

  testWidgets('clear key reads C while typing a number, else AC', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('AC'), findsOneWidget);
    await tapKeys(tester, [CalcKey.d5]);
    expect(find.text('C'), findsOneWidget);
    await tapKeys(tester, [CalcKey.clear]);
    expect(find.text('AC'), findsOneWidget);
  });

  testWidgets('backspace button and long-press clear', (tester) async {
    final c = await pumpApp(tester);
    await tapKeys(tester, [CalcKey.d1, CalcKey.d2, CalcKey.plus, CalcKey.d3]);
    await tester.tap(find.byKey(const Key('key_backspace')));
    await tester.pump();
    expect(c.read(calculatorProvider).tokens, ['12', '+']);
    await tester.longPress(find.byKey(const Key('key_backspace')));
    await tester.pump();
    expect(c.read(calculatorProvider).tokens, isEmpty);
  });

  testWidgets('scientific panel toggles in portrait', (tester) async {
    await pumpApp(tester);
    expect(find.byKey(const ValueKey('key_sin')), findsNothing);
    await tester.tap(find.byKey(const Key('toggle_scientific')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('key_sin')), findsOneWidget);
    await tapKeys(tester, [CalcKey.second]);
    expect(find.text('sin⁻¹'), findsOneWidget);
    await tapKeys(tester, [CalcKey.hyperbolic]);
    expect(find.text('sinh⁻¹'), findsOneWidget);
    await tapKeys(tester, [CalcKey.angle]);
    expect(find.text('RAD'), findsWidgets);
  });

  testWidgets('landscape always shows the scientific keys', (tester) async {
    await pumpApp(tester, size: const Size(860, 400));
    expect(find.byKey(const ValueKey('key_sin')), findsOneWidget);
    expect(find.byKey(const Key('toggle_scientific')), findsNothing);
  });

  for (final size in const [
    Size(320, 568), // iPhone SE (1st gen)
    Size(360, 640),
    Size(412, 915),
    Size(568, 320),
    Size(1024, 768),
  ]) {
    testWidgets('fits on $size with scientific keys and a long result', (
      tester,
    ) async {
      await pumpApp(tester, size: size);
      final toggle = find.byKey(const Key('toggle_scientific'));
      if (toggle.evaluate().isNotEmpty) {
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
      await tapKeys(tester, [
        for (var i = 0; i < 12; i++) CalcKey.d9,
        CalcKey.times,
        for (var i = 0; i < 12; i++) CalcKey.d9,
        CalcKey.equals,
      ]);
      expect(tester.takeException(), isNull);
      expect(displayText(tester), contains('E'));
    });
  }

  testWidgets('large text setting does not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, size: const Size(360, 640));
    await tester.tap(find.byKey(const Key('toggle_scientific')));
    await tester.pumpAndSettle();
    await tapKeys(tester, [CalcKey.d1, CalcKey.plus, CalcKey.d2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('memory indicator', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('toggle_scientific')));
    await tester.pumpAndSettle();
    await tapKeys(tester, [CalcKey.d9, CalcKey.memoryAdd]);
    expect(find.byKey(const Key('memory_indicator')), findsOneWidget);
  });

  group('history screen', () {
    testWidgets('reuse, delete with undo, clear all', (tester) async {
      final c = await pumpApp(tester);
      await tapKeys(tester, [CalcKey.d2, CalcKey.plus, CalcKey.d2]);
      await tapKeys(tester, [CalcKey.equals]);
      await tapKeys(tester, [CalcKey.d3, CalcKey.times, CalcKey.d3]);
      await tapKeys(tester, [CalcKey.equals]);

      await tester.tap(find.byKey(const Key('open_history')));
      await tester.pumpAndSettle();
      expect(find.text('= 9'), findsOneWidget);
      expect(find.text('= 4'), findsOneWidget);

      // Swipe to delete, then undo.
      await tester.drag(find.text('= 9'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('= 9'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(c.read(historyProvider), hasLength(2));

      // Tap reuses the expression.
      await tester.tap(find.text('= 4'));
      await tester.pumpAndSettle();
      expect(c.read(calculatorProvider).tokens, ['2', '+', '2']);

      // Clear all.
      await tester.tap(find.byKey(const Key('open_history')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('clear_history')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_clear_history')));
      await tester.pumpAndSettle();
      expect(find.text('No calculations yet'), findsOneWidget);
    });

    testWidgets('clear can be cancelled; long-press copies', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      await pumpApp(tester);
      await tapKeys(tester, [CalcKey.d8, CalcKey.divide, CalcKey.d2]);
      await tapKeys(tester, [CalcKey.equals]);
      await tester.tap(find.byKey(const Key('open_history')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('clear_history')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('= 4'), findsOneWidget);
      await tester.longPress(find.text('= 4'));
      await tester.pumpAndSettle();
      expect(copied, ['4']);
    });
  });

  group('copy and paste', () {
    late List<String> copied;
    String? clipboard;

    setUp(() {
      copied = [];
      clipboard = null;
    });

    Future<void> mockClipboard(WidgetTester tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          if (call.method == 'Clipboard.getData') {
            return clipboard == null ? null : {'text': clipboard};
          }
          return null;
        },
      );
    }

    testWidgets('copy the result', (tester) async {
      await pumpApp(tester);
      await mockClipboard(tester);
      await tapKeys(tester, [
        CalcKey.d1,
        CalcKey.d0,
        CalcKey.d0,
        CalcKey.d0,
        CalcKey.times,
        CalcKey.d3,
        CalcKey.equals,
      ]);
      await tester.longPress(find.byKey(const Key('calculator_display')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copied, ['3000']);
      expect(find.text('Copied'), findsOneWidget);
    });

    testWidgets('paste a valid and an invalid expression', (tester) async {
      final c = await pumpApp(tester);
      await mockClipboard(tester);
      clipboard = '12 x 3';
      await tester.longPress(find.byKey(const Key('calculator_display')));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsNothing, reason: 'nothing to copy yet');
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(c.read(calculatorProvider).tokens, ['12', '×', '3']);
      expect(displayText(tester), '36');

      clipboard = 'hello';
      await tester.longPress(find.byKey(const Key('calculator_display')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(
        find.text("The clipboard doesn't contain a calculation"),
        findsOneWidget,
      );
    });
  });

  testWidgets('settings screen changes theme, format and haptics', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('more_menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('format_indian')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('haptics_switch')));
    await tester.pumpAndSettle();

    final s = c.read(settingsProvider);
    expect(s.themeMode, ThemeMode.dark);
    expect(s.haptics, isFalse);
    expect(s.numberFormat.name, 'indian');
    expect(find.textContaining('Vault'), findsNothing);
  });

  testWidgets('keys are announced by screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, size: const Size(860, 400));
    for (final label in [
      'Equals',
      'Divide',
      'Square root',
      'Sine',
      'Memory add',
      'Backspace',
      'All clear',
      'Angle unit: Degrees. Double tap to switch.',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    await tapKeys(tester, [CalcKey.second, CalcKey.hyperbolic]);
    expect(find.bySemanticsLabel('Inverse Hyperbolic Sine'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('every key has a label in every mode', (tester) async {
    await pumpApp(tester);
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    for (final second in [false, true]) {
      for (final hyp in [false, true]) {
        for (final unit in AngleUnit.values) {
          final s = CalculatorState(second: second, hyperbolic: hyp);
          for (final k in CalcKey.values) {
            final face = keyFace(k, s, unit, l);
            expect(face.label, isNotEmpty, reason: k.name);
            expect(face.semantics, isNotEmpty, reason: k.name);
          }
        }
      }
    }
  });

  testWidgets('Hindi locale shows Hindi labels', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('hi')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester);
    await tapKeys(tester, [CalcKey.d1, CalcKey.divide, CalcKey.d0]);
    await tapKeys(tester, [CalcKey.equals]);
    expect(displayText(tester), 'शून्य से भाग नहीं दे सकते');
  });
}

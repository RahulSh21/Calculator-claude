import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Future<void> openConverter(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('tab_converter')));
  await tester.pumpAndSettle();
}

Future<void> chooseCategory(WidgetTester tester, String id) async {
  final chip = find.byKey(Key('category_$id'));
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

String resultText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('converter_result'))).data!;

/// Fresh rates (timestamped now) so nothing is considered stale.
String freshRates() => sampleRatesJson.replaceFirst(
  '1795824001',
  '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
);

void main() {
  testWidgets('tabs switch and keep the calculator state', (tester) async {
    final c = await pumpApp(tester);
    await tapKeys(tester, [CalcKey.d7]);
    await openConverter(tester);
    expect(find.byKey(const Key('category_chips')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab_calculator')));
    await tester.pumpAndSettle();
    expect(c.read(calculatorProvider).tokens, ['7']);
  });

  testWidgets('length: type, convert as you type, all units', (tester) async {
    await pumpApp(tester);
    await openConverter(tester);
    await chooseCategory(tester, 'length');
    expect(resultText(tester), '0.621371192237334');

    await tester.enterText(find.byKey(const Key('converter_input')), '42.195');
    await tester.pump();
    expect(resultText(tester), '26.2187574564543');
    expect(find.text('42,195'), findsOneWidget, reason: 'metres row');
  });

  testWidgets('empty input shows a dash, never an error', (tester) async {
    await pumpApp(tester);
    await openConverter(tester);
    await chooseCategory(tester, 'temperature');
    await tester.enterText(find.byKey(const Key('converter_input')), '-');
    await tester.pump();
    expect(resultText(tester), '—');
    await tester.enterText(find.byKey(const Key('converter_input')), '-40');
    await tester.pump();
    expect(resultText(tester), '−40');
  });

  testWidgets('pick units with search, swap, tap a row', (tester) async {
    final c = await pumpApp(tester);
    await openConverter(tester);
    await chooseCategory(tester, 'weight');

    await tester.tap(find.byKey(const Key('to_unit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('unit_search')), 'tola');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick_g')), findsNothing);
    await tester.tap(find.byKey(const Key('pick_tola')));
    await tester.pumpAndSettle();
    expect(resultText(tester), '85.7353241830079');

    await tester.tap(find.byKey(const Key('from_unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick_g')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('converter_input')),
      '11.6638038',
    );
    await tester.pump();
    expect(resultText(tester), '1');

    await tester.tap(find.byKey(const Key('swap_units')));
    await tester.pumpAndSettle();
    expect(c.read(converterProvider).input, '1');
    expect(resultText(tester), '11.6638038');

    await tester.scrollUntilVisible(
      find.byKey(const Key('row_kg')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('converter_list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('row_kg')));
    await tester.pumpAndSettle();
    expect(c.read(converterProvider).pairs['weight'], ('tola', 'kg'));
  });

  testWidgets('favourites appear as chips and reopen the pair', (tester) async {
    final c = await pumpApp(tester);
    await openConverter(tester);
    await chooseCategory(tester, 'temperature');
    await tester.tap(find.byKey(const Key('toggle_favourite')));
    await tester.pumpAndSettle();
    expect(find.text('°C → °F'), findsOneWidget);

    await chooseCategory(tester, 'length');
    await tester.tap(find.text('°C → °F'));
    await tester.pumpAndSettle();
    expect(c.read(converterProvider).categoryId, 'temperature');
  });

  testWidgets('long-press the result to copy it', (tester) async {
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
    await openConverter(tester);
    await chooseCategory(tester, 'data');
    await tester.longPress(find.byKey(const Key('converter_result')));
    await tester.pumpAndSettle();
    expect(copied, ['1000']);
  });

  group('currency', () {
    testWidgets('offline with no saved rates: explains and retries', (
      tester,
    ) async {
      var online = false;
      await pumpApp(
        tester,
        client: MockClient(
          (_) async => online
              ? http.Response(freshRates(), 200)
              : http.Response('down', 503),
        ),
      );
      await openConverter(tester);
      expect(find.byKey(const Key('rates_missing')), findsOneWidget);
      expect(
        find.text('Connect to the internet once to download exchange rates.'),
        findsOneWidget,
      );

      online = true;
      await tester.tap(find.byKey(const Key('retry_rates')));
      await tester.pumpAndSettle();
      expect(resultText(tester), '83.5', reason: '1 USD → INR by default');
      expect(find.textContaining('Rates updated'), findsOneWidget);
      expect(find.text('Rates by ExchangeRate-API'), findsOneWidget);
    });

    testWidgets('downloads automatically when the tab opens', (tester) async {
      await pumpApp(tester, client: ratesClient(freshRates()));
      await openConverter(tester);
      await tester.enterText(find.byKey(const Key('converter_input')), '100');
      await tester.pump();
      expect(resultText(tester), '8,350');
    });

    testWidgets('a failed refresh keeps old rates and says offline', (
      tester,
    ) async {
      final store = InMemoryKeyValueStore();
      // First run online to cache rates.
      await pumpApp(tester, store: store, client: ratesClient(freshRates()));
      await openConverter(tester);
      // Next run offline.
      await pumpApp(tester, store: store);
      await openConverter(tester);
      await tester.tap(find.byKey(const Key('refresh_rates')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Offline — rates from'), findsOneWidget);
      expect(resultText(tester), '83.5');
    });
  });

  for (final size in const [Size(320, 568), Size(860, 400)]) {
    testWidgets('converter fits on $size', (tester) async {
      await pumpApp(tester, size: size, client: ratesClient(freshRates()));
      await openConverter(tester);
      await chooseCategory(tester, 'pressure');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Hindi: category and unit names', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('hi')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester, client: ratesClient(freshRates()));
    await openConverter(tester);
    expect(find.text('मुद्रा'), findsOneWidget);
    expect(find.textContaining('दरें अपडेट'), findsOneWidget);
    await chooseCategory(tester, 'length');
    expect(find.text('लंबाई'), findsOneWidget);
  });
}

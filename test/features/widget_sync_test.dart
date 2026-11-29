import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/widget/home_widget_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

class RecordingSync implements HomeWidgetSync {
  final List<(String, String)> published = [];

  @override
  Future<void> publish({
    required String expression,
    required String result,
  }) async => published.add((expression, result));
}

ProviderContainer container(RecordingSync sync) {
  final c = ProviderContainer(
    overrides: [
      ...testOverrides(),
      homeWidgetSyncProvider.overrideWithValue(sync),
    ],
  );
  addTearDown(c.dispose);
  c.listen(homeWidgetPublisherProvider, (_, _) {});
  return c;
}

void main() {
  test('blank calculator when there is no history', () {
    const fmt = NumberFormatter(NumberFormatStyle.international);
    expect(widgetTextFor(const [], fmt), (expression: '', result: '0'));
  });

  test('shows the newest calculation, formatted', () {
    const fmt = NumberFormatter(NumberFormatStyle.indian);
    final text = widgetTextFor([
      HistoryEntry(
        tokens: const ['100000', '×', '3'],
        result: Value.fromInt(300000),
        at: DateTime(2026),
      ),
    ], fmt);
    expect(text, (expression: '1,00,000×3', result: '3,00,000'));
  });

  test('publishes after each calculation, on clear and on format change', () {
    final sync = RecordingSync();
    final c = container(sync);
    c.read(calculatorProvider.notifier)
      ..press(CalcKey.d1)
      ..press(CalcKey.d2)
      ..press(CalcKey.times)
      ..press(CalcKey.d5)
      ..press(CalcKey.equals);
    expect(sync.published.last, ('12×5', '60'));

    c.read(historyProvider.notifier).clear();
    expect(sync.published.last, ('', '0'));

    c.read(calculatorProvider.notifier)
      ..press(CalcKey.d9)
      ..press(CalcKey.d9)
      ..press(CalcKey.d9)
      ..press(CalcKey.d9)
      ..press(CalcKey.d9)
      ..press(CalcKey.times)
      ..press(CalcKey.d2)
      ..press(CalcKey.equals);
    c.read(settingsProvider.notifier).setNumberFormat(NumberFormatStyle.indian);
    expect(sync.published.last, ('99,999×2', '1,99,998'));
  });

  test('the platform sync tolerates a missing plugin', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PlatformHomeWidgetSync().publish(expression: '1+1', result: '2');
  });
}

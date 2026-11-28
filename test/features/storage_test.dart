import 'dart:convert';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/data/history_repository.dart';
import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/data/settings_repository.dart';
import 'package:calculator/features/settings/domain/calculator_settings.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

HistoryEntry _entry(int n) => HistoryEntry(
  tokens: ['$n'],
  result: Value.fromInt(n),
  at: DateTime.fromMillisecondsSinceEpoch(n * 1000),
);

void main() {
  group('settings', () {
    test('defaults, then round trip', () async {
      final store = InMemoryKeyValueStore();
      final repo = SettingsRepository(
        store,
        defaultNumberFormat: NumberFormatStyle.indian,
      );
      expect(
        repo.load(),
        const CalculatorSettings(numberFormat: NumberFormatStyle.indian),
      );
      const custom = CalculatorSettings(
        themeMode: ThemeMode.dark,
        haptics: false,
        angleUnit: AngleUnit.radians,
      );
      await repo.save(custom);
      expect(repo.load(), custom);
      expect(repo.load().hashCode, custom.hashCode);
    });

    test('garbage values fall back to defaults', () {
      final store = InMemoryKeyValueStore({'settings.theme': 'purple'});
      final repo = SettingsRepository(
        store,
        defaultNumberFormat: NumberFormatStyle.international,
      );
      expect(repo.load().themeMode, ThemeMode.system);
    });

    test('Indian grouping by default on devices in India', () {
      final c = ProviderContainer(
        overrides: [
          ...testOverrides(),
          deviceRegionProvider.overrideWithValue('IN'),
        ],
      );
      addTearDown(c.dispose);
      expect(c.read(settingsProvider).numberFormat, NumberFormatStyle.indian);
    });

    test('controller persists changes', () {
      final store = InMemoryKeyValueStore();
      testContainer(store: store).read(settingsProvider.notifier)
        ..setThemeMode(ThemeMode.light)
        ..setNumberFormat(NumberFormatStyle.indian)
        ..setHaptics(enabled: false)
        ..toggleAngleUnit();
      final reloaded = testContainer(store: store).read(settingsProvider);
      expect(reloaded.themeMode, ThemeMode.light);
      expect(reloaded.numberFormat, NumberFormatStyle.indian);
      expect(reloaded.haptics, isFalse);
      expect(reloaded.angleUnit, AngleUnit.radians);
    });
  });

  group('history', () {
    test('keeps the newest 100 and survives a restart', () {
      final store = InMemoryKeyValueStore();
      final c = testContainer(store: store);
      for (var i = 0; i < 105; i++) {
        c.read(historyProvider.notifier).add(_entry(i));
      }
      final reloaded = testContainer(store: store).read(historyProvider);
      expect(reloaded, hasLength(HistoryRepository.maxEntries));
      expect(reloaded.first.tokens, ['104']);
    });

    test('remove, undo and clear', () {
      final store = InMemoryKeyValueStore();
      final c = testContainer(store: store);
      final h = c.read(historyProvider.notifier)
        ..add(_entry(1))
        ..add(_entry(2));
      final second = c.read(historyProvider).first;
      h.remove(second);
      expect(c.read(historyProvider), hasLength(1));
      h.insert(0, second);
      expect(c.read(historyProvider).first, second);
      h.clear();
      expect(c.read(historyProvider), isEmpty);
      expect(store.values, isNot(contains('calc.history')));
    });

    test('corrupt storage never crashes', () {
      for (final raw in [
        'not json',
        '{"a":1}',
        jsonEncode([
          {'t': 'x'},
          42,
          {
            't': ['1'],
            'r': '§bad',
            'at': 0,
          },
          {
            't': ['2'],
            'r': '§2/1',
            'at': 0,
          },
        ]),
      ]) {
        final repo = HistoryRepository(
          InMemoryKeyValueStore({'calc.history': raw}),
        );
        expect(repo.load().length, lessThanOrEqualTo(1));
      }
    });

    test('approximate results round trip', () {
      final e = HistoryEntry(
        tokens: const ['π'],
        result: Value.approx(Value.fromInt(3).r),
        at: DateTime(2026),
      );
      final back = HistoryEntry.fromJson(jsonDecode(jsonEncode(e.toJson())))!;
      expect(back.result.exact, isFalse);
      expect(back.tokens, ['π']);
    });
  });
}

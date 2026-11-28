import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/settings/data/settings_repository.dart';
import 'package:calculator/features/settings/domain/calculator_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Device region, e.g. `IN`. Overridden in `bootstrap`.
final deviceRegionProvider = Provider<String?>((ref) => null);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(
    ref.watch(keyValueStoreProvider),
    defaultNumberFormat: ref.watch(deviceRegionProvider) == 'IN'
        ? NumberFormatStyle.indian
        : NumberFormatStyle.international,
  ),
);

final settingsProvider =
    NotifierProvider<SettingsController, CalculatorSettings>(
      SettingsController.new,
    );

class SettingsController extends Notifier<CalculatorSettings> {
  @override
  CalculatorSettings build() => ref.watch(settingsRepositoryProvider).load();

  void _update(CalculatorSettings next) {
    state = next;
    ref.read(settingsRepositoryProvider).save(next).ignore();
  }

  void setThemeMode(ThemeMode mode) => _update(state.copyWith(themeMode: mode));

  void setNumberFormat(NumberFormatStyle style) =>
      _update(state.copyWith(numberFormat: style));

  void setHaptics({required bool enabled}) =>
      _update(state.copyWith(haptics: enabled));

  void toggleAngleUnit() => _update(
    state.copyWith(
      angleUnit: state.angleUnit == AngleUnit.degrees
          ? AngleUnit.radians
          : AngleUnit.degrees,
    ),
  );
}

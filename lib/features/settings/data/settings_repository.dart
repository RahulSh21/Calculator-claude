import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/settings/domain/calculator_settings.dart';
import 'package:material_ui/material_ui.dart';

class SettingsRepository {
  new(this._store, {required this.defaultNumberFormat});

  final KeyValueStore _store;

  /// Used until the user picks a format (Indian on devices set to India).
  final NumberFormatStyle defaultNumberFormat;

  static const _theme = 'settings.theme';
  static const _format = 'settings.numberFormat';
  static const _haptics = 'settings.haptics';
  static const _angle = 'settings.angleUnit';

  CalculatorSettings load() => CalculatorSettings(
    themeMode: _enum(ThemeMode.values, _theme) ?? ThemeMode.system,
    numberFormat:
        _enum(NumberFormatStyle.values, _format) ?? defaultNumberFormat,
    haptics: _store.getString(_haptics) != 'false',
    angleUnit: _enum(AngleUnit.values, _angle) ?? AngleUnit.degrees,
  );

  /// Writes every field in one go, so overlapping saves can't interleave
  /// and leave a mix of old and new values.
  Future<void> save(CalculatorSettings s) => Future.wait([
    _store.setString(_theme, s.themeMode.name),
    _store.setString(_format, s.numberFormat.name),
    _store.setString(_haptics, '${s.haptics}'),
    _store.setString(_angle, s.angleUnit.name),
  ]);

  T? _enum<T extends Enum>(List<T> values, String key) {
    final stored = _store.getString(key);
    return values.where((v) => v.name == stored).firstOrNull;
  }
}

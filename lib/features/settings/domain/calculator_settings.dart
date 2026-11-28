import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:material_ui/material_ui.dart';

/// Public calculator settings (always visible, never vault-related).
@immutable
class CalculatorSettings {
  const new({
    this.themeMode = ThemeMode.system,
    this.numberFormat = NumberFormatStyle.international,
    this.haptics = true,
    this.angleUnit = AngleUnit.degrees,
  });

  final ThemeMode themeMode;
  final NumberFormatStyle numberFormat;
  final bool haptics;
  final AngleUnit angleUnit;

  CalculatorSettings copyWith({
    ThemeMode? themeMode,
    NumberFormatStyle? numberFormat,
    bool? haptics,
    AngleUnit? angleUnit,
  }) => CalculatorSettings(
    themeMode: themeMode ?? this.themeMode,
    numberFormat: numberFormat ?? this.numberFormat,
    haptics: haptics ?? this.haptics,
    angleUnit: angleUnit ?? this.angleUnit,
  );

  @override
  bool operator ==(Object other) =>
      other is CalculatorSettings &&
      other.themeMode == themeMode &&
      other.numberFormat == numberFormat &&
      other.haptics == haptics &&
      other.angleUnit == angleUnit;

  @override
  int get hashCode => Object.hash(themeMode, numberFormat, haptics, angleUnit);
}

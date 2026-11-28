import 'dart:math' as math;

import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum KeyKind { digit, operator, function, control, equals }

typedef KeyCallback = void Function(CalcKey key);

/// Label, screen-reader text and style of one key in the current state.
class KeyFace {
  const new(this.label, this.semantics, this.kind, {this.active = false});

  final String label;
  final String semantics;
  final KeyKind kind;

  /// Toggle keys (2nd, hyp) that are switched on.
  final bool active;
}

KeyFace keyFace(
  CalcKey key,
  CalculatorState s,
  AngleUnit unit,
  AppLocalizations l,
) {
  KeyFace op(String label, String sem) => KeyFace(label, sem, KeyKind.operator);
  KeyFace fn(String label, String sem) => KeyFace(label, sem, KeyKind.function);
  String trig(String label, String name) {
    final base = s.hyperbolic ? '${label}h' : label;
    return s.second ? '$base⁻¹' : base;
  }

  String trigSem(String name) {
    final base = s.hyperbolic ? l.keyHyperbolicOf(name) : name;
    return s.second ? l.keyInverse(base) : base;
  }

  final digit = key.index <= CalcKey.d9.index ? key.index : null;
  if (digit != null) return KeyFace('$digit', '$digit', KeyKind.digit);
  return switch (key) {
    CalcKey.decimal => KeyFace('.', l.keyDecimal, KeyKind.digit),
    CalcKey.sign => KeyFace('±', l.keySign, KeyKind.digit),
    CalcKey.equals => KeyFace('=', l.keyEquals, KeyKind.equals),
    CalcKey.plus => op('+', l.keyPlus),
    CalcKey.minus => op('−', l.keyMinus),
    CalcKey.times => op('×', l.keyTimes),
    CalcKey.divide => op('÷', l.keyDivide),
    CalcKey.percent => KeyFace('%', l.keyPercent, KeyKind.control),
    CalcKey.parens => KeyFace('( )', l.keyParens, KeyKind.control),
    CalcKey.clear =>
      s.clearsAll
          ? KeyFace('AC', l.keyAllClear, KeyKind.control)
          : KeyFace('C', l.keyClear, KeyKind.control),
    CalcKey.backspace => KeyFace('⌫', l.keyBackspace, KeyKind.control),
    CalcKey.second => KeyFace(
      '2nd',
      l.keySecond,
      KeyKind.function,
      active: s.second,
    ),
    CalcKey.hyperbolic => KeyFace(
      'hyp',
      l.keyHyperbolic,
      KeyKind.function,
      active: s.hyperbolic,
    ),
    CalcKey.angle => fn(
      unit == AngleUnit.degrees ? 'DEG' : 'RAD',
      l.keyAngleUnit(unit == AngleUnit.degrees ? l.degrees : l.radians),
    ),
    CalcKey.sin => fn(trig('sin', l.keySin), trigSem(l.keySin)),
    CalcKey.cos => fn(trig('cos', l.keyCos), trigSem(l.keyCos)),
    CalcKey.tan => fn(trig('tan', l.keyTan), trigSem(l.keyTan)),
    CalcKey.ln => s.second ? fn('eˣ', l.keyExp) : fn('ln', l.keyLn),
    CalcKey.log => s.second ? fn('10ˣ', l.keyPow10) : fn('log', l.keyLog),
    CalcKey.sqrt => s.second ? fn('∛x', l.keyCbrt) : fn('√x', l.keySqrt),
    CalcKey.square => s.second ? fn('x³', l.keyCube) : fn('x²', l.keySquare),
    CalcKey.power => fn('xʸ', l.keyPower),
    CalcKey.root => fn('ʸ√x', l.keyRoot),
    CalcKey.factorial => fn('x!', l.keyFactorial),
    CalcKey.reciprocal => fn('1/x', l.keyReciprocal),
    CalcKey.abs => fn('|x|', l.keyAbs),
    CalcKey.pi => fn('π', l.keyPi),
    CalcKey.e => fn('e', l.keyE),
    CalcKey.exponent => fn('EXP', l.keyExponent),
    CalcKey.open => fn('(', l.keyOpen),
    CalcKey.close => fn(')', l.keyClose),
    CalcKey.memoryClear => fn('MC', l.keyMemoryClear),
    CalcKey.memoryRecall => fn('MR', l.keyMemoryRecall),
    CalcKey.memoryAdd => fn('M+', l.keyMemoryAdd),
    CalcKey.memorySubtract => fn('M−', l.keyMemorySubtract),
    _ => throw ArgumentError.value(key, 'key'),
  };
}

const List<List<CalcKey>> basicRows = [
  [CalcKey.clear, CalcKey.parens, CalcKey.percent, CalcKey.divide],
  [CalcKey.d7, CalcKey.d8, CalcKey.d9, CalcKey.times],
  [CalcKey.d4, CalcKey.d5, CalcKey.d6, CalcKey.minus],
  [CalcKey.d1, CalcKey.d2, CalcKey.d3, CalcKey.plus],
  [CalcKey.sign, CalcKey.d0, CalcKey.decimal, CalcKey.equals],
];

const List<List<CalcKey>> scientificRows = [
  [CalcKey.second, CalcKey.angle, CalcKey.sin, CalcKey.cos, CalcKey.tan],
  [CalcKey.hyperbolic, CalcKey.ln, CalcKey.log, CalcKey.power, CalcKey.root],
  [
    CalcKey.sqrt,
    CalcKey.square,
    CalcKey.factorial,
    CalcKey.reciprocal,
    CalcKey.abs,
  ],
  [CalcKey.pi, CalcKey.e, CalcKey.exponent, CalcKey.open, CalcKey.close],
  [
    CalcKey.memoryClear,
    CalcKey.memoryRecall,
    CalcKey.memoryAdd,
    CalcKey.memorySubtract,
  ],
];

/// A grid of calculator keys that fills its space.
class KeyGrid extends ConsumerWidget {
  const new({
    required this.rows,
    required this.onKey,
    required this.onLongKey,
    super.key,
  });

  final List<List<CalcKey>> rows;
  final KeyCallback onKey;
  final KeyCallback onLongKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(calculatorProvider);
    final unit = ref.watch(settingsProvider.select((x) => x.angleUnit));
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        for (final row in rows)
          Expanded(
            child: Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: CalcButton(
                      key: ValueKey('key_${k.name}'),
                      face: keyFace(k, s, unit, l),
                      onTap: () => onKey(k),
                      onLongPress: () => onLongKey(k),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class CalcButton extends StatelessWidget {
  const new({
    required this.face,
    required this.onTap,
    this.onLongPress,
    super.key,
  });

  final KeyFace face;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final (bg, fg) = switch (face.kind) {
      _ when face.active => (c.primary, c.onPrimary),
      KeyKind.digit => (c.surfaceContainerHighest, c.onSurface),
      KeyKind.operator => (c.secondaryContainer, c.onSecondaryContainer),
      KeyKind.control => (c.tertiaryContainer, c.onTertiaryContainer),
      KeyKind.function => (c.surfaceContainer, c.onSurfaceVariant),
      KeyKind.equals => (c.primary, c.onPrimary),
    };
    final small = face.kind == KeyKind.function;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, box) {
          final size = math.min(box.maxHeight, box.maxWidth);
          final fontSize = math.max(12, size * (small ? 0.3 : 0.4)).toDouble();
          return Semantics(
            button: true,
            label: face.semantics,
            selected: face.active,
            excludeSemantics: true,
            child: Material(
              color: bg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(math.min(28, size / 2)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        face.label,
                        maxLines: 1,
                        style: TextStyle(
                          color: fg,
                          fontSize: math.min(fontSize, 34),
                          fontWeight: face.kind == KeyKind.digit
                              ? FontWeight.w500
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

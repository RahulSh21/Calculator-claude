import 'package:calculator/core/lock/vault_entry.dart';
import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers.dart';

const _fmt = NumberFormatter(NumberFormatStyle.international);

extension on ProviderContainer {
  CalculatorController get calc => read(calculatorProvider.notifier);
  CalculatorState get s => read(calculatorProvider);

  void press(CalcKey key) => calc.press(key);
  void keys(List<CalcKey> keys) => keys.forEach(calc.press);

  /// Types a compact sequence: digits, `.`, `+ − × ÷`, `=`.
  void type(String sequence) {
    for (final ch in sequence.split('')) {
      calc.press(switch (ch) {
        '+' => CalcKey.plus,
        '−' || '-' => CalcKey.minus,
        '×' || '*' => CalcKey.times,
        '÷' || '/' => CalcKey.divide,
        '=' => CalcKey.equals,
        '.' => CalcKey.decimal,
        '%' => CalcKey.percent,
        _ => CalcKey.values[int.parse(ch)],
      });
    }
  }

  String get result => _fmt.plain(s.result!);
  String? get preview => s.preview == null ? null : _fmt.plain(s.preview!);
}

void main() {
  group('typing and evaluating', () {
    test('live preview and equals', () {
      final c = testContainer()..type('12+3');
      expect(c.s.tokens, ['12', '+', '3']);
      expect(c.preview, '15');
      c.type('=');
      expect(c.result, '15');
      expect(c.s.tokens, isEmpty);
      expect(c.s.evaluatedTokens, ['12', '+', '3']);
    });

    test('no preview for a lone number or an incomplete expression', () {
      final c = testContainer()..type('12');
      expect(c.s.preview, isNull);
      c.type('+');
      expect(c.s.preview, isNull);
    });

    test('0.1 + 0.2 = 0.3', () {
      final c = testContainer()..type('0.1+0.2=');
      expect(c.result, '0.3');
    });

    test('operator after a result continues from it (Ans)', () {
      final c = testContainer()..type('10÷4=');
      expect(c.result, '2.5');
      c.type('×2=');
      expect(c.result, '5');
    });

    test('digit after a result starts over', () {
      final c = testContainer()..type('2+2=7');
      expect(c.s.tokens, ['7']);
      expect(c.s.result, isNull);
    });

    test('equals twice does nothing more', () {
      final c = testContainer()..type('2+2==');
      expect(c.result, '4');
      expect(c.read(historyProvider), hasLength(1));
    });

    test('equals on empty input does nothing', () {
      final c = testContainer()..type('=');
      expect(c.s.result, isNull);
      expect(c.s.error, isNull);
    });

    test('open parentheses are closed on equals', () {
      final c = testContainer()
        ..keys([CalcKey.parens, CalcKey.d2, CalcKey.plus, CalcKey.d3])
        ..type('=');
      expect(c.result, '5');
      expect(c.s.evaluatedTokens, ['(', '2', '+', '3', ')']);
    });

    test('errors keep the expression and clear on the next key', () {
      final c = testContainer()..type('5÷0=');
      expect(c.s.error, CalcErrorKind.divisionByZero);
      expect(c.s.tokens, ['5', '÷', '0']);
      c.press(CalcKey.backspace);
      expect(c.s.error, isNull);
      expect(c.s.tokens, ['5', '÷']);
      c.type('2=');
      expect(c.result, '2.5');
    });

    test('successful results are added to history', () {
      final c = testContainer()..type('1+1=');
      final history = c.read(historyProvider);
      expect(history.single.tokens, ['1', '+', '1']);
      expect(history.single.result, Value.fromInt(2));
    });
  });

  group('clear and backspace', () {
    test('C clears the current number, then AC clears all', () {
      final c = testContainer()..type('12+34');
      expect(c.s.clearsAll, isFalse);
      c.press(CalcKey.clear);
      expect(c.s.tokens, ['12', '+']);
      expect(c.s.clearsAll, isTrue);
      c.press(CalcKey.clear);
      expect(c.s.tokens, isEmpty);
    });

    test('AC after a result resets but keeps memory', () {
      final c = testContainer()
        ..type('5')
        ..press(CalcKey.memoryAdd)
        ..type('+1=')
        ..press(CalcKey.clear);
      expect(c.s.result, isNull);
      expect(c.s.memory, Value.fromInt(5));
    });

    test('backspace after a result brings the expression back', () {
      final c = testContainer()
        ..type('7×6=')
        ..press(CalcKey.backspace);
      expect(c.s.tokens, ['7', '×', '6']);
      expect(c.preview, '42');
    });
  });

  group('± key', () {
    test('makes a closed negative number that evaluates', () {
      final c = testContainer()
        ..type('5')
        ..press(CalcKey.sign);
      expect(c.s.tokens, ['(', '−', '5', ')']);
      expect(c.s.clearsAll, isFalse, reason: 'C clears the negative number');
      expect(c.s.preview, isNull, reason: 'a lone number needs no preview');
      c.type('×3=');
      expect(c.result, '-15');
    });

    test('negates the previous result', () {
      final c = testContainer()
        ..type('2+3=')
        ..press(CalcKey.sign);
      expect(c.s.tokens.first, '(');
      expect(c.s.tokens.last, ')');
      c.type('=');
      expect(c.result, '-5');
    });
  });

  group('scientific keys', () {
    test('sin 30 in degrees', () {
      final c = testContainer()
        ..keys([CalcKey.sin, CalcKey.d3, CalcKey.d0, CalcKey.equals]);
      expect(c.result, '0.5');
    });

    test('2nd turns sin into sin⁻¹, hyp into sinh', () {
      final c = testContainer()..press(CalcKey.second);
      expect(c.s.second, isTrue);
      c.press(CalcKey.sin);
      expect(c.s.tokens, ['asin(']);
      c
        ..press(CalcKey.clear)
        ..press(CalcKey.second)
        ..press(CalcKey.hyperbolic)
        ..press(CalcKey.cos);
      expect(c.s.tokens, ['cosh(']);
      c
        ..press(CalcKey.second)
        ..press(CalcKey.tan);
      expect(c.s.tokens.last, 'atanh(');
    });

    test('2nd variants of ln, log, √ and x²', () {
      final c = testContainer()..press(CalcKey.second);
      final s = c.s;
      expect(CalculatorController.functionToken(CalcKey.ln, s), 'exp(');
      expect(CalculatorController.functionToken(CalcKey.log, s), 'pow10(');
      expect(CalculatorController.functionToken(CalcKey.sqrt, s), 'cbrt(');
      c.keys([CalcKey.d2, CalcKey.square]);
      expect(c.s.tokens, ['2', Tok.cube]);
      expect(
        () => CalculatorController.functionToken(CalcKey.d1, s),
        throwsArgumentError,
      );
    });

    test('every key does something sensible', () {
      final c = testContainer()
        ..keys([
          CalcKey.abs,
          CalcKey.ln,
          CalcKey.log,
          CalcKey.sqrt,
          CalcKey.pi,
          CalcKey.close,
          CalcKey.e,
          CalcKey.close,
          CalcKey.d2,
          CalcKey.close,
          CalcKey.factorial,
          CalcKey.reciprocal,
          CalcKey.power,
          CalcKey.d2,
          CalcKey.root,
          CalcKey.d4,
          CalcKey.exponent,
          CalcKey.d1,
          CalcKey.open,
          CalcKey.d1,
          CalcKey.close,
          CalcKey.sign,
          CalcKey.percent,
        ]);
      expect(c.s.tokens, isNotEmpty);
      c.press(CalcKey.equals);
      expect(c.s.result != null || c.s.error != null, isTrue);
    });

    test('DEG / RAD toggles and recomputes the preview', () {
      final c = testContainer()
        ..keys([CalcKey.cos, CalcKey.d1, CalcKey.d8, CalcKey.d0]);
      expect(c.preview, '-1');
      c.press(CalcKey.angle);
      expect(c.read(settingsProvider).angleUnit, AngleUnit.radians);
      expect(c.preview, '-0.598460069057858');
    });
  });

  group('memory', () {
    test('M+, M−, MR, MC', () {
      final c = testContainer()
        ..type('10')
        ..press(CalcKey.memoryAdd)
        ..press(CalcKey.clear)
        ..type('3')
        ..press(CalcKey.memorySubtract);
      expect(c.s.memory, Value.fromInt(7));
      c
        ..press(CalcKey.clear)
        ..type('2×')
        ..press(CalcKey.memoryRecall)
        ..type('=');
      expect(c.result, '14');
      c.press(CalcKey.memoryClear);
      expect(c.s.memory, isNull);
    });

    test('M+ uses the result after equals and ignores invalid input', () {
      final c = testContainer()
        ..type('2+3=')
        ..press(CalcKey.memoryAdd);
      expect(c.s.memory, Value.fromInt(5));
      c
        ..press(CalcKey.clear)
        ..type('+')
        ..press(CalcKey.memoryAdd)
        ..type('5÷0')
        ..press(CalcKey.memoryAdd);
      expect(c.s.memory, Value.fromInt(5));
    });

    test('memory that returns to zero is cleared', () {
      final c = testContainer()
        ..type('4')
        ..press(CalcKey.memoryAdd)
        ..press(CalcKey.memorySubtract);
      expect(c.s.memory, isNull);
    });

    test('MR with empty memory does nothing', () {
      final c = testContainer()..press(CalcKey.memoryRecall);
      expect(c.s.tokens, isEmpty);
    });
  });

  group('paste and reuse', () {
    test('paste replaces the expression', () {
      final c = testContainer();
      expect(c.calc.paste('1,234 × 2'), isTrue);
      expect(c.s.tokens, ['1234', '×', '2']);
      expect(c.preview, '2468');
      expect(c.calc.copyableValue, Value.fromInt(2468));
    });

    test('invalid paste is rejected', () {
      final c = testContainer()..type('5');
      expect(c.calc.paste('not maths'), isFalse);
      expect(c.s.tokens, ['5']);
    });

    test('reuse loads a history entry', () {
      final c = testContainer()..type('6×7=');
      final entry = c.read(historyProvider).single;
      c
        ..type('1')
        ..calc.reuse(entry);
      expect(c.s.tokens, ['6', '×', '7']);
    });
  });

  group('hidden vault entry (stub)', () {
    test('PIN then the vault key is offered to the hook, maths unchanged', () {
      final hook = RecordingVaultHook();
      final c = testContainer(hook: hook)..type('1234-');
      expect(hook.pins, ['1234']);
      expect(c.s.tokens, ['1234', '−'], reason: 'looks like a subtraction');
      c.type('4=');
      expect(c.result, '1230');
    });

    test('only 4–8 digit numbers alone count as PIN candidates', () {
      final hook = RecordingVaultHook();
      testContainer(hook: hook)
        ..type('123-')
        ..press(CalcKey.clear)
        ..type('123456789-')
        ..press(CalcKey.clear)
        ..type('12.34-')
        ..press(CalcKey.clear)
        ..type('1+1234-');
      expect(hook.pins, isEmpty);
    });

    test('other keys never trigger the hook', () {
      final hook = RecordingVaultHook();
      testContainer(hook: hook).type('1234+1234×1234=');
      expect(hook.pins, isEmpty);
    });

    test('long-press on the vault key is the setup gesture', () {
      final hook = RecordingVaultHook();
      final c = testContainer(hook: hook)..calc.longPress(CalcKey.minus);
      expect(hook.setupGestures, 1);
      c.calc.longPress(CalcKey.plus);
      expect(hook.setupGestures, 1);
    });

    test('vault key is read from settings', () {
      final hook = RecordingVaultHook();
      final store = InMemoryKeyValueStore({vaultKeyStorageKey: 'times'});
      testContainer(store: store, hook: hook)
        ..type('5555-')
        ..press(CalcKey.clear)
        ..type('6666×');
      expect(hook.pins, ['6666']);
    });

    test('long-press vault key mode', () {
      final hook = RecordingVaultHook();
      final store = InMemoryKeyValueStore({vaultKeyStorageKey: 'minus:long'});
      final c = testContainer(store: store, hook: hook)..type('2468-');
      expect(hook.pins, isEmpty);
      c
        ..press(CalcKey.clear)
        ..type('2468')
        ..calc.longPress(CalcKey.minus);
      expect(hook.pins, ['2468']);
    });

    test('the default hook is inert', () async {
      const hook = InactiveVaultEntryHook();
      await hook.onPinCandidate('1234');
      hook.onSetupGesture();
    });

    test('vault key config parsing', () {
      expect(VaultKeyConfig.parse(null), const VaultKeyConfig());
      expect(VaultKeyConfig.parse('bogus'), const VaultKeyConfig());
      expect(
        VaultKeyConfig.parse('equals:long'),
        const VaultKeyConfig(key: VaultKey.equals, longPress: true),
      );
      expect(const VaultKeyConfig(key: VaultKey.plus).stored, 'plus');
      expect(const VaultKeyConfig(longPress: true).stored, 'minus:long');
      expect(const VaultKeyConfig().hashCode, const VaultKeyConfig().hashCode);
    });
  });
}

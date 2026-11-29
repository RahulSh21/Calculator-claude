import 'package:calculator/features/calculator/domain/expression/evaluator.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/tools/domain/plot.dart';
import 'package:calculator/features/tools/domain/programmer.dart';
import 'package:flutter_test/flutter_test.dart';

BigInt b(int v) => BigInt.from(v);

ProgrammerState keys(ProgrammerState start, String seq) {
  var s = start;
  for (final k in seq.split(' ')) {
    s = switch (k) {
      '+' => s.operator_(ProgOp.add),
      '-' => s.operator_(ProgOp.subtract),
      '*' => s.operator_(ProgOp.multiply),
      '/' => s.operator_(ProgOp.divide),
      '%' => s.operator_(ProgOp.mod),
      'AND' => s.operator_(ProgOp.and),
      'OR' => s.operator_(ProgOp.or),
      'XOR' => s.operator_(ProgOp.xor),
      '<<' => s.operator_(ProgOp.shl),
      '>>' => s.operator_(ProgOp.shr),
      'NOT' => s.not(),
      '±' => s.negate(),
      '=' => s.equals(),
      'C' => s.clear(),
      '⌫' => s.backspace(),
      _ => k.split('').fold(s, (acc, d) => acc.digit(d)),
    };
  }
  return s;
}

void main() {
  group('Word', () {
    const s8 = Word(8, signed: true);
    const u8 = Word(8, signed: false);

    test("wrap-around (two's complement)", () {
      expect(s8.wrap(b(127) + BigInt.one), b(-128));
      expect(u8.wrap(b(256)), BigInt.zero);
      expect(u8.wrap(b(-1)), b(255));
      expect(s8.min, b(-128));
      expect(s8.max, b(127));
      expect(u8.max, b(255));
    });

    test('formatting: DEC signed, others the bit pattern', () {
      expect(s8.format(b(-1), Radix.dec), '-1');
      expect(s8.format(b(-1), Radix.hex), 'FF');
      expect(s8.format(b(-1), Radix.bin), '11111111');
      expect(s8.format(b(8), Radix.oct), '10');
    });

    test('parsing respects the base and the range', () {
      expect(s8.parse('FF', Radix.hex), b(-1));
      expect(u8.parse('FF', Radix.hex), b(255));
      expect(u8.parse('100', Radix.hex), isNull);
      expect(s8.parse('-128', Radix.dec), b(-128));
      expect(s8.parse('128', Radix.dec), isNull);
      expect(s8.parse('-129', Radix.dec), isNull);
      expect(s8.parse('2', Radix.bin), isNull);
      expect(s8.parse('', Radix.dec), isNull);
      expect(s8.parse('-', Radix.dec), isNull);
      expect(s8.parse('-1', Radix.hex), isNull);
    });

    test('operations', () {
      const s32 = Word(32, signed: true);
      expect(s32.apply(b(12), ProgOp.and, b(10)), b(8));
      expect(s32.apply(b(12), ProgOp.or, b(10)), b(14));
      expect(s32.apply(b(12), ProgOp.xor, b(10)), b(6));
      expect(s32.apply(b(1), ProgOp.shl, b(4)), b(16));
      expect(s32.apply(b(-16), ProgOp.shr, b(2)), b(-4), reason: 'arithmetic');
      expect(
        const Word(32, signed: false).apply(b(-16), ProgOp.shr, b(2)),
        b(1073741820),
        reason: 'logical',
      );
      expect(s32.apply(b(-7), ProgOp.divide, b(2)), b(-3), reason: 'truncates');
      expect(s32.apply(b(-7), ProgOp.mod, b(2)), b(-1));
      expect(s32.apply(b(1), ProgOp.divide, BigInt.zero), isNull);
      expect(s32.apply(b(1), ProgOp.mod, BigInt.zero), isNull);
      expect(s32.apply(b(2147483647), ProgOp.add, BigInt.one), b(-2147483648));
      expect(s32.apply(b(65536), ProgOp.multiply, b(65536)), BigInt.zero);
      expect(s32.apply(b(5), ProgOp.subtract, b(7)), b(-2));
      expect(s32.not(BigInt.zero), b(-1));
      expect(s32.negate(b(5)), b(-5));
      expect(
        const Word(64, signed: false).not(BigInt.zero).toRadixString(16),
        'ffffffffffffffff',
      );
    });
  });

  test('digit grouping', () {
    expect(groupDigits('10100101', Radix.bin), '1010 0101');
    expect(groupDigits('101', Radix.bin), '101');
    expect(groupDigits('DEADBEEF', Radix.hex), 'DE AD BE EF');
    expect(groupDigits('-1234567', Radix.dec), '−1,234,567');
    expect(groupDigits('7777', Radix.oct), '7 777');
  });

  group('ProgrammerState', () {
    test('typing and chained operations, left to right', () {
      final s = keys(ProgrammerState(), '12 AND 10 OR 1 =');
      expect(s.value, b(9));
      expect(s.op, isNull);
    });

    test('hex input with letters; invalid digits ignored', () {
      final s = ProgrammerState().withRadix(Radix.hex);
      final t = keys(s, 'FF G + 1 =');
      expect(t.value, b(256));
      expect(keys(ProgrammerState().withRadix(Radix.bin), '1021').entry, '101');
    });

    test('switching base keeps the value being typed', () {
      final s = keys(ProgrammerState(), '255').withRadix(Radix.hex);
      expect(s.entry, 'FF');
      expect(s.withRadix(Radix.bin).entry, '11111111');
      expect(s.withRadix(Radix.hex), same(s));
      expect(ProgrammerState().withRadix(Radix.oct).radix, Radix.oct);
    });

    test('entries that would overflow are refused', () {
      final s = keys(
        ProgrammerState(size: WordSize.byte, signed: false),
        '255',
      );
      expect(keys(s, '9').entry, '255');
    });

    test('NOT and ± on the entry and on the result', () {
      expect(keys(ProgrammerState(), '0 NOT').value, b(-1));
      expect(keys(ProgrammerState(), '5 ± ±').value, b(5));
      expect(keys(ProgrammerState(), '5 ±').entry, '-5');
      expect(keys(ProgrammerState(), '5 ± 6').entry, '-56');
      expect(keys(ProgrammerState(), '2 + 3 = NOT').value, b(-6));
      expect(keys(ProgrammerState(), '0 ± 7').entry, '7', reason: '−0 is 0');
    });

    test('division by zero shows an error and recovers', () {
      final s = keys(ProgrammerState(), '5 / 0 =');
      expect(s.error, isTrue);
      expect(s.value, BigInt.zero);
      expect(keys(s, '3').error, isFalse);
      expect(keys(s, '+ 2 =').value, b(2), reason: 'continues from 0');
    });

    test('word size change truncates', () {
      final s = keys(
        ProgrammerState(),
        '300',
      ).withWord(size: WordSize.byte, signed: false);
      expect(s.value, b(44));
      final r = keys(ProgrammerState(), '300 =').withWord(size: WordSize.byte);
      expect(r.value, b(44));
      expect(r.withWord(signed: false).signed, isFalse);
    });

    test('clear, backspace and operator replacement', () {
      final s = keys(ProgrammerState(), '123 ⌫');
      expect(s.entry, '12');
      expect(keys(s, 'C').value, BigInt.zero);
      expect(ProgrammerState().backspace().entry, '');
      expect(keys(ProgrammerState(), '6 + * 7 =').value, b(42));
      expect(keys(ProgrammerState(), '0 0 5').entry, '5');
    });

    test('16 % 5, 1 << 8, -16 >> 2', () {
      expect(keys(ProgrammerState(), '16 % 5 =').value, b(1));
      expect(keys(ProgrammerState(), '1 << 8 =').value, b(256));
      expect(keys(ProgrammerState(), '16 ± >> 2 =').value, b(-4));
      expect(keys(ProgrammerState(), '12 XOR 10 - 1 =').value, b(5));
    });
  });

  group('graph functions', () {
    double at(String f, double x, [AngleUnit u = AngleUnit.radians]) =>
        plotAt(parseFunction(f)!, x, u);

    test('parsing with x', () {
      expect(parseFunction('x^2 − 3x + 1'), isNotNull);
      expect(parseFunction('2x'), isNotNull);
      expect(parseFunction('sin(x)/x'), isNotNull);
      expect(parseFunction('x +'), isNull);
      expect(parseFunction('hello'), isNull);
    });

    test('values', () {
      expect(at('x^2 − 3x + 1', 2), -1);
      expect(at('2x', 3), 6);
      expect(at('sin(x)', 0), 0);
      expect(at('sin(x)', 90, AngleUnit.degrees), closeTo(1, 1e-12));
      expect(at('cos(x)+tan(x)', 0), 1);
      expect(at('asin(x)', 1, AngleUnit.degrees), closeTo(90, 1e-9));
      expect(at('acos(x)+atan(x)', 0), closeTo(1.5707963, 1e-6));
      expect(at('sinh(x)+cosh(x)+tanh(x)', 0), 1);
      expect(at('tanh(x)', 50), 1);
      expect(at('tanh(x)', -50), -1);
      expect(at('tanh(x)', 0.5), closeTo(0.46211715726, 1e-9));
      expect(at('asinh(x)+acosh(x)+atanh(x)', 1).isNaN, isTrue);
      expect(at('asinh(x)', 0), 0);
      expect(at('acosh(x)', 1), 0);
      expect(at('atanh(x)', 0), 0);
      expect(at('ln(x)+log(x)', 1), 0);
      expect(at('ln(x)', -1).isNaN, isTrue);
      expect(at('log(x)', 0).isNaN, isTrue);
      expect(at('√(x)', 9), 3);
      expect(at('√(x)', -1).isNaN, isTrue);
      expect(at('∛(x)', -8), closeTo(-2, 1e-12));
      expect(at('∛(x)', 8), closeTo(2, 1e-12));
      expect(at('abs(x)+exp(x)+pow10(x)', 0), 2);
      expect(at('π+e', 0), closeTo(5.8598744, 1e-6));
      expect(at('1/x', 0).isNaN, isTrue);
      expect(at('x⁻¹', 0).isNaN, isTrue);
      expect(at('x² + x³ + x%', 1), 2.02, reason: '2 + 1% of 2');
      expect(at('x!', 5), 120);
      expect(at('x!', 2.5).isNaN, isTrue);
      expect(at('x!', 200).isNaN, isTrue);
      expect(at('−x', 3), -3);
      expect(at('100 + x%', 10), 110);
      expect(at('100 − x%', 10), 90);
      expect(at('x^(1/3)', -8), closeTo(-2, 1e-9));
      expect(at('x^0.5', -4).isNaN, isTrue);
      expect(at('3ʸ√x', -27), closeTo(-3, 1e-9));
      expect(at('0ʸ√x', 1).isNaN, isTrue);
      expect(at('x^2', -3), 9);
    });

    test('the exact evaluator also knows x', () {
      final tokens = Tokenizer.tokenize('x^2+1', variable: true)!;
      expect(
        Evaluator(x: Value.fromInt(3)).evaluateTokens(tokens),
        Value.fromInt(10),
      );
      expect(
        () => const Evaluator().evaluateTokens(tokens),
        throwsA(isA<CalcException>()),
      );
      expect(Tokenizer.tokenize('2x3'), ['2', '×', '3'], reason: 'calculator');
    });
  });

  group('GraphView', () {
    test('standard keeps squares square', () {
      final v = GraphView.standard(0.5);
      expect(v.width, 20);
      expect(v.height, 10);
    });

    test('pan and zoom around a point', () {
      final v = GraphView.standard(1).panBy(5, -5);
      expect(v.minX, -5);
      expect(v.maxY, 5);
      final z = GraphView.standard(1).zoom(2, 0, 0);
      expect(z.width, 10);
      expect(z.minX, -5);
      final limited = GraphView.standard(1).zoom(1000000000000, 0, 0);
      expect(limited.width, closeTo(1e-6, 1e-12));
    });

    test('nice grid steps', () {
      expect(GraphView.niceStep(20), 2);
      expect(GraphView.niceStep(8), 1);
      expect(GraphView.niceStep(35), 5);
      expect(GraphView.niceStep(70), 10);
      expect(GraphView.niceStep(0.02), closeTo(0.002, 1e-12));
    });
  });
}

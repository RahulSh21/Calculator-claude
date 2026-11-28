import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/big_math.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

const indian = NumberFormatter(NumberFormatStyle.indian);
const intl = NumberFormatter(NumberFormatStyle.international);

Value v(String decimal) => Value(Rational.parse(decimal));

void main() {
  group('grouping', () {
    test('indian', () {
      expect(indian.group('100000'), '1,00,000');
      expect(indian.group('12345678'), '1,23,45,678');
      expect(indian.group('999'), '999');
      expect(indian.group('1000'), '1,000');
    });
    test('international', () {
      expect(intl.group('100000'), '100,000');
      expect(intl.group('12345678'), '12,345,678');
      expect(intl.group('1000'), '1,000');
    });
  });

  group('format', () {
    test('plain numbers', () {
      expect(indian.format(v('1234567.5')), '12,34,567.5');
      expect(intl.format(v('-1234567.5')), '−1,234,567.5');
      expect(intl.plain(v('-1234567.5')), '-1234567.5');
      expect(intl.format(v('0')), '0');
      expect(intl.format(v('0.5')), '0.5');
    });
    test('rounds to 15 significant digits', () {
      expect(intl.plain(Value(Rational.fromInt(1, 3))), '0.333333333333333');
      expect(intl.plain(Value(Rational.fromInt(2, 3))), '0.666666666666667');
      expect(intl.plain(v('123456789.123456789')), '123456789.123457');
    });
    test('scientific notation for very large and small', () {
      expect(intl.plain(v('1E15')), '1E15');
      expect(intl.plain(v('999999999999999')), '999999999999999');
      expect(intl.plain(v('9999999999999999')), '1E16');
      expect(intl.plain(v('0.000001')), '0.000001');
      expect(intl.plain(v('0.0000001234')), '1.234E-7');
      expect(intl.format(v('-1.5E300')), '−1.5E300');
    });
    test('number tokens keep what the user typed', () {
      expect(indian.formatNumberToken('1234567.'), '12,34,567.');
      expect(intl.formatNumberToken('1234.50'), '1,234.50');
      expect(intl.formatNumberToken('25E-3'), '25E−3');
    });
    test('expressions', () {
      final ans = valueToken(Value.fromInt(-1500));
      expect(
        intl.expression(['1000', '×', 'sqrt(', '4', ')', '+', ans]),
        '1,000×√(4)+(−1,500)',
      );
      expect(intl.expression(['asin(', '0.5', ')']), 'sin⁻¹(0.5)');
    });
  });

  group('tokenizer', () {
    test('ASCII and display symbols', () {
      expect(Tokenizer.tokenize('2*3-4/5'), [
        '2',
        '×',
        '3',
        '−',
        '4',
        '÷',
        '5',
      ]);
      expect(Tokenizer.tokenize('2×3−4÷5'), [
        '2',
        '×',
        '3',
        '−',
        '4',
        '÷',
        '5',
      ]);
      expect(Tokenizer.tokenize('2x3'), ['2', '×', '3']);
      expect(Tokenizer.tokenize('2**3'), ['2', '^', '3']);
    });
    test('grouping separators and spaces are ignored', () {
      expect(Tokenizer.tokenize(' 1,23,456.5 '), ['123456.5']);
      expect(Tokenizer.tokenize('2 + 2 ='), ['2', '+', '2']);
    });
    test('functions in every spelling', () {
      expect(Tokenizer.tokenize('sin⁻¹(0.5)'), ['asin(', '0.5', ')']);
      expect(Tokenizer.tokenize('arcsin(0.5)'), ['asin(', '0.5', ')']);
      expect(Tokenizer.tokenize('sinh(1)'), ['sinh(', '1', ')']);
      expect(Tokenizer.tokenize('lg(5)'), ['log(', '5', ')']);
      expect(Tokenizer.tokenize('√(4)'), ['sqrt(', '4', ')']);
      expect(Tokenizer.tokenize('√9'), ['sqrt(', '9', ')']);
      expect(Tokenizer.tokenize('∛27+1'), ['cbrt(', '27', ')', '+', '1']);
      expect(Tokenizer.tokenize('2pi'), ['2', 'π']);
      expect(Tokenizer.tokenize('3ʸ√8'), ['3', 'ʸ√', '8']);
      expect(Tokenizer.tokenize('4⁻¹'), ['4', '⁻¹']);
    });
    test('scientific notation', () {
      expect(Tokenizer.tokenize('1.5E−7'), ['1.5E-7']);
      expect(Tokenizer.tokenize('2E3'), ['2E3']);
    });
    test('round-trips the display format', () {
      final shown = intl.expression([
        '1000',
        '×',
        'asin(',
        '0.5',
        ')',
        '+',
        valueToken(Value.fromInt(-3)),
      ]);
      expect(Tokenizer.tokenize(shown), [
        '1000',
        '×',
        'asin(',
        '0.5',
        ')',
        '+',
        '(',
        '−',
        '3',
        ')',
      ]);
    });
    test('rejects non-expressions', () {
      expect(Tokenizer.tokenize(''), isNull);
      expect(Tokenizer.tokenize('hello'), isNull);
      expect(Tokenizer.tokenize('2 # 3'), isNull);
      expect(Tokenizer.tokenize('1' * 600), isNull);
      expect(Tokenizer.tokenize('1+' * 100), isNull);
    });
  });

  group('value tokens', () {
    test('round trip exact and approximate', () {
      final exact = Value(Rational.fromInt(-2, 3));
      expect(parseValueToken(valueToken(exact)), exact);
      final approx = Value.approx(Rational.parse('1.5'));
      expect(parseValueToken(valueToken(approx)), approx);
    });
    test('corrupt token is a syntax error', () {
      expect(() => parseValueToken('§abc'), throwsA(isA<CalcException>()));
      expect(Value.tryParseStored('1/0'), isNull);
      expect(Value.tryParseStored('1/2/3'), isNull);
      expect(Value.tryParseStored('42'), Value.fromInt(42));
    });
  });

  group('Value', () {
    test('range limits', () {
      expect(
        () => Value(Rational(BigInt.from(10).pow(10000))),
        throwsA(isA<CalcException>()),
      );
      expect(
        Value(Rational(BigInt.one, BigInt.from(10).pow(10001))).isZero,
        isTrue,
      );
    });
    test('mixed exactness rounds to 34 digits', () {
      final third = Value(Rational.fromInt(1, 3));
      final approxOne = Value.approx(Rational.one);
      final product = third * approxOne;
      expect(product.exact, isFalse);
      expect(product.r.denominator, BigInt.from(10).pow(34));
      expect((third / approxOne).exact, isFalse);
      expect((third + approxOne).exact, isFalse);
    });
    test('equality and debug string', () {
      expect(Value.fromInt(2), Value.fromInt(2));
      expect(Value.fromInt(2).hashCode, Value.fromInt(2).hashCode);
      expect(Value.fromInt(2) == Value.approx(Rational.fromInt(2)), isFalse);
      expect(Value.fromInt(2).toString(), contains('2'));
      expect(Value.approx(Rational.fromInt(1, 4)).toString(), contains('≈'));
      expect(-Value.fromInt(2), Value.fromInt(-2));
    });
    test('decimalExponent and rounding', () {
      expect(decimalExponent(Rational.parse('999')), 2);
      expect(decimalExponent(Rational.parse('1000')), 3);
      expect(decimalExponent(Rational.parse('0.01')), -2);
      expect(decimalExponent(Rational.parse('0.0099')), -3);
      expect(
        roundSignificant(Rational.parse('123.456'), 4),
        Rational.parse('123.5'),
      );
      expect(
        roundSignificant(Rational.parse('-0.0012345'), 2),
        Rational.parse('-0.0012'),
      );
      expect(
        roundSignificant(Rational.parse('98765'), 2),
        Rational.parse('99000'),
      );
    });
  });

  group('big math', () {
    test('π and e to 50 places', () {
      expect(
        roundSignificant(piRational(), 51),
        Rational.parse('3.14159265358979323846264338327950288419716939937511'),
      );
      expect(
        roundSignificant(eRational(), 51),
        Rational.parse('2.71828182845904523536028747135266249775724709369996'),
      );
    });
    test('integer roots', () {
      expect(isqrt(BigInt.from(99)), BigInt.from(9));
      expect(isqrt(BigInt.from(100)), BigInt.from(10));
      expect(isqrt(BigInt.one), BigInt.one);
      expect(() => isqrt(BigInt.from(-1)), throwsArgumentError);
      expect(iroot(BigInt.from(26), 3), BigInt.from(2));
      expect(iroot(BigInt.from(27), 3), BigInt.from(3));
      expect(iroot(BigInt.from(5), 1), BigInt.from(5));
    });
    test('rootRational edge cases', () {
      expect(rootRational(Rational.fromInt(7), 1), (Rational.fromInt(7), true));
      expect(rootRational(Rational.zero, 3), (Rational.zero, true));
      expect(rootRational(Rational.fromInt(16), 2), (
        Rational.fromInt(4),
        true,
      ));
      expect(
        () => rootRational(Rational.fromInt(-16), 4),
        throwsA(isA<CalcException>()),
      );
    });
    test('ln of non-positive is a domain error', () {
      expect(() => lnRational(Rational.zero), throwsA(isA<CalcException>()));
    });
  });
}

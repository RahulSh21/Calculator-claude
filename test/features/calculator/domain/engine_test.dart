import 'package:calculator/features/calculator/domain/expression/evaluator.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

const _fmt = NumberFormatter(NumberFormatStyle.international);

Value _eval(String expr, {AngleUnit unit = AngleUnit.degrees}) {
  final tokens = Tokenizer.tokenize(expr);
  expect(tokens, isNotNull, reason: 'tokenize "$expr"');
  return Evaluator(angleUnit: unit).evaluateTokens(tokens!);
}

/// Evaluates and returns the plain display string.
String calc(String expr, {AngleUnit unit = AngleUnit.degrees}) =>
    _fmt.plain(_eval(expr, unit: unit));

Matcher throwsCalc(CalcErrorKind kind) =>
    throwsA(isA<CalcException>().having((e) => e.kind, 'kind', kind));

void main() {
  group('exact arithmetic', () {
    final cases = {
      '0.1+0.2': '0.3',
      '0.3-0.1': '0.2',
      '1/3*3': '1',
      '2+3*4': '14',
      '(2+3)*4': '20',
      '10/4': '2.5',
      '7-10': '-3',
      '-5+2': '-3',
      '--5': '5',
      '+5': '5',
      '2*-3': '-6',
      '1.1*1.1': '1.21',
      '123456789*987654321': '1.219326311E17',
      '99999*99999': '9999800001',
      '0.000001*0.000001': '1E-12',
      '1E3+1': '1001',
      '2.5E-3*1000': '2.5',
      '.5+.5': '1',
      '5.*2': '10',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }

    test('exact results stay exact', () {
      expect(_eval('1/3').exact, isTrue);
      expect(_eval('1/3').r, Rational.fromInt(1, 3));
    });
  });

  group('precedence and associativity', () {
    final cases = {
      '2^3^2': '512',
      '-2^2': '-4',
      '(-2)^2': '4',
      '2^-1': '0.5',
      '-3!': '-6',
      '2^3!': '64',
      '8/2/2': '2',
      '8-2-2': '4',
      '2(3)': '6',
      '(2)(3)': '6',
      '2π/π': '2',
      '3sin(30)': '1.5',
      '(1+1)2': '4',
      '2e/e': '2',
      '3²': '9',
      '2³': '8',
      '4⁻¹': '0.25',
      '3ʸ√27': '3',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }
  });

  group('percent', () {
    final cases = {
      '50%': '0.5',
      '200+10%': '220',
      '200-10%': '180',
      '200*10%': '20',
      '200/10%': '2000',
      '50+10%*2': '50.2',
      '10%%': '0.001',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }
  });

  group('powers and roots', () {
    final cases = {
      '2^10': '1024',
      '2^0.5*2^0.5': '2',
      '0^0': '1',
      '0^5': '0',
      '(-8)^(1/3)': '-2',
      '8^(2/3)': '4',
      '(-8)^(2/3)': '4',
      '(9/4)^0.5': '1.5',
      '2^(1/3)': '1.25992104989487',
      '(-2)^(1/3)': '-1.25992104989487',
      '√(16)': '4',
      '√(2)': '1.4142135623731',
      '√(0.25)': '0.5',
      '√2*√2-2': '0',
      '∛(27)': '3',
      '∛(-27)': '-3',
      '∛(2)': '1.25992104989487',
      '2ʸ√9': '3',
      '-2ʸ√4': '-2',
      '(-2)ʸ√4': '0.5',
      '4ʸ√(16)': '2',
      '1.5ʸ√8': '4',
      '1^1000000000': '1',
      '(-1)^1000000001': '-1',
      '10^-3': '0.001',
      '1.0001^100000': '22015.4560485522',
      '0.5^100000': '0',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }

    test('huge powers overflow', () {
      expect(() => calc('9^9^9'), throwsCalc(CalcErrorKind.overflow));
      expect(() => calc('10^10000'), throwsCalc(CalcErrorKind.overflow));
    });
    test('domain errors', () {
      expect(() => calc('(-8)^0.25'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('(-8)^(1/4)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('√(-1)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('2ʸ√(-4)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('0ʸ√4'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('(-2)^(π/π+0.5)'), throwsCalc(CalcErrorKind.domain));
    });
    test('zero to a negative power', () {
      expect(() => calc('0^-1'), throwsCalc(CalcErrorKind.divisionByZero));
    });
  });

  group('factorial', () {
    test('small values', () {
      expect(calc('0!'), '1');
      expect(calc('5!'), '120');
      expect(calc('17!'), '355687428096000');
      expect(calc('20!'), '2.432902008E18');
      expect(calc('25!'), '1.551121004E25');
    });
    test('exact digits kept internally', () {
      expect(
        _eval('30!').r,
        Rational(BigInt.parse('265252859812191058636308480000000')),
      );
    });
    test('limits', () {
      expect(() => calc('3249!'), throwsCalc(CalcErrorKind.overflow));
      expect(() => calc('2.5!'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('(-1)!'), throwsCalc(CalcErrorKind.domain));
    });
  });

  group('logs and exponentials', () {
    final cases = {
      'log(1000)': '3',
      'log(0.01)': '-2',
      'log(2)': '0.301029995663981',
      'ln(1)': '0',
      'ln(e)': '1',
      'ln(10)': '2.30258509299405',
      'ln(0.5)': '-0.693147180559945',
      'ln(1E100)': '230.258509299405',
      'e': '2.71828182845905',
      'e^(2)': '7.38905609893065',
      'exp(0)': '1',
      'exp(-1)': '0.367879441171442',
      'exp(1)-e': '0',
      'pow10(3)': '1000',
      'pow10(0.5)': '3.16227766016838',
      'exp(-30000)': '0',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }

    test('domain and overflow', () {
      expect(() => calc('ln(0)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('log(-1)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('exp(30000)'), throwsCalc(CalcErrorKind.overflow));
    });
  });

  group('trigonometry in degrees', () {
    final cases = {
      'sin(30)': '0.5',
      'sin(90)': '1',
      'sin(180)': '0',
      'sin(-90)': '-1',
      'sin(390)': '0.5',
      'sin(45)': '0.707106781186548',
      'sin(1E20)': '-0.984807753012208',
      'cos(60)': '0.5',
      'cos(90)': '0',
      'cos(0)': '1',
      'cos(180)': '-1',
      'tan(45)': '1',
      'tan(135)': '-1',
      'tan(180)': '0',
      'tan(30)': '0.577350269189626',
      'sin(30.5)': '0.507538362960704',
      'cos(30.5)': '0.861629160441526',
      'tan(30.5)': '0.589045016420551',
      'asin(0.5)': '30',
      'asin(1)': '90',
      'asin(-1)': '-90',
      'asin(-0.5)': '-30',
      'asin(0)': '0',
      'asin(0.6)': '36.869897645844',
      'acos(1)': '0',
      'acos(0.5)': '60',
      'acos(0)': '90',
      'acos(-1)': '180',
      'acos(0.6)': '53.130102354156',
      'atan(1)': '45',
      'atan(-1)': '-45',
      'atan(0)': '0',
      'atan(1E10)': '89.9999999942704',
      'sin(asin(0.3))': '0.3',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }

    test('undefined values', () {
      expect(() => calc('tan(90)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('tan(-270)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('asin(2)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('acos(-1.5)'), throwsCalc(CalcErrorKind.domain));
    });
  });

  group('trigonometry in radians', () {
    String rad(String e) => calc(e, unit: AngleUnit.radians);
    test('values', () {
      expect(rad('sin(π)'), '0');
      expect(rad('sin(π/6)'), '0.5');
      expect(rad('cos(π)'), '-1');
      expect(rad('cos(π/2)'), '0');
      expect(rad('cos(0)'), '1');
      expect(rad('tan(π/4)'), '1');
      expect(rad('tan(0)'), '0');
      expect(rad('sin(1)'), '0.841470984807897');
      expect(rad('sin(-100)'), '0.506365641109759');
      expect(rad('sin(1E-40)'), '1E-40');
      expect(rad('asin(1)'), '1.5707963267949');
      expect(rad('asin(-1)'), '-1.5707963267949');
      expect(rad('acos(-1)'), '3.14159265358979');
      expect(rad('acos(1)'), '0');
      expect(rad('acos(0.5)'), '1.0471975511966');
      expect(rad('atan(1)'), '0.785398163397448');
      expect(rad('atan(-0.1)'), '-0.099668652491162');
      expect(rad('π'), '3.14159265358979');
    });
    test('tan(π/2) is undefined', () {
      expect(() => rad('tan(π/2)'), throwsCalc(CalcErrorKind.domain));
    });
    test('enormous arguments are rejected', () {
      expect(() => rad('sin(1E200)'), throwsCalc(CalcErrorKind.domain));
    });
  });

  group('hyperbolic', () {
    final cases = {
      'sinh(0)': '0',
      'sinh(1)': '1.1752011936438',
      'sinh(-1)': '-1.1752011936438',
      'cosh(0)': '1',
      'cosh(1)': '1.54308063481524',
      'cosh(-1)': '1.54308063481524',
      'tanh(0)': '0',
      'tanh(0.5)': '0.46211715726001',
      'tanh(-0.5)': '-0.46211715726001',
      'tanh(100)': '1',
      'tanh(-100)': '-1',
      'asinh(0)': '0',
      'asinh(1)': '0.881373587019543',
      'asinh(-1)': '-0.881373587019543',
      'acosh(1)': '0',
      'acosh(2)': '1.31695789692482',
      'atanh(0)': '0',
      'atanh(0.5)': '0.549306144334055',
    };
    for (final MapEntry(key: expr, value: expected) in cases.entries) {
      test('$expr = $expected', () => expect(calc(expr), expected));
    }
    test('domain', () {
      expect(() => calc('acosh(0.5)'), throwsCalc(CalcErrorKind.domain));
      expect(() => calc('atanh(1)'), throwsCalc(CalcErrorKind.domain));
    });
  });

  group('misc functions', () {
    test('abs', () {
      expect(calc('abs(-5)'), '5');
      expect(calc('abs(5)'), '5');
    });
    test('division by zero', () {
      expect(() => calc('1/0'), throwsCalc(CalcErrorKind.divisionByZero));
      expect(() => calc('0⁻¹'), throwsCalc(CalcErrorKind.divisionByZero));
      expect(() => calc('π/0'), throwsCalc(CalcErrorKind.divisionByZero));
    });
  });

  group('syntax errors', () {
    for (final expr in ['2+', '(2', '2)', '×2', 'sin(', '()', '2E', '%']) {
      test('"$expr"', () {
        final tokens = Tokenizer.tokenize(expr);
        expect(
          () => const Evaluator().evaluateTokens(tokens ?? const []),
          throwsCalc(CalcErrorKind.syntax),
        );
      });
    }
    test('empty input', () {
      expect(
        () => const Evaluator().evaluateTokens(const []),
        throwsCalc(CalcErrorKind.syntax),
      );
    });
    test('unknown function name', () {
      expect(
        () => const Evaluator().evaluateTokens(const ['foo(', '1', ')']),
        throwsCalc(CalcErrorKind.syntax),
      );
    });
  });
}

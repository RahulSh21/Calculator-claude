import 'package:calculator/features/calculator/domain/math/big_math.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:rational/rational.dart';

enum AngleUnit { degrees, radians }

/// Largest n for n! (3248! is just under 10^10000).
const int maxFactorial = 3248;

/// Above this many digits an integer power is computed approximately.
const int _exactPowerDigitLimit = 20000;

final Rational _r180 = Rational.fromInt(180);
final Rational _r360 = Rational.fromInt(360);
final Rational _r100 = Rational.fromInt(100);

/// Trig results this small (for non-tiny inputs) are rounding noise.
final Rational _trigZeroEpsilon = pow10(-30);
final Rational _tinyAngle = pow10(-25);

/// Calculator operations on [Value]s.
///
/// Exact inputs give exact outputs wherever the mathematical result is
/// rational (e.g. `√(9/4)`, `sin 30°`, `log 1000`, `8^(1/3)`).
abstract final class CalcMath {
  static Value pi() => Value.approx(piRational());
  static Value e() => Value.approx(eRational());

  static Value percent(Value x) => Value(x.r / _r100, exact: x.exact);

  /// `base ± pct%` → `base ± base·pct/100`.
  static Value percentOf(Value base, Value pct) => base * percent(pct);

  static Value factorial(Value x) {
    if (!x.isInteger || x.isNegative) {
      throw const CalcException(CalcErrorKind.domain);
    }
    final n = x.r.numerator;
    if (n > BigInt.from(maxFactorial)) {
      throw const CalcException(CalcErrorKind.overflow);
    }
    var result = BigInt.one;
    for (var i = BigInt.two; i <= n; i += BigInt.one) {
      result *= i;
    }
    return Value(Rational(result), exact: x.exact);
  }

  // ---------------------------------------------------------------- powers

  static Value power(Value base, Value exponent) {
    final b = base.r;
    final y = exponent.r;
    if (b.signum == 0) {
      if (y.signum == 0) return Value.one;
      if (y.signum < 0) {
        throw const CalcException(CalcErrorKind.divisionByZero);
      }
      return Value(Rational.zero, exact: base.exact && exponent.exact);
    }
    if (y.isInteger) {
      return _integerPower(base, y.numerator, exact: exponent.exact);
    }
    if (exponent.exact && base.exact) {
      // y = p/q in lowest terms: try an exact q-th root first.
      final q = y.denominator;
      if (q <= BigInt.from(1000)) {
        final k = q.toInt();
        if (b.signum < 0 && k.isEven) {
          throw const CalcException(CalcErrorKind.domain);
        }
        final (root, rootExact) = rootRational(b, k);
        if (rootExact) {
          return _integerPower(Value(root), y.numerator, exact: true);
        }
        final magnitude = _approxPower(b.abs(), y);
        final negative = b.signum < 0 && y.numerator.isOdd;
        return Value.approx(negative ? -magnitude : magnitude);
      }
    }
    if (b.signum < 0) throw const CalcException(CalcErrorKind.domain);
    return Value.approx(_approxPower(b, y));
  }

  static Rational _approxPower(Rational positiveBase, Rational exponent) =>
      expRational(exponent * lnRational(positiveBase));

  static Value _integerPower(Value base, BigInt n, {required bool exact}) {
    final b = base.r;
    if (n == BigInt.zero) return Value(Rational.one, exact: exact);
    final a = b.abs();
    if (a == Rational.one) {
      final negative = b.signum < 0 && n.isOdd;
      return Value(
        negative ? -Rational.one : Rational.one,
        exact: exact && base.exact,
      );
    }
    final size = a.numerator.toString().length > a.denominator.toString().length
        ? a.numerator.toString().length
        : a.denominator.toString().length;
    final k = n.abs();
    if (k * BigInt.from(size) <= BigInt.from(_exactPowerDigitLimit)) {
      final p = n.isNegative
          ? Rational(a.denominator.pow(k.toInt()), a.numerator.pow(k.toInt()))
          : Rational(a.numerator.pow(k.toInt()), a.denominator.pow(k.toInt()));
      final signed = b.signum < 0 && n.isOdd ? -p : p;
      return exact && base.exact ? Value(signed) : Value.approx(signed);
    }
    // Too large to expand exactly: e^(n·ln|b|) (overflow/underflow checked
    // inside expRational).
    final magnitude = _approxPower(a, Rational(n));
    return Value.approx(b.signum < 0 && n.isOdd ? -magnitude : magnitude);
  }

  /// `degree ʸ√ x`: the [degree]-th root of [x].
  static Value nthRoot(Value degree, Value x) {
    if (degree.isZero) throw const CalcException(CalcErrorKind.domain);
    if (degree.isInteger && degree.exact) {
      final k = degree.r.numerator;
      if (k.abs() <= BigInt.from(1000000)) {
        final (root, exact) = rootRational(x.r, k.abs().toInt());
        final v = exact && x.exact ? Value(root) : Value.approx(root);
        return k.isNegative ? Value.one / v : v;
      }
    }
    return power(x, Value.one / degree);
  }

  static Value sqrt(Value x) {
    final (root, exact) = sqrtRational(x.r);
    return exact && x.exact ? Value(root) : Value.approx(root);
  }

  static Value cbrt(Value x) => nthRoot(Value.fromInt(3), x);

  static Value square(Value x) => x * x;
  static Value cube(Value x) => x * x * x;
  static Value reciprocal(Value x) => Value.one / x;
  static Value abs(Value x) => x.isNegative ? -x : x;

  // ------------------------------------------------------------- exp / log

  static Value exp(Value x) {
    if (x.isZero) return Value(Rational.one, exact: x.exact);
    return Value.approx(expRational(x.r));
  }

  static Value pow10Of(Value x) => power(Value.fromInt(10), x);

  static Value ln(Value x) {
    if (x.r.signum <= 0) throw const CalcException(CalcErrorKind.domain);
    if (x.r == Rational.one) return Value(Rational.zero, exact: x.exact);
    return Value.approx(lnRational(x.r));
  }

  static Value log10(Value x) {
    if (x.r.signum <= 0) throw const CalcException(CalcErrorKind.domain);
    final k = _exactPowerOfTen(x.r);
    if (k != null) return Value(Rational.fromInt(k), exact: x.exact);
    return Value.approx(lnRational(x.r) / lnRational(Rational.fromInt(10)));
  }

  static int? _exactPowerOfTen(Rational r) {
    final n = r.numerator;
    final d = r.denominator;
    if (d == BigInt.one) {
      final s = n.toString();
      if (RegExp(r'^10*$').hasMatch(s)) return s.length - 1;
    } else if (n == BigInt.one) {
      final s = d.toString();
      if (RegExp(r'^10*$').hasMatch(s)) return -(s.length - 1);
    }
    return null;
  }

  // ------------------------------------------------------------------ trig

  static Value sin(Value x, AngleUnit unit) {
    final exact = _exactSin(x, unit);
    if (exact != null) return exact;
    final (s, _) = sinCosRational(_toRadians(x.r, unit));
    return _snapTrig(s, x, unit);
  }

  static Value cos(Value x, AngleUnit unit) {
    if (unit == AngleUnit.degrees && x.exact) {
      return sin(Value(x.r + Rational.fromInt(90)), unit);
    }
    if (x.isZero) return Value(Rational.one, exact: x.exact);
    final (_, c) = sinCosRational(_toRadians(x.r, unit));
    return _snapTrig(c, x, unit, forceSnap: true);
  }

  static Value tan(Value x, AngleUnit unit) {
    if (unit == AngleUnit.degrees && x.exact) {
      final d = x.r % _r180;
      if (d == Rational.zero) return Value.zero;
      if (d == Rational.fromInt(90)) {
        throw const CalcException(CalcErrorKind.domain);
      }
      if (d == Rational.fromInt(45)) return Value.one;
      if (d == Rational.fromInt(135)) return Value.fromInt(-1);
    }
    if (x.isZero) return Value(Rational.zero, exact: x.exact);
    final (s, c) = sinCosRational(_toRadians(x.r, unit));
    if (c.abs() < _trigZeroEpsilon) {
      throw const CalcException(CalcErrorKind.domain);
    }
    return _snapTrig(s / c, x, unit);
  }

  static Value? _exactSin(Value x, AngleUnit unit) {
    if (!x.exact) return null;
    if (x.isZero) return Value.zero;
    if (unit != AngleUnit.degrees) return null;
    final d = x.r % _r360;
    final table = <int, Rational>{
      0: Rational.zero,
      30: _half,
      90: Rational.one,
      150: _half,
      180: Rational.zero,
      210: -_half,
      270: -Rational.one,
      330: -_half,
    };
    if (!d.isInteger) return null;
    final hit = table[d.numerator.toInt()];
    return hit == null ? null : Value(hit);
  }

  static final Rational _half = Rational.fromInt(1, 2);

  static Rational _toRadians(Rational x, AngleUnit unit) {
    if (unit == AngleUnit.radians) return x;
    // Reduce exactly first so huge degree inputs stay precise.
    return (x % _r360) * piRational() / _r180;
  }

  static Value _snapTrig(
    Rational v,
    Value input,
    AngleUnit unit, {
    bool forceSnap = false,
  }) {
    final radians = _toRadians(input.r, unit).abs();
    if (v.abs() < _trigZeroEpsilon && (forceSnap || radians > _tinyAngle)) {
      return Value(Rational.zero, exact: false);
    }
    return Value.approx(v);
  }

  static Value asin(Value x, AngleUnit unit) {
    final r = x.r;
    if (r.abs() > Rational.one) {
      throw const CalcException(CalcErrorKind.domain);
    }
    if (r.signum == 0) return Value(Rational.zero, exact: x.exact);
    if (x.exact && unit == AngleUnit.degrees) {
      if (r == Rational.one) return Value.fromInt(90);
      if (r == -Rational.one) return Value.fromInt(-90);
      if (r == _half) return Value.fromInt(30);
      if (r == -_half) return Value.fromInt(-30);
    }
    final Rational rad;
    if (r.abs() == Rational.one) {
      rad = piRational() * _half * Rational.fromInt(r.signum);
    } else {
      final (root, _) = sqrtRational(Rational.one - r * r);
      rad = atanRational(r / root);
    }
    return _fromRadians(rad, unit);
  }

  static Value acos(Value x, AngleUnit unit) {
    final r = x.r;
    if (r.abs() > Rational.one) {
      throw const CalcException(CalcErrorKind.domain);
    }
    if (x.exact && r == Rational.one) return Value.zero;
    if (x.exact && unit == AngleUnit.degrees) {
      return Value.fromInt(90) - asin(x, unit);
    }
    final (root, _) = sqrtRational(Rational.one - r * r);
    // acos(x) = π/2 − atan(x/√(1−x²)), with the endpoint handled exactly.
    final rad = r.abs() == Rational.one
        ? (r.signum < 0 ? piRational() : Rational.zero)
        : piRational() * _half - atanRational(r / root);
    return _fromRadians(rad, unit);
  }

  static Value atan(Value x, AngleUnit unit) {
    final r = x.r;
    if (r.signum == 0) return Value(Rational.zero, exact: x.exact);
    if (x.exact && unit == AngleUnit.degrees && r.abs() == Rational.one) {
      return Value.fromInt(45 * r.signum);
    }
    return _fromRadians(atanRational(r), unit);
  }

  static Value _fromRadians(Rational rad, AngleUnit unit) => Value.approx(
    unit == AngleUnit.radians ? rad : rad * _r180 / piRational(),
  );

  // ------------------------------------------------------------ hyperbolic

  static Value sinh(Value x) {
    if (x.isZero) return Value(Rational.zero, exact: x.exact);
    final ex = expRational(x.r);
    return Value.approx((ex - ex.inverse) * _half);
  }

  static Value cosh(Value x) {
    if (x.isZero) return Value(Rational.one, exact: x.exact);
    final ex = expRational(x.r.abs());
    return Value.approx((ex + ex.inverse) * _half);
  }

  static Value tanh(Value x) {
    if (x.isZero) return Value(Rational.zero, exact: x.exact);
    if (x.r.abs() > Rational.fromInt(60)) {
      return Value(Rational.fromInt(x.r.signum), exact: false);
    }
    final e2 = expRational(x.r * Rational.fromInt(2));
    return Value.approx((e2 - Rational.one) / (e2 + Rational.one));
  }

  static Value asinh(Value x) {
    if (x.isZero) return Value(Rational.zero, exact: x.exact);
    final a = x.r.abs();
    final (root, _) = sqrtRational(a * a + Rational.one);
    final v = lnRational(a + root);
    return Value.approx(x.isNegative ? -v : v);
  }

  static Value acosh(Value x) {
    if (x.r < Rational.one) throw const CalcException(CalcErrorKind.domain);
    if (x.r == Rational.one) return Value(Rational.zero, exact: x.exact);
    final (root, _) = sqrtRational(x.r * x.r - Rational.one);
    return Value.approx(lnRational(x.r + root));
  }

  static Value atanh(Value x) {
    if (x.r.abs() >= Rational.one) {
      throw const CalcException(CalcErrorKind.domain);
    }
    if (x.isZero) return Value(Rational.zero, exact: x.exact);
    final ratio = (Rational.one + x.r) / (Rational.one - x.r);
    return Value.approx(lnRational(ratio) * _half);
  }
}

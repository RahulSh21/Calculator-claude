import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:meta/meta.dart';
import 'package:rational/rational.dart';

/// Significant digits kept for results of irrational operations.
const int resultDigits = 34;

/// Largest decimal exponent a value may have (|x| < 10^(this+1)).
const int maxDecimalExponent = 9999;

final BigInt _ten = BigInt.from(10);

/// Inexact results smaller than this (relative to their operands) are noise.
final Rational _cancellationEpsilon = Rational(BigInt.one, _ten.pow(30));

/// A calculator number: an exact fraction, or a 34-digit approximation.
///
/// Arithmetic on two exact values stays exact (so `0.1 + 0.2 == 0.3` and
/// `1 ÷ 3 × 3 == 1`). Anything involving an approximation is rounded to
/// [resultDigits] significant digits after every step.
@immutable
class Value {
  new(Rational r, {this.exact = true}) : r = _checkRange(r, exact: exact);

  /// An approximate value, rounded to [resultDigits] significant digits.
  factory approx(Rational r) =>
      Value(roundSignificant(r, resultDigits), exact: false);

  factory fromInt(int i) => Value(Rational.fromInt(i));

  /// Parses a stored `numerator/denominator` (or plain integer) string.
  static Value? tryParseStored(String s, {bool exact = true}) {
    final parts = s.split('/');
    final num = BigInt.tryParse(parts[0]);
    final den = parts.length == 2 ? BigInt.tryParse(parts[1]) : BigInt.one;
    if (num == null || den == null || den == BigInt.zero || parts.length > 2) {
      return null;
    }
    return Value(Rational(num, den), exact: exact);
  }

  static final Value zero = Value(Rational.zero);
  static final Value one = Value(Rational.one);

  final Rational r;

  /// False when [r] is a rounded approximation of the true result.
  final bool exact;

  /// Serialises [r] losslessly as `numerator/denominator`.
  String toStored() => '${r.numerator}/${r.denominator}';

  bool get isZero => r.signum == 0;
  bool get isNegative => r.signum < 0;
  bool get isInteger => r.isInteger;

  Value operator -() => Value(-r, exact: exact);

  Value operator +(Value o) => _addLike(o, r + o.r);
  Value operator -(Value o) => _addLike(o, r - o.r);

  Value operator *(Value o) =>
      exact && o.exact ? Value(r * o.r) : Value.approx(r * o.r);

  Value operator /(Value o) {
    if (o.isZero) throw const CalcException(CalcErrorKind.divisionByZero);
    return exact && o.exact ? Value(r / o.r) : Value.approx(r / o.r);
  }

  Value _addLike(Value o, Rational sum) {
    if (exact && o.exact) return Value(sum);
    // Cancellation of two approximations: anything below their precision is
    // rounding noise, e.g. √2 × √2 − 2.
    final scale = r.abs() > o.r.abs() ? r.abs() : o.r.abs();
    if (sum.abs() < scale * _cancellationEpsilon) {
      return Value(Rational.zero, exact: false);
    }
    return Value.approx(sum);
  }

  static Rational _checkRange(Rational r, {required bool exact}) {
    if (r.signum == 0) return r;
    final e = decimalExponent(r);
    if (e > maxDecimalExponent) {
      throw const CalcException(CalcErrorKind.overflow);
    }
    // Underflow flushes to zero.
    if (e < -maxDecimalExponent) return Rational.zero;
    return r;
  }

  @override
  bool operator ==(Object other) =>
      other is Value && other.r == r && other.exact == exact;

  @override
  int get hashCode => Object.hash(r, exact);

  @override
  String toString() => 'Value(${r.toDecimal()}${exact ? '' : ' ≈'})';
}

/// floor(log10 |r|) for a non-zero [r].
int decimalExponent(Rational r) {
  final a = r.abs();
  var e = a.numerator.toString().length - a.denominator.toString().length;
  if (a < pow10(e)) e--;
  return e;
}

/// 10^e as a [Rational], for any integer e.
Rational pow10(int e) =>
    e >= 0 ? Rational(_ten.pow(e)) : Rational(BigInt.one, _ten.pow(-e));

/// Rounds [r] half away from zero to [digits] significant digits.
Rational roundSignificant(Rational r, int digits) {
  if (r.signum == 0) return r;
  final shift = digits - 1 - decimalExponent(r);
  final scaled = (r * pow10(shift)).round();
  return Rational(scaled) * pow10(-shift);
}

extension on Rational {
  /// Debug-only decimal view.
  String toDecimal() {
    if (isInteger) return numerator.toString();
    return (numerator / denominator).toString();
  }
}

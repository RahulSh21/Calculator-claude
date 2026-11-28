import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:rational/rational.dart';

/// Decimal digits used for intermediate fixed-point arithmetic.
const int workDigits = 60;

/// exp(x) overflows past this argument (e^23000 ≈ 10^9988).
const int maxExpArgument = 23000;

final BigInt _two = BigInt.two;
final BigInt _ten = BigInt.from(10);
final Rational _half = Rational.fromInt(1, 2);

/// Fixed-point arithmetic with [digits] decimal places on [BigInt]s.
class _Fx {
  new(this.digits) : one = _ten.pow(digits);

  final int digits;
  final BigInt one;

  BigInt of(Rational r) => (r.numerator * one) ~/ r.denominator;
  Rational toRational(BigInt v) => Rational(v, one);
  BigInt mul(BigInt a, BigInt b) => (a * b) ~/ one;
  BigInt div(BigInt a, BigInt b) => (a * one) ~/ b;
  BigInt sqrt(BigInt v) => isqrt(v * one);
}

/// floor(√n) for n ≥ 0.
BigInt isqrt(BigInt n) {
  if (n.isNegative) throw ArgumentError.value(n, 'n');
  if (n < _two) return n;
  var x = BigInt.one << ((n.bitLength + 1) >> 1);
  while (true) {
    final y = (x + n ~/ x) >> 1;
    if (y >= x) return x;
    x = y;
  }
}

/// floor(n^(1/k)) for n ≥ 0, k ≥ 1.
BigInt iroot(BigInt n, int k) {
  if (k == 1 || n < _two) return n;
  final bk = BigInt.from(k);
  final bk1 = BigInt.from(k - 1);
  var x = BigInt.one << ((n.bitLength + k - 1) ~/ k);
  while (true) {
    final y = (bk1 * x + n ~/ x.pow(k - 1)) ~/ bk;
    if (y >= x) return x;
    x = y;
  }
}

final Map<int, BigInt> _piCache = {};
final Map<int, BigInt> _ln2Cache = {};

BigInt _piFixed(_Fx fx) => _piCache.putIfAbsent(fx.digits, () {
  // Machin: π = 16·atan(1/5) − 4·atan(1/239)
  return BigInt.from(16) * _atanInverse(5, fx) -
      BigInt.from(4) * _atanInverse(239, fx);
});

/// atan(1/n) for integer n > 1.
BigInt _atanInverse(int n, _Fx fx) {
  final nn = BigInt.from(n * n);
  var power = fx.one ~/ BigInt.from(n);
  var sum = power;
  for (var k = 1; ; k++) {
    power = power ~/ nn;
    if (power == BigInt.zero) return sum;
    final t = power ~/ BigInt.from(2 * k + 1);
    sum += k.isOdd ? -t : t;
  }
}

BigInt _ln2Fixed(_Fx fx) =>
    _ln2Cache.putIfAbsent(fx.digits, () => _lnNearOne(Rational.fromInt(2), fx));

/// ln(m) for m in roughly (0.5, 2), via ln m = 2·atanh((m−1)/(m+1)).
BigInt _lnNearOne(Rational m, _Fx fx) {
  final z = fx.of((m - Rational.one) / (m + Rational.one));
  final z2 = fx.mul(z, z);
  var term = z;
  var sum = BigInt.zero;
  for (var n = 1; term != BigInt.zero; n += 2) {
    sum += term ~/ BigInt.from(n);
    term = fx.mul(term, z2);
  }
  return sum * _two;
}

/// π to [workDigits] places.
Rational piRational() {
  final fx = _Fx(workDigits);
  return fx.toRational(_piFixed(fx));
}

/// e to [workDigits] places.
Rational eRational() => expRational(Rational.one);

/// e^x, unrounded. Throws on overflow; tiny results flush to zero.
Rational expRational(Rational x) {
  if (x.signum == 0) return Rational.one;
  if (x > Rational.fromInt(maxExpArgument)) {
    throw const CalcException(CalcErrorKind.overflow);
  }
  if (x < Rational.fromInt(-maxExpArgument)) return Rational.zero;
  if (x.signum < 0) return _expPositive(-x).inverse;
  return _expPositive(x);
}

Rational _expPositive(Rational x) {
  // Halve until small, run the Taylor series, then square back.
  var k = 0;
  var y = x;
  while (y > _half) {
    y = y * _half;
    k++;
  }
  final fx = _Fx(workDigits + k + 10);
  final yv = fx.of(y);
  var sum = fx.one;
  var term = fx.one;
  for (var n = 1; ; n++) {
    term = fx.mul(term, yv) ~/ BigInt.from(n);
    if (term == BigInt.zero) break;
    sum += term;
  }
  for (var i = 0; i < k; i++) {
    sum = fx.mul(sum, sum);
  }
  return fx.toRational(sum);
}

/// Natural logarithm of x > 0, unrounded.
Rational lnRational(Rational x) {
  if (x.signum <= 0) throw const CalcException(CalcErrorKind.domain);
  if (x == Rational.one) return Rational.zero;
  // x = m · 2^k with m in (0.5, 2).
  final k = x.numerator.bitLength - x.denominator.bitLength;
  final m = k >= 0 ? x / Rational(_two.pow(k)) : x * Rational(_two.pow(-k));
  final fx = _Fx(workDigits + 15);
  return fx.toRational(BigInt.from(k) * _ln2Fixed(fx) + _lnNearOne(m, fx));
}

/// √x for x ≥ 0, exact when x is a perfect square.
(Rational, bool) sqrtRational(Rational x) {
  if (x.signum < 0) throw const CalcException(CalcErrorKind.domain);
  final n = x.numerator;
  final d = x.denominator;
  final rn = isqrt(n);
  final rd = isqrt(d);
  if (rn * rn == n && rd * rd == d) return (Rational(rn, rd), true);
  // √(n/d) = √(n·d)/d, scaled for workDigits of relative precision.
  final scale = _ten.pow(workDigits);
  return (Rational(isqrt(n * d * scale * scale), d * scale), false);
}

/// Real k-th root of x (k ≥ 1), exact when possible.
(Rational, bool) rootRational(Rational x, int k) {
  if (k == 1) return (x, true);
  if (k == 2) return sqrtRational(x);
  final negative = x.signum < 0;
  if (negative && k.isEven) throw const CalcException(CalcErrorKind.domain);
  if (x.signum == 0) return (Rational.zero, true);
  final a = x.abs();
  // Exact check only when the root is cheap to compute.
  if (a.numerator.bitLength + a.denominator.bitLength < 4000) {
    final rn = iroot(a.numerator, k);
    final rd = iroot(a.denominator, k);
    if (rn.pow(k) == a.numerator && rd.pow(k) == a.denominator) {
      final r = Rational(rn, rd);
      return (negative ? -r : r, true);
    }
  }
  final r = expRational(lnRational(a) / Rational.fromInt(k));
  return (negative ? -r : r, false);
}

/// sin and cos of [x] radians, unrounded.
(Rational, Rational) sinCosRational(Rational x) {
  final e = x.signum == 0 ? 0 : decimalExponent(x);
  if (e > 100) throw const CalcException(CalcErrorKind.domain);
  final fx = _Fx(workDigits + (e > 0 ? e : 0) + 10);
  final twoPi = _piFixed(fx) * _two;
  // Reduce into [−π, π].
  var r = fx.of(x) % twoPi;
  if (r > twoPi ~/ _two) r -= twoPi;
  final r2 = fx.mul(r, r);
  var s = BigInt.zero;
  var term = r;
  for (var n = 1; term != BigInt.zero; n += 2) {
    s += term;
    term = -fx.mul(term, r2) ~/ BigInt.from((n + 1) * (n + 2));
  }
  var c = BigInt.zero;
  term = fx.one;
  for (var n = 0; term != BigInt.zero; n += 2) {
    c += term;
    term = -fx.mul(term, r2) ~/ BigInt.from((n + 1) * (n + 2));
  }
  return (fx.toRational(s), fx.toRational(c));
}

/// atan(x) in radians, unrounded.
Rational atanRational(Rational x) {
  final fx = _Fx(workDigits + 10);
  return fx.toRational(_atanFixed(fx.of(x), fx));
}

BigInt _atanFixed(BigInt x, _Fx fx) {
  final negative = x.isNegative;
  var v = x.abs();
  final inverted = v > fx.one;
  if (inverted) v = fx.div(fx.one, v);
  // atan(v) = 2·atan(v / (1 + √(1 + v²))) until v is small.
  var doublings = 0;
  final eighth = fx.one ~/ BigInt.from(8);
  while (v > eighth) {
    v = fx.div(v, fx.one + fx.sqrt(fx.one + fx.mul(v, v)));
    doublings++;
  }
  final v2 = fx.mul(v, v);
  var sum = BigInt.zero;
  var term = v;
  for (var n = 1; term != BigInt.zero; n += 2) {
    final t = term ~/ BigInt.from(n);
    sum += (n ~/ 2).isEven ? t : -t;
    term = fx.mul(term, v2);
  }
  var result = sum << doublings;
  if (inverted) result = _piFixed(fx) ~/ _two - result;
  return negative ? -result : result;
}

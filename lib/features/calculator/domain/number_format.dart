import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:rational/rational.dart';

/// Digit grouping: Indian `12,34,567` or international `1,234,567`.
enum NumberFormatStyle { indian, international }

/// Formats values and expressions for display and copying.
class NumberFormatter {
  const new(this.style);

  final NumberFormatStyle style;

  /// Significant digits shown for a result.
  static const displayDigits = 15;

  /// Results at or above 10^15, or below 10^-6, switch to `1.5E20` notation.
  static const _maxPlainExponent = 14;
  static const _minPlainExponent = -6;
  static const _scientificDigits = 10;

  /// Money: grouped, exactly two decimals, half away from zero:
  /// `12,34,567.50`. Huge amounts fall back to [format].
  String money(Value v) {
    final a = v.r.abs();
    if (a.signum != 0 && decimalExponent(a) > 15) return format(v);
    final digits = _fixedPadded(a, 2);
    final sign = v.r.signum < 0 && digits != '0.00' ? Tok.minus : '';
    return '$sign${_groupNumber(digits)}';
  }

  static String _fixedPadded(Rational a, int decimals) {
    final scaled = (a * pow10(decimals)).round().toString().padLeft(
      decimals + 1,
      '0',
    );
    final cut = scaled.length - decimals;
    return '${scaled.substring(0, cut)}.${scaled.substring(cut)}';
  }

  /// Grouped, rounded, with a typographic minus: `−12,34,567.5`.
  String format(Value v) => _format(v.r, grouped: true, minus: Tok.minus);

  /// Plain ASCII for the clipboard: `-1234567.5`.
  String plain(Value v) => _format(v.r, grouped: false, minus: '-');

  String _format(Rational r, {required bool grouped, required String minus}) {
    if (r.signum == 0) return '0';
    final sign = r.signum < 0 ? minus : '';
    final a = r.abs();
    final e = decimalExponent(roundSignificant(a, displayDigits));
    if (e > _maxPlainExponent || e < _minPlainExponent) {
      return '$sign${_scientific(a)}';
    }
    final decimals = displayDigits - 1 - e;
    final digits = _fixed(a, decimals < 0 ? 0 : decimals);
    return '$sign${grouped ? _groupNumber(digits) : digits}';
  }

  String _scientific(Rational a) {
    final rounded = roundSignificant(a, _scientificDigits);
    final e = decimalExponent(rounded);
    final mantissa = _fixed(rounded * pow10(-e), _scientificDigits - 1);
    return '${mantissa}E$e';
  }

  /// Rounds half away from zero to [decimals] places, trailing zeros removed.
  static String _fixed(Rational a, int decimals) {
    final scaled = (a * pow10(decimals)).round().toString();
    if (decimals == 0) return scaled;
    final padded = scaled.padLeft(decimals + 1, '0');
    final intPart = padded.substring(0, padded.length - decimals);
    final frac = padded
        .substring(padded.length - decimals)
        .replaceFirst(RegExp(r'0+$'), '');
    return frac.isEmpty ? intPart : '$intPart.$frac';
  }

  /// Groups the integer part of a plain number string.
  String _groupNumber(String number) {
    final dot = number.indexOf('.');
    final intPart = dot < 0 ? number : number.substring(0, dot);
    final rest = dot < 0 ? '' : number.substring(dot);
    return '${group(intPart)}$rest';
  }

  /// Inserts separators into a string of digits.
  String group(String digits) {
    if (digits.length <= 3) return digits;
    final head = digits.substring(0, digits.length - 3);
    final tail = digits.substring(digits.length - 3);
    final size = style == NumberFormatStyle.indian ? 2 : 3;
    final groups = <String>[];
    for (var end = head.length; end > 0; end -= size) {
      groups.insert(0, head.substring(end - size < 0 ? 0 : end - size, end));
    }
    return '${groups.join(',')},$tail';
  }

  /// Formats a number token as typed (keeps `5.` and `2E-`).
  String formatNumberToken(String token) {
    final ePos = token.indexOf('E');
    final mantissa = ePos < 0 ? token : token.substring(0, ePos);
    final exponent = ePos < 0 ? '' : token.substring(ePos).replaceAll('-', '−');
    final dot = mantissa.indexOf('.');
    final intPart = dot < 0 ? mantissa : mantissa.substring(0, dot);
    final frac = dot < 0 ? '' : mantissa.substring(dot);
    return '${group(intPart)}$frac$exponent';
  }

  /// The expression as shown on screen.
  String expression(List<String> tokens) {
    final b = StringBuffer();
    for (final t in tokens) {
      if (Tok.isNumber(t)) {
        b.write(formatNumberToken(t));
      } else if (Tok.isValue(t)) {
        final v = parseValueToken(t);
        b.write(v.isNegative ? '(${format(v)})' : format(v));
      } else {
        b.write(Tok.functionDisplay[t] ?? t);
      }
    }
    return b.toString();
  }
}

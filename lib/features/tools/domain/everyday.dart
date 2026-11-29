import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:meta/meta.dart';

/// A calendar date with no time or time zone (avoids DST surprises).
@immutable
class Date implements Comparable<Date> {
  const new(this.year, this.month, this.day);

  factory from(DateTime d) => Date(d.year, d.month, d.day);

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  Date addDays(int days) => Date.from(_utc.add(Duration(days: days)));

  /// Whole days from this date to [other] (negative if [other] is earlier).
  int daysUntil(Date other) => other._utc.difference(_utc).inDays;

  static bool isLeapYear(int y) => y % 4 == 0 && (y % 100 != 0 || y % 400 == 0);

  static int daysInMonth(int year, int month) => switch (month) {
    2 => isLeapYear(year) ? 29 : 28,
    4 || 6 || 9 || 11 => 30,
    _ => 31,
  };

  @override
  int compareTo(Date other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) =>
      other is Date &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${'$month'.padLeft(2, '0')}-${'$day'.padLeft(2, '0')}';
}

/// A calendar span: years, months, days.
@immutable
class Span {
  const new(this.years, this.months, this.days);

  final int years;
  final int months;
  final int days;

  @override
  bool operator ==(Object other) =>
      other is Span &&
      other.years == years &&
      other.months == months &&
      other.days == days;

  @override
  int get hashCode => Object.hash(years, months, days);

  @override
  String toString() => '${years}y ${months}m ${days}d';
}

abstract final class Everyday {
  /// Calendar difference from [from] to [to] (order doesn't matter), the
  /// same way as java.time.Period: whole months first (day clamped to the
  /// month's length), then the remaining days. 31 Jan → 1 Mar = 1 m 1 d.
  static Span span(Date from, Date to) {
    final (a, b) = from.compareTo(to) <= 0 ? (from, to) : (to, from);
    var months = (b.year - a.year) * 12 + (b.month - a.month);
    var days = b.day - a.day;
    if (months > 0 && days < 0) {
      months--;
      days = _plusMonths(a, months).daysUntil(b);
    }
    return Span(months ~/ 12, months % 12, days);
  }

  static Date _plusMonths(Date d, int months) {
    final total = d.year * 12 + (d.month - 1) + months;
    final year = total ~/ 12;
    final month = total % 12 + 1;
    final day = d.day.clamp(1, Date.daysInMonth(year, month));
    return Date(year, month, day);
  }

  /// Age on [today]. Throws if [birth] is in the future.
  static Age age(Date birth, Date today) {
    if (birth.compareTo(today) > 0) {
      throw const CalcException(CalcErrorKind.domain);
    }
    // Next birthday; 29 Feb birthdays fall on 28 Feb in common years.
    Date birthdayIn(int year) => Date(
      year,
      birth.month,
      birth.month == 2 && birth.day == 29 && !Date.isLeapYear(year)
          ? 28
          : birth.day,
    );
    var next = birthdayIn(today.year);
    if (next.compareTo(today) < 0) next = birthdayIn(today.year + 1);
    return Age(
      span: span(birth, today),
      totalDays: birth.daysUntil(today),
      daysToNextBirthday: today.daysUntil(next),
    );
  }

  /// Body-mass index: kg / m².
  static Bmi bmi({required Value weightKg, required Value heightCm}) {
    if (weightKg.isNegative || weightKg.isZero || heightCm.isNegative) {
      throw const CalcException(CalcErrorKind.domain);
    }
    final m = heightCm / Value.fromInt(100);
    final value = weightKg / (m * m);
    return Bmi(value: value, category: BmiCategory.of(value));
  }
}

@immutable
class Age {
  const new({
    required this.span,
    required this.totalDays,
    required this.daysToNextBirthday,
  });

  final Span span;
  final int totalDays;

  /// 0 on the birthday itself.
  final int daysToNextBirthday;
}

/// WHO adult categories.
enum BmiCategory {
  underweight,
  normal,
  overweight,
  obese;

  static BmiCategory of(Value bmi) {
    final r = bmi.r.toDouble();
    if (r < 18.5) return underweight;
    if (r < 25) return normal;
    if (r < 30) return overweight;
    return obese;
  }
}

@immutable
class Bmi {
  const new({required this.value, required this.category});

  final Value value;
  final BmiCategory category;
}

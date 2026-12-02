import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/tools/domain/everyday.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

Value v(String s) => Value(Rational.parse(s));

void main() {
  group('Date', () {
    test('leap years', () {
      expect(Date.isLeapYear(2024), isTrue);
      expect(Date.isLeapYear(2100), isFalse);
      expect(Date.isLeapYear(2000), isTrue);
      expect(Date.daysInMonth(2025, 2), 28);
      expect(Date.daysInMonth(2024, 2), 29);
      expect(Date.daysInMonth(2025, 4), 30);
      expect(Date.daysInMonth(2025, 12), 31);
    });

    test('add days and count days (across DST and leap days)', () {
      expect(const Date(2024, 2, 28).addDays(1), const Date(2024, 2, 29));
      expect(const Date(2025, 12, 31).addDays(1), const Date(2026, 1, 1));
      expect(const Date(2026, 3, 1).addDays(-1), const Date(2026, 2, 28));
      expect(const Date(2026, 1, 1).daysUntil(const Date(2027, 1, 1)), 365);
      expect(const Date(2024, 1, 1).daysUntil(const Date(2025, 1, 1)), 366);
      expect(const Date(2026, 3, 1).daysUntil(const Date(2026, 2, 1)), -28);
      expect(
        Date.from(DateTime(2026, 11, 29, 23, 59)),
        const Date(2026, 11, 29),
      );
    });

    test('equality, ordering and text', () {
      expect(const Date(2026, 1, 2).hashCode, const Date(2026, 1, 2).hashCode);
      expect(const Date(2026, 1, 2).compareTo(const Date(2026, 1, 3)), -1);
      expect(const Date(2026, 1, 2).toString(), '2026-01-02');
    });
  });

  group('span', () {
    final cases = <(Date, Date, Span)>[
      (
        const Date(2000, 1, 15),
        const Date(2026, 11, 29),
        const Span(26, 10, 14),
      ),
      (const Date(2026, 1, 31), const Date(2026, 3, 1), const Span(0, 1, 1)),
      (const Date(2025, 12, 25), const Date(2026, 1, 5), const Span(0, 0, 11)),
      (const Date(2026, 5, 5), const Date(2026, 5, 5), const Span(0, 0, 0)),
      (const Date(2024, 2, 29), const Date(2025, 2, 28), const Span(0, 11, 30)),
    ];
    for (final (a, b, expected) in cases) {
      test('$a → $b = $expected', () {
        expect(Everyday.span(a, b), expected);
        expect(Everyday.span(b, a), expected, reason: 'order-independent');
      });
    }
    test('Span equality', () {
      expect(const Span(1, 2, 3).hashCode, const Span(1, 2, 3).hashCode);
    });
  });

  group('age', () {
    test('typical', () {
      final a = Everyday.age(const Date(1990, 8, 15), const Date(2026, 11, 29));
      expect(a.span, const Span(36, 3, 14));
      expect(a.totalDays, 13255);
      expect(a.daysToNextBirthday, 259);
    });

    test('on the birthday', () {
      final a = Everyday.age(
        const Date(2000, 11, 29),
        const Date(2026, 11, 29),
      );
      expect(a.span, const Span(26, 0, 0));
      expect(a.daysToNextBirthday, 0);
    });

    test('29 February birthday in a common year falls on 28 February', () {
      final a = Everyday.age(const Date(2004, 2, 29), const Date(2026, 1, 1));
      expect(a.daysToNextBirthday, 58); // 1 Jan → 28 Feb 2026
    });

    test('future birth date is rejected', () {
      expect(
        () => Everyday.age(const Date(2030, 1, 1), const Date(2026, 1, 1)),
        throwsA(isA<CalcException>()),
      );
    });
  });

  group('BMI', () {
    const fmt = NumberFormatter(NumberFormatStyle.international);
    test('70 kg, 175 cm → 22.9 normal', () {
      final b = Everyday.bmi(weightKg: v('70'), heightCm: v('175'));
      expect(fmt.money(b.value), '22.86');
      expect(b.category, BmiCategory.normal);
    });

    test('category boundaries (WHO)', () {
      expect(BmiCategory.of(v('18.49')), BmiCategory.underweight);
      expect(BmiCategory.of(v('18.5')), BmiCategory.normal);
      expect(BmiCategory.of(v('25')), BmiCategory.overweight);
      expect(BmiCategory.of(v('30')), BmiCategory.obese);
    });

    test('bad input', () {
      expect(
        () => Everyday.bmi(weightKg: Value.zero, heightCm: v('170')),
        throwsA(isA<CalcException>()),
      );
      expect(
        () => Everyday.bmi(weightKg: v('60'), heightCm: Value.zero),
        throwsA(isA<CalcException>()),
      );
    });
  });
}

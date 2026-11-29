import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/tools/domain/finance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

Value v(String s) => Value(Rational.parse(s));
const _in = NumberFormatter(NumberFormatStyle.indian);
String money(Value x) => _in.money(x);

Matcher throwsDomain() => throwsA(
  isA<CalcException>().having((e) => e.kind, 'kind', CalcErrorKind.domain),
);

/// Golden values: published bank / fund calculator results, re-derived with
/// Python's 50-digit Decimal (see the M3 PR description).
void main() {
  group('EMI (golden)', () {
    final loan = Finance.emi(
      principal: v('1000000'),
      annualRatePercent: v('8.5'),
      months: 240,
    );

    test('₹10 lakh, 8.5%, 20 years → ₹8,678.23 a month', () {
      expect(money(loan.emi), '8,678.23');
      expect(money(loan.totalInterest), '10,82,775.76');
      expect(money(loan.totalPayment), '20,82,775.76');
    });

    test(
      'first month splits into ₹7,083.33 interest + ₹1,594.90 principal',
      () {
        final m1 = loan.schedule.first;
        expect(money(m1.interest), '7,083.33');
        expect(money(m1.principal), '1,594.90');
      },
    );

    test('schedule ends at exactly zero and adds up', () {
      expect(loan.schedule, hasLength(240));
      expect(loan.schedule.last.balance.isZero, isTrue);
      final paid = loan.schedule
          .map((r) => r.principal)
          .reduce((a, b) => a + b);
      expect(money(paid), '10,00,000.00');
    });

    test('yearly summary', () {
      final years = loan.yearly;
      expect(years, hasLength(20));
      expect(years.first.month, 1);
      expect(money(years.first.payment), '1,04,138.79');
      expect(years.last.balance.isZero, isTrue);
    });

    test('0% interest divides evenly', () {
      final l = Finance.emi(
        principal: v('1200'),
        annualRatePercent: Value.zero,
        months: 12,
      );
      expect(money(l.emi), '100.00');
      expect(l.totalInterest.isZero, isTrue);
    });

    test('rejects bad input', () {
      expect(
        () => Finance.emi(
          principal: v('-1'),
          annualRatePercent: v('8'),
          months: 12,
        ),
        throwsDomain(),
      );
      expect(
        () => Finance.emi(
          principal: v('1'),
          annualRatePercent: v('8'),
          months: 0,
        ),
        throwsDomain(),
      );
    });
  });

  group('GST', () {
    test('exclusive: 1,000 + 18% = 1,180 (CGST 90 + SGST 90)', () {
      final g = Finance.gst(
        amount: v('1000'),
        ratePercent: v('18'),
        inclusive: false,
      );
      expect(money(g.tax), '180.00');
      expect(money(g.total), '1,180.00');
      expect(money(g.cgst), '90.00');
      expect(money(g.sgst), '90.00');
    });

    test('inclusive: 1,180 at 18% has base 1,000', () {
      final g = Finance.gst(
        amount: v('1180'),
        ratePercent: v('18'),
        inclusive: true,
      );
      expect(money(g.base), '1,000.00');
      expect(money(g.tax), '180.00');
      expect(money(g.total), '1,180.00');
    });

    test('inclusive 5%: 100 → base 95.24, tax 4.76', () {
      final g = Finance.gst(
        amount: v('100'),
        ratePercent: v('5'),
        inclusive: true,
      );
      expect(money(g.base), '95.24');
      expect(money(g.tax), '4.76');
    });
  });

  group('discount and tip', () {
    test('2,000 with 20% then extra 10% → 1,440, saved 560', () {
      final d = Finance.discount(
        price: v('2000'),
        discountPercent: v('20'),
        extraPercent: v('10'),
      );
      expect(money(d.finalPrice), '1,440.00');
      expect(money(d.saved), '560.00');
      final single = Finance.discount(
        price: v('999'),
        discountPercent: v('50'),
      );
      expect(money(single.finalPrice), '499.50');
    });

    test('bill 2,450, tip 10%, 4 people → 673.75 each', () {
      final t = Finance.tip(bill: v('2450'), tipPercent: v('10'), people: 4);
      expect(money(t.tip), '245.00');
      expect(money(t.total), '2,695.00');
      expect(money(t.perPerson), '673.75');
      expect(
        () => Finance.tip(bill: v('1'), tipPercent: v('1'), people: 0),
        throwsDomain(),
      );
    });
  });

  group('SIP (golden)', () {
    test('₹5,000 a month, 12%, 10 years → ₹11,61,695.38', () {
      final g = Finance.sip(
        monthly: v('5000'),
        annualReturnPercent: v('12'),
        months: 120,
      );
      expect(money(g.invested), '6,00,000.00');
      expect(money(g.maturity), '11,61,695.38');
      expect(money(g.gain), '5,61,695.38');
    });

    test('0% return is just the total invested', () {
      final g = Finance.sip(
        monthly: v('100'),
        annualReturnPercent: Value.zero,
        months: 12,
      );
      expect(money(g.maturity), '1,200.00');
    });

    test('rejects bad tenure', () {
      expect(
        () => Finance.sip(
          monthly: v('1'),
          annualReturnPercent: v('1'),
          months: 0,
        ),
        throwsDomain(),
      );
    });
  });

  group('FD and interest (golden)', () {
    test('₹1 lakh, 7%, 1 year, quarterly → ₹1,07,185.90', () {
      final g = Finance.compound(
        principal: v('100000'),
        annualRatePercent: v('7'),
        years: Value.one,
      );
      expect(money(g.maturity), '1,07,185.90');
    });

    test('₹1 lakh, 7.5%, 5 years, quarterly → ₹1,44,994.80', () {
      final g = Finance.compound(
        principal: v('100000'),
        annualRatePercent: v('7.5'),
        years: v('5'),
      );
      expect(money(g.maturity), '1,44,994.80');
    });

    test('fractional years: 1.5 years yearly compounding', () {
      final g = Finance.compound(
        principal: v('10000'),
        annualRatePercent: v('10'),
        years: v('1.5'),
        perYear: 1,
      );
      // 10000 × 1.1^1.5
      expect(money(g.maturity), '11,536.90');
    });

    test('compound interest: 10,000 at 10% for 2 years yearly → 2,100', () {
      final g = Finance.compound(
        principal: v('10000'),
        annualRatePercent: v('10'),
        years: v('2'),
        perYear: 1,
      );
      expect(money(g.gain), '2,100.00');
    });

    test('simple interest: 10,000 at 10% for 2 years → 2,000', () {
      final g = Finance.simple(
        principal: v('10000'),
        annualRatePercent: v('10'),
        years: v('2'),
      );
      expect(money(g.gain), '2,000.00');
    });

    test('rejects bad compounding', () {
      expect(
        () => Finance.compound(
          principal: v('1'),
          annualRatePercent: v('1'),
          years: v('1'),
          perYear: 0,
        ),
        throwsDomain(),
      );
    });
  });

  group('RD (golden)', () {
    test('₹1,000 a month, 7%, 12 months, quarterly → ₹12,462.13', () {
      final g = Finance.recurring(
        monthly: v('1000'),
        annualRatePercent: v('7'),
        months: 12,
      );
      expect(money(g.invested), '12,000.00');
      expect(money(g.maturity), '12,462.13');
    });

    test('0% and bad tenure', () {
      final g = Finance.recurring(
        monthly: v('500'),
        annualRatePercent: Value.zero,
        months: 6,
      );
      expect(money(g.maturity), '3,000.00');
      expect(
        () => Finance.recurring(
          monthly: v('1'),
          annualRatePercent: v('1'),
          months: 0,
        ),
        throwsDomain(),
      );
    });
  });

  group('% change', () {
    test('values', () {
      expect(money(Finance.percentChange(v('80'), v('100'))!), '25.00');
      expect(money(Finance.percentChange(v('100'), v('80'))!), '−20.00');
      expect(Finance.percentChange(Value.zero, v('5')), isNull);
    });
  });

  group('money format', () {
    test('rounding and grouping', () {
      const intl = NumberFormatter(NumberFormatStyle.international);
      expect(intl.money(v('1234567.005')), '1,234,567.01');
      expect(intl.money(v('0.004')), '0.00');
      expect(intl.money(v('-0.004')), '0.00', reason: 'no "−0.00"');
      expect(intl.money(v('-12.5')), '−12.50');
      expect(intl.money(v('1E20')), '1E20');
    });
  });
}

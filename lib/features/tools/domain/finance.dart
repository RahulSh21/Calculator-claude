import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:meta/meta.dart';

/// Financial formulas as used by Indian banks and fund calculators.
///
/// Everything is computed on [Value]s (exact where possible) and only rounded
/// for display, so totals add up to the paisa.
abstract final class Finance {
  static final Value _hundred = Value.fromInt(100);
  static final Value _twelveHundred = Value.fromInt(1200);

  static void _requirePositive(Iterable<Value> values) {
    for (final v in values) {
      if (v.isNegative) throw const CalcException(CalcErrorKind.domain);
    }
  }

  // ------------------------------------------------------------------- EMI

  /// Reducing-balance loan: EMI = P·i·(1+i)ⁿ / ((1+i)ⁿ − 1), i = rate/12/100.
  static Loan emi({
    required Value principal,
    required Value annualRatePercent,
    required int months,
  }) {
    _requirePositive([principal, annualRatePercent]);
    if (months <= 0 || months > 600) {
      throw const CalcException(CalcErrorKind.domain);
    }
    final n = Value.fromInt(months);
    final i = annualRatePercent / _twelveHundred;
    final Value emi;
    if (i.isZero) {
      emi = principal / n;
    } else {
      final f = CalcMath.power(Value.one + i, n);
      emi = principal * i * f / (f - Value.one);
    }

    final schedule = <AmortizationRow>[];
    var balance = principal;
    for (var m = 1; m <= months; m++) {
      final interest = balance * i;
      final principalPart = m == months ? balance : emi - interest;
      balance = balance - principalPart;
      schedule.add(
        AmortizationRow(
          month: m,
          payment: principalPart + interest,
          principal: principalPart,
          interest: interest,
          balance: balance,
        ),
      );
    }
    final total = emi * n;
    return Loan(
      emi: emi,
      totalPayment: total,
      totalInterest: total - principal,
      schedule: schedule,
    );
  }

  // ------------------------------------------------------------------- GST

  /// GST on [amount] at [ratePercent]. When [inclusive], [amount] already
  /// contains the tax (base = amount × 100 / (100 + rate)).
  static Gst gst({
    required Value amount,
    required Value ratePercent,
    required bool inclusive,
  }) {
    _requirePositive([amount, ratePercent]);
    final Value base;
    final Value tax;
    if (inclusive) {
      base = amount * _hundred / (_hundred + ratePercent);
      tax = amount - base;
    } else {
      base = amount;
      tax = amount * ratePercent / _hundred;
    }
    final half = tax / Value.fromInt(2);
    return Gst(base: base, tax: tax, total: base + tax, cgst: half, sgst: half);
  }

  // -------------------------------------------------------------- discount

  /// Price after [discountPercent], then an optional [extraPercent] on top.
  static Discount discount({
    required Value price,
    required Value discountPercent,
    Value? extraPercent,
  }) {
    _requirePositive([price, discountPercent, ?extraPercent]);
    var finalPrice = price * (Value.one - discountPercent / _hundred);
    if (extraPercent != null) {
      finalPrice = finalPrice * (Value.one - extraPercent / _hundred);
    }
    return Discount(finalPrice: finalPrice, saved: price - finalPrice);
  }

  // ---------------------------------------------------------------- tip

  static Tip tip({
    required Value bill,
    required Value tipPercent,
    required int people,
  }) {
    _requirePositive([bill, tipPercent]);
    if (people < 1) throw const CalcException(CalcErrorKind.domain);
    final tip = bill * tipPercent / _hundred;
    final total = bill + tip;
    return Tip(
      tip: tip,
      total: total,
      perPerson: total / Value.fromInt(people),
    );
  }

  // ---------------------------------------------------------------- SIP

  /// Monthly SIP at the start of each month (as fund-house calculators do):
  /// FV = P × ((1+i)ⁿ − 1) / i × (1+i), i = annual return / 12 / 100.
  static Growth sip({
    required Value monthly,
    required Value annualReturnPercent,
    required int months,
  }) {
    _requirePositive([monthly, annualReturnPercent]);
    if (months <= 0 || months > 1200) {
      throw const CalcException(CalcErrorKind.domain);
    }
    final n = Value.fromInt(months);
    final i = annualReturnPercent / _twelveHundred;
    final invested = monthly * n;
    final Value value;
    if (i.isZero) {
      value = invested;
    } else {
      final f = CalcMath.power(Value.one + i, n);
      value = monthly * (f - Value.one) / i * (Value.one + i);
    }
    return Growth(invested: invested, maturity: value);
  }

  // ---------------------------------------------------------------- FD

  /// Fixed deposit / compound interest:
  /// A = P (1 + r / (100·m))^(m·t), m = compounding periods per year.
  static Growth compound({
    required Value principal,
    required Value annualRatePercent,
    required Value years,
    int perYear = 4,
  }) {
    _requirePositive([principal, annualRatePercent, years]);
    if (perYear < 1) throw const CalcException(CalcErrorKind.domain);
    final m = Value.fromInt(perYear);
    final amount =
        principal *
        CalcMath.power(
          Value.one + annualRatePercent / (_hundred * m),
          m * years,
        );
    return Growth(invested: principal, maturity: amount);
  }

  /// Simple interest: I = P·r·t / 100.
  static Growth simple({
    required Value principal,
    required Value annualRatePercent,
    required Value years,
  }) {
    _requirePositive([principal, annualRatePercent, years]);
    final interest = principal * annualRatePercent * years / _hundred;
    return Growth(invested: principal, maturity: principal + interest);
  }

  // ---------------------------------------------------------------- RD

  /// Recurring deposit with quarterly compounding (Indian bank convention):
  /// each monthly instalment k grows by (1 + r/400)^((n − k + 1) / 3).
  static Growth recurring({
    required Value monthly,
    required Value annualRatePercent,
    required int months,
  }) {
    _requirePositive([monthly, annualRatePercent]);
    if (months <= 0 || months > 1200) {
      throw const CalcException(CalcErrorKind.domain);
    }
    final invested = monthly * Value.fromInt(months);
    if (annualRatePercent.isZero) {
      return Growth(invested: invested, maturity: invested);
    }
    // Monthly growth factor q = (1 + r/400)^(1/3); sum of a geometric series.
    final q = CalcMath.power(
      Value.one + annualRatePercent / Value.fromInt(400),
      Value.one / Value.fromInt(3),
    );
    final qn = CalcMath.power(q, Value.fromInt(months));
    final maturity = monthly * q * (qn - Value.one) / (q - Value.one);
    return Growth(invested: invested, maturity: maturity);
  }

  // ------------------------------------------------------------ % change

  /// (new − old) / old × 100. Null when [from] is zero.
  static Value? percentChange(Value from, Value to) =>
      from.isZero ? null : (to - from) / from * _hundred;
}

@immutable
class Loan {
  const new({
    required this.emi,
    required this.totalPayment,
    required this.totalInterest,
    required this.schedule,
  });

  final Value emi;
  final Value totalPayment;
  final Value totalInterest;
  final List<AmortizationRow> schedule;

  /// The schedule summed per year (12 months each, last year may be shorter).
  List<AmortizationRow> get yearly => [
    for (var start = 0; start < schedule.length; start += 12)
      () {
        final rows = schedule.skip(start).take(12).toList();
        return AmortizationRow(
          month: start ~/ 12 + 1,
          payment: rows.map((r) => r.payment).reduce((a, b) => a + b),
          principal: rows.map((r) => r.principal).reduce((a, b) => a + b),
          interest: rows.map((r) => r.interest).reduce((a, b) => a + b),
          balance: rows.last.balance,
        );
      }(),
  ];
}

@immutable
class AmortizationRow {
  const new({
    required this.month,
    required this.payment,
    required this.principal,
    required this.interest,
    required this.balance,
  });

  /// Month number (or year number in [Loan.yearly]).
  final int month;
  final Value payment;
  final Value principal;
  final Value interest;
  final Value balance;
}

@immutable
class Gst {
  const new({
    required this.base,
    required this.tax,
    required this.total,
    required this.cgst,
    required this.sgst,
  });

  final Value base;
  final Value tax;
  final Value total;
  final Value cgst;
  final Value sgst;
}

@immutable
class Discount {
  const new({required this.finalPrice, required this.saved});

  final Value finalPrice;
  final Value saved;
}

@immutable
class Tip {
  const new({required this.tip, required this.total, required this.perPerson});

  final Value tip;
  final Value total;
  final Value perPerson;
}

@immutable
class Growth {
  const new({required this.invested, required this.maturity});

  final Value invested;
  final Value maturity;
  Value get gain => maturity - invested;
}

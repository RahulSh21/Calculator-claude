import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/tools/domain/finance.dart';
import 'package:calculator/features/tools/presentation/tool_widgets.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [f], returning null for missing / invalid input instead of throwing.
T? attempt<T>(T Function() f) {
  try {
    return f();
  } on CalcException {
    return null;
  } on _Missing {
    return null;
  }
}

class _Missing implements Exception {
  const new();
}

/// The parsed number for [key], or throws [_Missing] (caught by [attempt]).
Value _num(WidgetRef ref, String key, String fallback) =>
    parseNumber(inputOf(ref, key, fallback)) ?? (throw const _Missing());

int _count(WidgetRef ref, String key, String fallback) =>
    parseCount(inputOf(ref, key, fallback)) ?? (throw const _Missing());

// ------------------------------------------------------------------- EMI

class EmiPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<EmiPage> createState() => _EmiPageState();
}

class _EmiPageState extends ConsumerState<EmiPage> {
  bool _monthly = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final inYears = inputOf(ref, 'emi.unit', 'years') == 'years';
    final loan = attempt(() {
      final tenure = _num(ref, 'emi.tenure', '20');
      final months = inYears ? tenure * Value.fromInt(12) : tenure;
      if (!months.isInteger) throw const _Missing();
      return Finance.emi(
        principal: _num(ref, 'emi.amount', '1000000'),
        annualRatePercent: _num(ref, 'emi.rate', '8.5'),
        months: months.r.numerator.toInt(),
      );
    });
    final rows = loan == null
        ? const <AmortizationRow>[]
        : (_monthly ? loan.schedule : loan.yearly);
    final theme = Theme.of(context);

    return ToolScaffold(
      title: l.toolEmi,
      children: [
        NumberField(
          inputKey: 'emi.amount',
          label: l.loanAmount,
          fallback: '1000000',
        ),
        NumberField(
          inputKey: 'emi.rate',
          label: l.interestRate,
          fallback: '8.5',
        ),
        Row(
          children: [
            Expanded(
              child: NumberField(
                inputKey: 'emi.tenure',
                label: l.tenure,
                fallback: '20',
              ),
            ),
            const SizedBox(width: 12),
            ChoiceField(
              inputKey: 'emi.unit',
              fallback: 'years',
              options: {'years': l.unitYears, 'months': l.unitMonths},
            ),
          ],
        ),
        ResultCard(
          rows: [
            ResultRow(l.monthlyEmi, _m(fmt.money, loan?.emi), big: true),
            ResultRow(l.totalInterest, _m(fmt.money, loan?.totalInterest)),
            ResultRow(l.totalPayment, _m(fmt.money, loan?.totalPayment)),
          ],
        ),
        if (loan != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(l.schedule, style: theme.textTheme.titleMedium),
          ),
          SwitchListTile(
            key: const Key('emi_monthly'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.showMonthly),
            value: _monthly,
            onChanged: (v) => setState(() => _monthly = v),
          ),
          _ScheduleRow(
            cells: [
              if (_monthly) l.colMonth else l.colYear,
              l.colPrincipal,
              l.colInterest,
              l.colBalance,
            ],
            header: true,
          ),
          for (final r in rows)
            _ScheduleRow(
              cells: [
                '${r.month}',
                fmt.money(r.principal),
                fmt.money(r.interest),
                fmt.money(r.balance),
              ],
            ),
        ],
      ],
    );
  }
}

String? _m(String Function(Value) f, Value? v) => v == null ? null : f(v);

class _ScheduleRow extends StatelessWidget {
  const new({required this.cells, this.header = false});

  final List<String> cells;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = header
        ? theme.textTheme.labelMedium
        : theme.textTheme.bodySmall;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 44, child: Text(cells[0], style: style)),
            for (final c in cells.skip(1))
              Expanded(
                child: Text(
                  c,
                  textAlign: TextAlign.end,
                  style: style,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- GST

class GstPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final inclusive = inputOf(ref, 'gst.mode', 'add') == 'remove';
    final g = attempt(
      () => Finance.gst(
        amount: _num(ref, 'gst.amount', '1000'),
        ratePercent: _num(ref, 'gst.rate', '18'),
        inclusive: inclusive,
      ),
    );
    return ToolScaffold(
      title: l.toolGst,
      children: [
        ChoiceField(
          inputKey: 'gst.mode',
          fallback: 'add',
          options: {'add': l.gstAdd, 'remove': l.gstRemove},
        ),
        NumberField(inputKey: 'gst.amount', label: l.amount, fallback: '1000'),
        NumberField(inputKey: 'gst.rate', label: l.gstRate, fallback: '18'),
        const QuickPicks(
          inputKey: 'gst.rate',
          values: ['3', '5', '12', '18', '28', '40'],
        ),
        ResultCard(
          rows: [
            ResultRow(l.baseAmount, _m(fmt.money, g?.base)),
            ResultRow(l.cgst, _m(fmt.money, g?.cgst)),
            ResultRow(l.sgst, _m(fmt.money, g?.sgst)),
            ResultRow(l.gstAmount, _m(fmt.money, g?.tax)),
            ResultRow(l.totalAmount, _m(fmt.money, g?.total), big: true),
          ],
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- discount

class DiscountPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final d = attempt(
      () => Finance.discount(
        price: _num(ref, 'discount.price', '2000'),
        discountPercent: _num(ref, 'discount.pct', '20'),
        extraPercent: parseNumber(inputOf(ref, 'discount.extra', '')),
      ),
    );
    return ToolScaffold(
      title: l.toolDiscount,
      children: [
        NumberField(
          inputKey: 'discount.price',
          label: l.price,
          fallback: '2000',
        ),
        NumberField(
          inputKey: 'discount.pct',
          label: l.discountPct,
          fallback: '20',
        ),
        NumberField(
          inputKey: 'discount.extra',
          label: l.extraDiscountPct,
          fallback: '',
        ),
        ResultCard(
          rows: [
            ResultRow(l.finalPrice, _m(fmt.money, d?.finalPrice), big: true),
            ResultRow(l.youSave, _m(fmt.money, d?.saved)),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- tip

class TipPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final t = attempt(
      () => Finance.tip(
        bill: _num(ref, 'tip.bill', '2450'),
        tipPercent: _num(ref, 'tip.pct', '10'),
        people: _count(ref, 'tip.people', '4'),
      ),
    );
    return ToolScaffold(
      title: l.toolTip,
      children: [
        NumberField(inputKey: 'tip.bill', label: l.bill, fallback: '2450'),
        NumberField(inputKey: 'tip.pct', label: l.tipPct, fallback: '10'),
        const QuickPicks(
          inputKey: 'tip.pct',
          values: ['0', '5', '10', '15', '20'],
        ),
        NumberField(inputKey: 'tip.people', label: l.people, fallback: '4'),
        ResultCard(
          rows: [
            ResultRow(l.perPerson, _m(fmt.money, t?.perPerson), big: true),
            ResultRow(l.tipAmount, _m(fmt.money, t?.tip)),
            ResultRow(l.totalAmount, _m(fmt.money, t?.total)),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- SIP

class SipPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final g = attempt(
      () => Finance.sip(
        monthly: _num(ref, 'sip.monthly', '5000'),
        annualReturnPercent: _num(ref, 'sip.rate', '12'),
        months: _count(ref, 'sip.years', '10') * 12,
      ),
    );
    return ToolScaffold(
      title: l.toolSip,
      children: [
        NumberField(
          inputKey: 'sip.monthly',
          label: l.monthlyInvestment,
          fallback: '5000',
        ),
        NumberField(
          inputKey: 'sip.rate',
          label: l.expectedReturn,
          fallback: '12',
        ),
        NumberField(
          inputKey: 'sip.years',
          label: l.periodYears,
          fallback: '10',
        ),
        _GrowthCard(growth: g, gainLabel: l.estimatedReturns),
      ],
    );
  }
}

class _GrowthCard extends ConsumerWidget {
  const new({required this.growth, required this.gainLabel});

  final Growth? growth;
  final String gainLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    return ResultCard(
      rows: [
        ResultRow(l.invested, _m(fmt.money, growth?.invested)),
        ResultRow(gainLabel, _m(fmt.money, growth?.gain)),
        ResultRow(l.totalValue, _m(fmt.money, growth?.maturity), big: true),
      ],
    );
  }
}

Map<String, String> _compoundingOptions(AppLocalizations l) => {
  '1': l.compYearly,
  '2': l.compHalfYearly,
  '4': l.compQuarterly,
  '12': l.compMonthly,
};

// -------------------------------------------------------------------- FD

class FdPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final g = attempt(() {
      final years = _num(ref, 'fd.years', '1');
      final months = parseNumber(inputOf(ref, 'fd.months', '0')) ?? Value.zero;
      return Finance.compound(
        principal: _num(ref, 'fd.amount', '100000'),
        annualRatePercent: _num(ref, 'fd.rate', '7'),
        years: years + months / Value.fromInt(12),
        perYear: int.parse(inputOf(ref, 'fd.comp', '4')),
      );
    });
    return ToolScaffold(
      title: l.toolFd,
      children: [
        NumberField(
          inputKey: 'fd.amount',
          label: l.depositAmount,
          fallback: '100000',
        ),
        NumberField(inputKey: 'fd.rate', label: l.interestRate, fallback: '7'),
        Row(
          children: [
            Expanded(
              child: NumberField(
                inputKey: 'fd.years',
                label: l.unitYears,
                fallback: '1',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: NumberField(
                inputKey: 'fd.months',
                label: l.unitMonths,
                fallback: '0',
              ),
            ),
          ],
        ),
        Text(l.compounding),
        ChoiceField(
          inputKey: 'fd.comp',
          fallback: '4',
          options: _compoundingOptions(l),
        ),
        _GrowthCard(growth: g, gainLabel: l.interestEarned),
      ],
    );
  }
}

// -------------------------------------------------------------------- RD

class RdPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final g = attempt(
      () => Finance.recurring(
        monthly: _num(ref, 'rd.monthly', '1000'),
        annualRatePercent: _num(ref, 'rd.rate', '7'),
        months: _count(ref, 'rd.months', '12'),
      ),
    );
    return ToolScaffold(
      title: l.toolRd,
      children: [
        NumberField(
          inputKey: 'rd.monthly',
          label: l.monthlyDeposit,
          fallback: '1000',
        ),
        NumberField(inputKey: 'rd.rate', label: l.interestRate, fallback: '7'),
        NumberField(
          inputKey: 'rd.months',
          label: l.periodMonths,
          fallback: '12',
        ),
        _GrowthCard(growth: g, gainLabel: l.interestEarned),
      ],
    );
  }
}

// -------------------------------------------------------------- interest

class InterestPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final compound = inputOf(ref, 'interest.mode', 'simple') == 'compound';
    final g = attempt(() {
      final p = _num(ref, 'interest.principal', '10000');
      final r = _num(ref, 'interest.rate', '10');
      final t = _num(ref, 'interest.years', '2');
      return compound
          ? Finance.compound(
              principal: p,
              annualRatePercent: r,
              years: t,
              perYear: int.parse(inputOf(ref, 'interest.comp', '1')),
            )
          : Finance.simple(principal: p, annualRatePercent: r, years: t);
    });
    return ToolScaffold(
      title: l.toolInterest,
      children: [
        ChoiceField(
          inputKey: 'interest.mode',
          fallback: 'simple',
          options: {'simple': l.simpleInterest, 'compound': l.compoundInterest},
        ),
        NumberField(
          inputKey: 'interest.principal',
          label: l.principalAmount,
          fallback: '10000',
        ),
        NumberField(
          inputKey: 'interest.rate',
          label: l.interestRate,
          fallback: '10',
        ),
        NumberField(
          inputKey: 'interest.years',
          label: l.timeYears,
          fallback: '2',
        ),
        if (compound) ...[
          Text(l.compounding),
          ChoiceField(
            inputKey: 'interest.comp',
            fallback: '1',
            options: _compoundingOptions(l),
          ),
        ],
        _GrowthCard(growth: g, gainLabel: l.interestEarned),
      ],
    );
  }
}

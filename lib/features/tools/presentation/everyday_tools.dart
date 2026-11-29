import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/tools/domain/everyday.dart';
import 'package:calculator/features/tools/domain/finance.dart';
import 'package:calculator/features/tools/presentation/money_tools.dart';
import 'package:calculator/features/tools/presentation/tool_widgets.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Today's date; overridable in tests.
final todayProvider = Provider<Date>((ref) => Date.from(DateTime.now()));

String _int(int n) => NumberFormat.decimalPattern().format(n);

// ------------------------------------------------------------------- age

/// Dates of birth are kept in memory only, never saved to the phone.
class AgePage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AgePage> createState() => _AgePageState();
}

class _AgePageState extends ConsumerState<AgePage> {
  Date? _birth;
  Date? _on;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final asOf = _on ?? today;
    final age = switch (_birth) {
      final Date birth => attempt(() => Everyday.age(birth, asOf)),
      null => null,
    };
    return ToolScaffold(
      title: l.toolAge,
      children: [
        DateField(
          fieldKey: const Key('age_birth'),
          label: l.dateOfBirth,
          value: _birth,
          onChanged: (d) => setState(() => _birth = d),
        ),
        DateField(
          fieldKey: const Key('age_on'),
          label: l.ageOn,
          value: asOf,
          onChanged: (d) => setState(() => _on = d),
        ),
        ResultCard(
          rows: [
            ResultRow(
              l.unitYears,
              age == null ? null : '${age.span.years}',
              big: true,
            ),
            ResultRow(l.unitMonths, age == null ? null : '${age.span.months}'),
            ResultRow(l.unitDays, age == null ? null : '${age.span.days}'),
            ResultRow(l.totalDays, age == null ? null : _int(age.totalDays)),
            ResultRow(
              l.nextBirthday,
              age == null ? null : '${age.daysToNextBirthday}',
            ),
          ],
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- dates

class DatesPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<DatesPage> createState() => _DatesPageState();
}

class _DatesPageState extends ConsumerState<DatesPage> {
  Date? _from;
  Date? _to;
  Date? _start;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final from = _from ?? today;
    final to = _to ?? today.addDays(30);
    final start = _start ?? today;
    final days = from.daysUntil(to);
    final span = Everyday.span(from, to);
    final add = parseNumber(inputOf(ref, 'dates.add', '100'));
    final result =
        add != null && add.isInteger && add.r.abs() < Value.fromInt(1000000).r
        ? start.addDays(add.r.numerator.toInt())
        : null;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String fmtDate(Date d) =>
        DateFormat.yMMMEd(locale).format(DateTime(d.year, d.month, d.day));

    return ToolScaffold(
      title: l.toolDates,
      children: [
        DateField(
          fieldKey: const Key('dates_from'),
          label: l.fromDate,
          value: from,
          onChanged: (d) => setState(() => _from = d),
        ),
        DateField(
          fieldKey: const Key('dates_to'),
          label: l.toDate,
          value: to,
          onChanged: (d) => setState(() => _to = d),
        ),
        ResultCard(
          rows: [
            ResultRow(l.daysBetween, _int(days), big: true),
            ResultRow(l.weeks, '${days.abs() ~/ 7} + ${days.abs() % 7}'),
            ResultRow(
              '${l.unitYears} · ${l.unitMonths} · ${l.unitDays}',
              '${span.years} · ${span.months} · ${span.days}',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(l.addDays, style: Theme.of(context).textTheme.titleMedium),
        DateField(
          fieldKey: const Key('dates_start'),
          label: l.startDate,
          value: start,
          onChanged: (d) => setState(() => _start = d),
        ),
        NumberField(
          inputKey: 'dates.add',
          label: l.daysToAdd,
          fallback: '100',
          signed: true,
        ),
        ResultCard(
          rows: [
            ResultRow(
              l.resultDate,
              result == null ? null : fmtDate(result),
              big: true,
            ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- BMI

class BmiPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final weight = parseNumber(inputOf(ref, 'bmi.weight', '70'));
    final height = parseNumber(inputOf(ref, 'bmi.height', '175'));
    final b = weight == null || height == null
        ? null
        : attempt(() => Everyday.bmi(weightKg: weight, heightCm: height));
    final category = switch (b?.category) {
      BmiCategory.underweight => l.bmiUnderweight,
      BmiCategory.normal => l.bmiNormal,
      BmiCategory.overweight => l.bmiOverweight,
      BmiCategory.obese => l.bmiObese,
      null => null,
    };
    return ToolScaffold(
      title: l.toolBmi,
      children: [
        NumberField(inputKey: 'bmi.weight', label: l.weightKg, fallback: '70'),
        NumberField(inputKey: 'bmi.height', label: l.heightCm, fallback: '175'),
        ResultCard(
          rows: [
            ResultRow(
              l.bmiValue,
              b == null
                  ? null
                  : fmt.money(b.value).replaceFirst(RegExp(r'0$'), ''),
              big: true,
            ),
            ResultRow(category ?? '', category),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l.bmiNote, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- % change

class PercentChangePage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final fmt = ref.formatter;
    final from = parseNumber(inputOf(ref, 'pct.old', '80'));
    final to = parseNumber(inputOf(ref, 'pct.new', '100'));
    final change = from == null || to == null
        ? null
        : Finance.percentChange(from, to);
    return ToolScaffold(
      title: l.toolPercent,
      children: [
        NumberField(
          inputKey: 'pct.old',
          label: l.oldValue,
          fallback: '80',
          signed: true,
        ),
        NumberField(
          inputKey: 'pct.new',
          label: l.newValue,
          fallback: '100',
          signed: true,
        ),
        ResultCard(
          rows: [
            ResultRow(
              l.change,
              change == null
                  ? null
                  : '${change.isNegative ? '' : '+'}${fmt.money(change)} %',
              big: true,
            ),
            ResultRow(
              l.difference,
              from == null || to == null ? null : fmt.format(to - from),
            ),
          ],
        ),
      ],
    );
  }
}

import 'dart:convert';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/tools/domain/everyday.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rational/rational.dart';

/// Typed tool inputs (`"emi.amount" → "1000000"`), remembered between runs.
/// Only numbers and choices are stored — never dates of birth.
final toolInputsProvider =
    NotifierProvider<ToolInputsController, Map<String, String>>(
      ToolInputsController.new,
    );

class ToolInputsController extends Notifier<Map<String, String>> {
  static const _key = 'tools.inputs';

  @override
  Map<String, String> build() {
    final raw = ref.watch(keyValueStoreProvider).getString(_key);
    if (raw == null) return const {};
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return const {};
      return {
        for (final e in json.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    } on FormatException {
      return const {};
    }
  }

  void set(String key, String value) {
    state = {...state, key: value};
    ref.read(keyValueStoreProvider).setString(_key, jsonEncode(state)).ignore();
  }
}

/// Reads a tool input, falling back to [fallback].
String inputOf(WidgetRef ref, String key, String fallback) =>
    ref.watch(toolInputsProvider)[key] ?? fallback;

/// Parses user text (`"1,00,000"`, `"8.5"`) into a [Value]; null if invalid.
Value? parseNumber(String text) {
  final cleaned = text.replaceAll(RegExp(r'[,\s]'), '');
  if (cleaned.isEmpty) return null;
  final r = Rational.tryParse(cleaned);
  return r == null ? null : Value(r);
}

/// A whole number ≥ 1 from user text, or null.
int? parseCount(String text) {
  final v = parseNumber(text);
  if (v == null || !v.isInteger || v.r <= Rational.zero) return null;
  final n = v.r.numerator;
  return n > BigInt.from(100000) ? null : n.toInt();
}

class ToolScaffold extends StatelessWidget {
  const new({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      top: false,
      child: ListView(
        key: const Key('tool_body'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: children,
      ),
    ),
  );
}

/// Numeric text field bound to a remembered tool input.
class NumberField extends ConsumerStatefulWidget {
  const new({
    required this.inputKey,
    required this.label,
    required this.fallback,
    this.signed = false,
    this.helper,
    super.key,
  });

  final String inputKey;
  final String label;
  final String fallback;
  final bool signed;
  final String? helper;

  @override
  ConsumerState<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends ConsumerState<NumberField> {
  late final TextEditingController _c;

  @override
  void initState() {
    super.initState();
    _c = TextEditingController(
      text: ref.read(toolInputsProvider)[widget.inputKey] ?? widget.fallback,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Follow external changes (e.g. quick-pick chips).
    final stored = ref.watch(toolInputsProvider)[widget.inputKey];
    if (stored != null && stored != _c.text) {
      _c.value = TextEditingValue(
        text: stored,
        selection: TextSelection.collapsed(offset: stored.length),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        key: Key('field_${widget.inputKey}'),
        controller: _c,
        keyboardType: TextInputType.numberWithOptions(
          decimal: true,
          signed: widget.signed,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(widget.signed ? r'[0-9.,\-]' : '[0-9.,]'),
          ),
          LengthLimitingTextInputFormatter(20),
        ],
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
          border: const OutlineInputBorder(),
        ),
        onChanged: (v) =>
            ref.read(toolInputsProvider.notifier).set(widget.inputKey, v),
      ),
    );
  }
}

/// Quick-pick chips that write a value into a [NumberField].
class QuickPicks extends ConsumerWidget {
  const new({required this.inputKey, required this.values, super.key});

  final String inputKey;
  final List<String> values;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(toolInputsProvider)[inputKey];
    return Wrap(
      spacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            key: Key('pick_${inputKey}_$v'),
            label: Text(v),
            selected: current == v,
            onSelected: (_) =>
                ref.read(toolInputsProvider.notifier).set(inputKey, v),
          ),
      ],
    );
  }
}

/// Segmented choice bound to a remembered tool input.
class ChoiceField extends ConsumerWidget {
  const new({
    required this.inputKey,
    required this.fallback,
    required this.options,
    super.key,
  });

  final String inputKey;
  final String fallback;
  final Map<String, String> options;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SegmentedButton<String>(
      key: Key('choice_$inputKey'),
      showSelectedIcon: false,
      segments: [
        for (final e in options.entries)
          ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {inputOf(ref, inputKey, fallback)},
      onSelectionChanged: (s) =>
          ref.read(toolInputsProvider.notifier).set(inputKey, s.single),
    ),
  );
}

/// A date chosen with the system date picker.
class DateField extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.onChanged,
    this.fieldKey,
    super.key,
  });

  final String label;
  final Date? value;
  final ValueChanged<Date> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final text = value == null
        ? l.pickDate
        : DateFormat.yMMMd(locale)
              .format(DateTime(value!.year, value!.month, value!.day));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        key: fieldKey,
        borderRadius: BorderRadius.circular(4),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: value == null
                ? now
                : DateTime(value!.year, value!.month, value!.day),
            firstDate: DateTime(1900),
            lastDate: DateTime(2200),
          );
          if (picked != null) onChanged(Date.from(picked));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(text),
        ),
      ),
    );
  }
}

/// One line of a result card.
class ResultRow {
  const new(this.label, this.value, {this.big = false});

  final String label;

  /// Already formatted; null shows a dash.
  final String? value;
  final bool big;
}

class ResultCard extends StatelessWidget {
  const new({required this.rows, super.key});

  final List<ResultRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card.filled(
      margin: const EdgeInsets.only(top: 12),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        r.label,
                        style: r.big
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          r.value ?? '—',
                          key: Key('result_${r.label}'),
                          style:
                              (r.big
                                      ? theme.textTheme.headlineSmall
                                      : theme.textTheme.titleMedium)!
                                  .copyWith(
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                  ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Money / number formatting that follows the number-format setting.
extension ToolFormat on WidgetRef {
  NumberFormatter get formatter =>
      NumberFormatter(watch(settingsProvider).numberFormat);
}

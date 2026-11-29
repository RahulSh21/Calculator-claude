import 'dart:async';

import 'package:calculator/features/calculator/presentation/widgets/keypad.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/tools/domain/programmer.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Integer calculator in HEX / DEC / OCT / BIN with bitwise operations.
class ProgrammerPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<ProgrammerPage> createState() => _ProgrammerPageState();
}

class _ProgrammerPageState extends ConsumerState<ProgrammerPage> {
  ProgrammerState _s = ProgrammerState();

  void _do(ProgrammerState Function(ProgrammerState) f) {
    if (ref.read(settingsProvider).haptics) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _s = f(_s));
  }

  static const Map<ProgOp, String> _opSymbols = {
    ProgOp.add: '+',
    ProgOp.subtract: '−',
    ProgOp.multiply: '×',
    ProgOp.divide: '÷',
    ProgOp.mod: 'MOD',
    ProgOp.and: 'AND',
    ProgOp.or: 'OR',
    ProgOp.xor: 'XOR',
    ProgOp.shl: '<<',
    ProgOp.shr: '>>',
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final word = _s.word;
    final value = _s.value;

    Widget key(
      String label, {
      required ProgrammerState Function(ProgrammerState) onTap,
      KeyKind kind = KeyKind.operator,
      bool enabled = true,
      String? semantics,
    }) => Expanded(
      child: Opacity(
        opacity: enabled ? 1 : 0.3,
        child: IgnorePointer(
          ignoring: !enabled,
          child: CalcButton(
            key: ValueKey('prog_$label'),
            face: KeyFace(label, semantics ?? label, kind),
            onTap: () => _do(onTap),
          ),
        ),
      ),
    );

    Widget digit(String d) => key(
      d,
      onTap: (s) => s.digit(d),
      kind: KeyKind.digit,
      enabled: _s.radix.allows(d),
    );

    Widget op(String label, ProgOp o) =>
        key(label, onTap: (s) => s.operator_(o));

    final pending = _s.op == null
        ? ''
        : '${word.format(_s.acc, _s.radix)} ${_opSymbols[_s.op]}';

    return Scaffold(
      appBar: AppBar(title: Text(l.toolProgrammer)),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<WordSize>(
                        key: const Key('word_size'),
                        showSelectedIcon: false,
                        segments: [
                          for (final w in WordSize.values)
                            ButtonSegment(value: w, label: Text('${w.bits}')),
                        ],
                        selected: {_s.size},
                        onSelectionChanged: (v) =>
                            _do((s) => s.withWord(size: v.single)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    key: const Key('signed'),
                    label: Text(l.signed),
                    selected: _s.signed,
                    onSelected: (v) => _do((s) => s.withWord(signed: v)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        _s.error ? l.errorDivideByZero : pending,
                        key: const Key('prog_pending'),
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: _s.error
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    for (final r in Radix.values)
                      _RadixRow(
                        radix: r,
                        text: groupDigits(word.format(value, r), r),
                        selected: r == _s.radix,
                        onTap: () => _do((s) => s.withRadix(r)),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 7,
                child: Column(
                  children: [
                    for (final row in [
                      [
                        op('AND', ProgOp.and),
                        op('OR', ProgOp.or),
                        op('XOR', ProgOp.xor),
                        key('NOT', onTap: (s) => s.not()),
                        key(
                          'AC',
                          onTap: (s) => s.clear(),
                          kind: KeyKind.control,
                          semantics: l.keyAllClear,
                        ),
                      ],
                      [
                        digit('A'),
                        op('<<', ProgOp.shl),
                        op('>>', ProgOp.shr),
                        op('MOD', ProgOp.mod),
                        key(
                          '⌫',
                          onTap: (s) => s.backspace(),
                          kind: KeyKind.control,
                          semantics: l.keyBackspace,
                        ),
                      ],
                      [
                        digit('B'),
                        digit('7'),
                        digit('8'),
                        digit('9'),
                        op('÷', ProgOp.divide),
                      ],
                      [
                        digit('C'),
                        digit('4'),
                        digit('5'),
                        digit('6'),
                        op('×', ProgOp.multiply),
                      ],
                      [
                        digit('D'),
                        digit('1'),
                        digit('2'),
                        digit('3'),
                        op('−', ProgOp.subtract),
                      ],
                      [
                        digit('E'),
                        digit('F'),
                        digit('0'),
                        key(
                          '±',
                          onTap: (s) => s.negate(),
                          kind: KeyKind.digit,
                          semantics: l.keySign,
                        ),
                        op('+', ProgOp.add),
                      ],
                      [
                        key(
                          '=',
                          onTap: (s) => s.equals(),
                          kind: KeyKind.equals,
                          semantics: l.keyEquals,
                        ),
                      ],
                    ])
                      Expanded(child: Row(children: row)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadixRow extends StatelessWidget {
  const new({
    required this.radix,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final Radix radix;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Flexible(
      child: InkWell(
        key: Key('radix_${radix.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  radix.name.toUpperCase(),
                  style: theme.textTheme.labelLarge!.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.bold : null,
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text,
                      key: Key('radix_value_${radix.name}'),
                      style:
                          (selected
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.titleMedium)!
                              .copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

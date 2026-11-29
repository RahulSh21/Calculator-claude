import 'dart:async';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/expression/editor.dart';
import 'package:calculator/features/calculator/domain/expression/evaluator.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/converter/domain/currency.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/tools/data/input_services.dart';
import 'package:calculator/features/tools/domain/ocr.dart';
import 'package:calculator/features/tools/domain/voice.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _voiceLangKey = 'voice.lang';

/// Result of [tokens] with the current settings, or null.
Value? _evaluate(WidgetRef ref, List<String> tokens) {
  try {
    return Evaluator(angleUnit: ref.read(settingsProvider).angleUnit)
        .evaluateTokens(ExpressionEditor.autoClose(tokens));
  } on CalcException {
    return null;
  }
}

// ----------------------------------------------------------------- voice

Future<void> showVoiceSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const VoiceSheet(),
);

enum _Phase { listening, done, failed }

class VoiceSheet extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<VoiceSheet> {
  _Phase _phase = _Phase.listening;
  String _text = '';
  VoiceResult? _result;
  SpeechFailure? _failure;
  String? _lang;

  late final SpeechService _speech = ref.read(speechServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _speech.stop().ignore();
    super.dispose();
  }

  String _defaultLang() =>
      ref.read(keyValueStoreProvider).getString(_voiceLangKey) ??
      (Localizations.localeOf(context).languageCode == 'hi' ? 'hi' : 'en');

  Future<void> _start() async {
    if (!mounted) return;
    final lang = _lang ??= _defaultLang();
    setState(() {
      _phase = _Phase.listening;
      _text = '';
      _result = null;
      _failure = null;
    });
    final grammars = await ref.read(voiceGrammarsProvider.future);
    final g = grammars.firstWhere(
      (g) => g.id == lang,
      orElse: () => grammars.first,
    );
    await _speech.stop();
    await _speech.listen(
      locale: g.locale,
      onPartial: (t) {
        if (mounted) setState(() => _text = t);
      },
      onDone: (t) {
        if (!mounted) return;
        setState(() {
          _text = t;
          _result = VoiceParser.parse(t, g);
          _phase = _result == null ? _Phase.failed : _Phase.done;
          _failure = _result == null ? SpeechFailure.noMatch : null;
        });
      },
      onFailure: (f) {
        if (!mounted) return;
        setState(() {
          _failure = f;
          _phase = _Phase.failed;
        });
      },
    );
  }

  void _setLang(String id) {
    ref.read(keyValueStoreProvider).setString(_voiceLangKey, id).ignore();
    _lang = id;
    unawaited(_start());
  }

  void _use() {
    final r = _result;
    switch (r) {
      case VoiceExpression(:final tokens):
        ref.read(calculatorProvider.notifier).load(tokens);
        Navigator.pop(context);
      case VoiceConversion(
        :final value,
        :final category,
        :final from,
        :final to,
      ):
        ref
            .read(converterProvider.notifier)
            .open(
              category: category,
              from: from,
              to: to,
              input: const NumberFormatter(NumberFormatStyle.international)
                  .plain(Value(value)),
            );
        Navigator.pop(context);
        GoRouter.of(context).go('/converter');
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final grammars = ref.watch(voiceGrammarsProvider).value ?? const [];
    final lang = _lang ?? _defaultLang();
    final fmt = NumberFormatter(ref.watch(settingsProvider).numberFormat);
    // Load units even if the Converter tab hasn't been opened yet.
    final catalog = ref.watch(unitCatalogProvider).value;

    final preview = switch (_result) {
      VoiceExpression(:final tokens) => () {
        final v = _evaluate(ref, tokens);
        return '${fmt.expression(tokens)}'
            '${v == null ? '' : ' = ${fmt.format(v)}'}';
      }(),
      VoiceConversion() && final c => _conversionText(ref, c, fmt, catalog),
      null => null,
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.voiceInput, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            if (grammars.isNotEmpty)
              SegmentedButton<String>(
                key: const Key('voice_lang'),
                showSelectedIcon: false,
                segments: [
                  for (final g in grammars)
                    ButtonSegment(value: g.id, label: Text(g.name)),
                ],
                selected: {lang},
                onSelectionChanged: (s) => _setLang(s.single),
              ),
            const SizedBox(height: 20),
            Icon(
              _phase == _Phase.listening ? Icons.mic : Icons.mic_none,
              size: 48,
              color: _phase == _Phase.listening
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              switch (_phase) {
                _Phase.listening => _text.isEmpty ? l.speakNow : l.listening,
                _ when _text.isNotEmpty => l.heard(_text),
                _ => '',
              },
              key: const Key('voice_status'),
              textAlign: TextAlign.center,
            ),
            if (_phase == _Phase.listening && _text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _text,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            if (preview != null)
              Card.filled(
                margin: const EdgeInsets.only(top: 16),
                color: theme.colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    preview,
                    key: const Key('voice_preview'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ),
            if (_phase == _Phase.failed)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _failure == SpeechFailure.unavailable
                      ? l.voiceUnavailable
                      : l.voiceNotUnderstood,
                  key: const Key('voice_error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('voice_retry'),
                  onPressed: _phase == _Phase.listening ? null : _start,
                  child: Text(l.tryAgain),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('voice_use'),
                  onPressed: _result == null ? null : _use,
                  child: Text(l.use),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _conversionText(
  WidgetRef ref,
  VoiceConversion c,
  NumberFormatter fmt,
  UnitCatalog? catalog,
) {
  final category = c.category == currencyCategoryId
      ? ref.read(currencyProvider).rates?.toCategory()
      : catalog?.category(c.category);
  final from = category?.unit(c.from);
  final to = category?.unit(c.to);
  final v = Value(c.value);
  if (from == null || to == null) {
    return '${fmt.format(v)} ${c.from} → ${c.to}';
  }
  try {
    final r = convert(v, from, to);
    return '${fmt.format(v)} ${from.symbol} = ${fmt.format(r)} ${to.symbol}';
  } on CalcException {
    return '${fmt.format(v)} ${from.symbol} → ${to.symbol}';
  }
}

// ---------------------------------------------------------------- camera

/// Camera → on-device text recognition → confirm → into the calculator.
Future<void> scanMaths(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  List<String>? lines;
  try {
    lines = await ref.read(textScannerProvider).scan();
  } on PlatformException {
    messenger.showSnackBar(SnackBar(content: Text(l.noMathFound)));
    return;
  }
  if (lines == null || !context.mounted) return;
  final candidates = expressionCandidates(lines);
  if (candidates.isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(l.noMathFound)));
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ScanConfirmSheet(candidates: candidates),
  );
}

class ScanConfirmSheet extends ConsumerStatefulWidget {
  const new({required this.candidates, super.key});

  final List<String> candidates;

  @override
  ConsumerState<ScanConfirmSheet> createState() => _ScanConfirmSheetState();
}

class _ScanConfirmSheetState extends ConsumerState<ScanConfirmSheet> {
  late final TextEditingController _c = TextEditingController(
    text: widget.candidates.first,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fmt = NumberFormatter(ref.watch(settingsProvider).numberFormat);
    final tokens = Tokenizer.tokenize(_c.text);
    final value = tokens == null ? null : _evaluate(ref, tokens);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.checkExpression, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              key: const Key('scan_text'),
              controller: _c,
              style: theme.textTheme.headlineSmall,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                value == null ? '' : '= ${fmt.format(value)}',
                key: const Key('scan_preview'),
                textAlign: TextAlign.end,
                style: theme.textTheme.headlineMedium!.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            if (widget.candidates.length > 1) ...[
              const SizedBox(height: 8),
              Text(l.otherLines, style: theme.textTheme.labelLarge),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in widget.candidates.skip(1).take(6))
                    ActionChip(
                      label: Text(c),
                      onPressed: () => setState(() => _c.text = c),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const Key('scan_use'),
                onPressed: tokens == null
                    ? null
                    : () {
                        ref.read(calculatorProvider.notifier).load(tokens);
                        Navigator.pop(context);
                      },
                child: Text(l.use),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

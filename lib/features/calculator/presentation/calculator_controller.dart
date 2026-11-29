import 'package:calculator/core/lock/vault_entry.dart';
import 'package:calculator/features/calculator/domain/expression/editor.dart';
import 'package:calculator/features/calculator/domain/expression/evaluator.dart';
import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// Every key on the basic and scientific keypads.
enum CalcKey {
  d0,
  d1,
  d2,
  d3,
  d4,
  d5,
  d6,
  d7,
  d8,
  d9,
  decimal,
  exponent,
  plus,
  minus,
  times,
  divide,
  power,
  root,
  percent,
  factorial,
  square,
  reciprocal,
  open,
  close,
  parens,
  pi,
  e,
  sin,
  cos,
  tan,
  ln,
  log,
  sqrt,
  abs,
  sign,
  clear,
  backspace,
  equals,
  second,
  hyperbolic,
  angle,
  memoryClear,
  memoryRecall,
  memoryAdd,
  memorySubtract,
}

@immutable
class CalculatorState {
  const new({
    this.tokens = const [],
    this.preview,
    this.result,
    this.evaluatedTokens = const [],
    this.error,
    this.memory,
    this.second = false,
    this.hyperbolic = false,
  });

  /// The expression being typed.
  final List<String> tokens;

  /// Live result of [tokens] while typing.
  final Value? preview;

  /// Result after `=`.
  final Value? result;

  /// The expression that produced [result].
  final List<String> evaluatedTokens;

  /// Why the last `=` failed; [tokens] is kept so it can be fixed.
  final CalcErrorKind? error;

  final Value? memory;
  final bool second;
  final bool hyperbolic;

  bool get showingResult => result != null;

  /// The clear key reads "AC" unless a number is being typed.
  bool get clearsAll =>
      showingResult ||
      error != null ||
      !ExpressionEditor.isEditingNumber(tokens);

  CalculatorState copyWith({
    List<String>? tokens,
    Value? Function()? preview,
    Value? Function()? result,
    List<String>? evaluatedTokens,
    CalcErrorKind? Function()? error,
    Value? Function()? memory,
    bool? second,
    bool? hyperbolic,
  }) => CalculatorState(
    tokens: tokens ?? this.tokens,
    preview: preview != null ? preview() : this.preview,
    result: result != null ? result() : this.result,
    evaluatedTokens: evaluatedTokens ?? this.evaluatedTokens,
    error: error != null ? error() : this.error,
    memory: memory != null ? memory() : this.memory,
    second: second ?? this.second,
    hyperbolic: hyperbolic ?? this.hyperbolic,
  );
}

final calculatorProvider =
    NotifierProvider<CalculatorController, CalculatorState>(
      CalculatorController.new,
    );

class CalculatorController extends Notifier<CalculatorState> {
  static final _pinPattern = RegExp(r'^\d{4,8}$');

  @override
  CalculatorState build() {
    // Re-run the preview when DEG/RAD changes.
    ref.listen(settingsProvider.select((s) => s.angleUnit), (_, _) {
      state = state.copyWith(preview: () => _previewOf(state.tokens));
    });
    return const CalculatorState();
  }

  Evaluator get _evaluator =>
      Evaluator(angleUnit: ref.read(settingsProvider).angleUnit);

  // --------------------------------------------------------------- input

  void press(CalcKey key) {
    _maybeOfferPin(key, longPress: false);
    switch (key) {
      case CalcKey.second:
        state = state.copyWith(second: !state.second);
      case CalcKey.hyperbolic:
        state = state.copyWith(hyperbolic: !state.hyperbolic);
      case CalcKey.angle:
        ref.read(settingsProvider.notifier).toggleAngleUnit();
      case CalcKey.equals:
        _evaluate();
      case CalcKey.clear:
        _clear();
      case CalcKey.backspace:
        _backspace();
      case CalcKey.memoryClear:
        state = state.copyWith(memory: () => null);
      case CalcKey.memoryRecall:
        final m = state.memory;
        if (m != null) {
          _edit((t) => ExpressionEditor.operandStart(t, valueToken(m)));
        }
      case CalcKey.memoryAdd:
        _memory(subtract: false);
      case CalcKey.memorySubtract:
        _memory(subtract: true);
      // ignore: no_default_cases, every other key edits the expression.
      default:
        _editKey(key);
    }
  }

  void longPress(CalcKey key) {
    if (_vaultKeyOf(key) == ref.read(vaultKeyConfigProvider).key) {
      ref.read(vaultEntryHookProvider).onSetupGesture();
      _maybeOfferPin(key, longPress: true);
    }
  }

  /// Replaces the expression with pasted text. Returns false if invalid.
  bool paste(String text) {
    final tokens = Tokenizer.tokenize(text);
    if (tokens == null) return false;
    _setTokens(tokens);
    return true;
  }

  /// Loads an expression from history.
  void reuse(HistoryEntry entry) => _setTokens(entry.tokens);

  /// Loads an expression from voice or camera input.
  void load(List<String> tokens) => _setTokens(tokens);

  /// The value to copy: the result, else the live preview.
  Value? get copyableValue => state.result ?? state.preview;

  // ------------------------------------------------------------- helpers

  void _setTokens(List<String> tokens) {
    state = state.copyWith(
      tokens: tokens,
      preview: () => _previewOf(tokens),
      result: () => null,
      error: () => null,
    );
  }

  void _editKey(CalcKey key) {
    final s = state;
    final digit = key.index <= CalcKey.d9.index ? key.index : null;
    // Passed straight to _edit so the lambdas get their types from Fn.
    _edit(switch (key) {
      _ when digit != null => (t) => ExpressionEditor.digit(t, digit),
      CalcKey.decimal => ExpressionEditor.decimalPoint,
      CalcKey.exponent => ExpressionEditor.exponent,
      CalcKey.plus => (t) => ExpressionEditor.binary(t, Tok.plus),
      CalcKey.minus => (t) => ExpressionEditor.binary(t, Tok.minus),
      CalcKey.times => (t) => ExpressionEditor.binary(t, Tok.times),
      CalcKey.divide => (t) => ExpressionEditor.binary(t, Tok.divide),
      CalcKey.power => (t) => ExpressionEditor.binary(t, Tok.power),
      CalcKey.root => (t) => ExpressionEditor.binary(t, Tok.root),
      CalcKey.percent => (t) => ExpressionEditor.postfix(t, Tok.percent),
      CalcKey.factorial => (t) => ExpressionEditor.postfix(t, Tok.factorial),
      CalcKey.square => (t) => ExpressionEditor.postfix(
        t,
        s.second ? Tok.cube : Tok.square,
      ),
      CalcKey.reciprocal => (t) => ExpressionEditor.postfix(t, Tok.reciprocal),
      CalcKey.open => (t) => ExpressionEditor.operandStart(t, Tok.open),
      CalcKey.close => ExpressionEditor.close,
      CalcKey.parens => ExpressionEditor.smartParen,
      CalcKey.pi => (t) => ExpressionEditor.operandStart(t, Tok.pi),
      CalcKey.e => (t) => ExpressionEditor.operandStart(t, Tok.e),
      CalcKey.sign => ExpressionEditor.toggleSign,
      _ => (t) => ExpressionEditor.operandStart(t, functionToken(key, s)),
    }, continuesResult: _continuesResult(key));
  }

  /// Keys that use the previous result as their left operand.
  static bool _continuesResult(CalcKey key) => const {
    CalcKey.plus,
    CalcKey.minus,
    CalcKey.times,
    CalcKey.divide,
    CalcKey.power,
    CalcKey.root,
    CalcKey.percent,
    CalcKey.factorial,
    CalcKey.square,
    CalcKey.reciprocal,
    CalcKey.sign,
  }.contains(key);

  /// The function token a key inserts, given the 2nd / hyp toggles.
  static String functionToken(CalcKey key, CalculatorState s) {
    String trig(String name) =>
        '${s.second ? 'a' : ''}$name${s.hyperbolic ? 'h' : ''}(';
    return switch (key) {
      CalcKey.sin => trig('sin'),
      CalcKey.cos => trig('cos'),
      CalcKey.tan => trig('tan'),
      CalcKey.ln => s.second ? 'exp(' : 'ln(',
      CalcKey.log => s.second ? 'pow10(' : 'log(',
      CalcKey.sqrt => s.second ? 'cbrt(' : 'sqrt(',
      CalcKey.abs => 'abs(',
      _ => throw ArgumentError.value(key, 'key'),
    };
  }

  void _edit(Fn edit, {bool continuesResult = false}) {
    final s = state;
    final List<String> base;
    if (s.result != null) {
      base = continuesResult ? [valueToken(s.result!)] : const [];
    } else {
      base = s.tokens;
    }
    final next = edit(base);
    state = s.copyWith(
      tokens: next,
      preview: () => _previewOf(next),
      result: () => null,
      error: () => null,
    );
  }

  Value? _previewOf(List<String> tokens) {
    if (tokens.isEmpty || ExpressionEditor.isSingleNumber(tokens)) return null;
    try {
      return _evaluator.evaluateTokens(ExpressionEditor.autoClose(tokens));
    } on CalcException {
      return null;
    }
  }

  void _evaluate() {
    final s = state;
    if (s.result != null || s.tokens.isEmpty) return;
    final tokens = ExpressionEditor.autoClose(s.tokens);
    try {
      final value = _evaluator.evaluateTokens(tokens);
      state = s.copyWith(
        tokens: const [],
        preview: () => null,
        result: () => value,
        evaluatedTokens: tokens,
        error: () => null,
      );
      ref
          .read(historyProvider.notifier)
          .add(HistoryEntry(tokens: tokens, result: value, at: DateTime.now()));
    } on CalcException catch (e) {
      state = s.copyWith(
        tokens: tokens,
        preview: () => null,
        error: () => e.kind,
      );
    }
  }

  void _clear() {
    final s = state;
    if (s.clearsAll) {
      state = CalculatorState(
        memory: s.memory,
        second: s.second,
        hyperbolic: s.hyperbolic,
      );
    } else {
      _edit(ExpressionEditor.clearEntry);
    }
  }

  void _backspace() {
    final s = state;
    if (s.result != null) {
      // Bring the finished expression back for editing.
      _setTokens(s.evaluatedTokens);
      return;
    }
    _edit(ExpressionEditor.backspace);
  }

  void _memory({required bool subtract}) {
    final value =
        state.result ??
        (state.tokens.isEmpty
            ? null
            : _tryEvaluate(ExpressionEditor.autoClose(state.tokens)));
    if (value == null) return;
    final current = state.memory ?? Value.zero;
    final next = subtract ? current - value : current + value;
    state = state.copyWith(memory: () => next.isZero ? null : next);
  }

  Value? _tryEvaluate(List<String> tokens) {
    try {
      return _evaluator.evaluateTokens(tokens);
    } on CalcException {
      return null;
    }
  }

  // ------------------------------------------------------- vault entry

  static VaultKey? _vaultKeyOf(CalcKey key) => switch (key) {
    CalcKey.minus => VaultKey.minus,
    CalcKey.plus => VaultKey.plus,
    CalcKey.times => VaultKey.times,
    CalcKey.divide => VaultKey.divide,
    CalcKey.percent => VaultKey.percent,
    CalcKey.equals => VaultKey.equals,
    _ => null,
  };

  /// Hands a possible PIN to the vault hook. The calculator then handles the
  /// key normally, so a wrong PIN just looks like `1234 −`.
  void _maybeOfferPin(CalcKey key, {required bool longPress}) {
    final config = ref.read(vaultKeyConfigProvider);
    if (config.longPress != longPress || _vaultKeyOf(key) != config.key) {
      return;
    }
    final t = state.tokens;
    if (state.result != null || t.length != 1 || !_pinPattern.hasMatch(t[0])) {
      return;
    }
    ref.read(vaultEntryHookProvider).onPinCandidate(t[0]).ignore();
  }
}

typedef Fn = List<String> Function(List<String>);

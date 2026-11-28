import 'package:calculator/features/calculator/domain/expression/tokens.dart';

/// Pure rules for building an expression one key at a time.
///
/// Every method takes the current tokens and returns new tokens; invalid
/// key presses return the input unchanged, so the keypad can never produce
/// garbage like `5 × ÷`.
abstract final class ExpressionEditor {
  static const maxTokens = 150;
  static const maxNumberLength = 40;

  static String? _last(List<String> t) => t.isEmpty ? null : t.last;

  static bool _full(List<String> t) => t.length >= maxTokens;

  static int openGroups(List<String> t) {
    var depth = 0;
    for (final token in t) {
      if (Tok.opensGroup(token)) depth++;
      if (token == Tok.close) depth--;
    }
    return depth;
  }

  static List<String> _replaceLast(List<String> t, String token) => [
    ...t.sublist(0, t.length - 1),
    token,
  ];

  // ------------------------------------------------- negative numbers (±)

  /// Start index of a trailing `(−N)` group, as made by ±.
  static int? _signGroupStart(List<String> t) {
    final n = t.length;
    if (n >= 4 &&
        t[n - 1] == Tok.close &&
        t[n - 3] == Tok.minus &&
        t[n - 4] == Tok.open &&
        (Tok.isNumber(t[n - 2]) || Tok.isValue(t[n - 2]))) {
      return n - 4;
    }
    return null;
  }

  /// Applies [edit] to the number inside a trailing `(−N)`, keeping the
  /// group closed. Returns null when there is no such group (or the edit
  /// would no longer leave a single number inside).
  static List<String>? _editSignGroup(
    List<String> t,
    List<String> Function(List<String>) edit,
  ) {
    final start = _signGroupStart(t);
    if (start == null || !Tok.isNumber(t[start + 2])) return null;
    final inner = edit([t[start + 2]]);
    final prefix = t.sublist(0, start);
    if (inner.isEmpty) return prefix;
    if (inner.length == 1 && Tok.isNumber(inner.single)) {
      return [...prefix, Tok.open, Tok.minus, inner.single, Tok.close];
    }
    return null;
  }

  /// True while a number (or a `(−N)` from ±) is being typed.
  static bool isEditingNumber(List<String> t) {
    final last = _last(t);
    if (last != null && Tok.isNumber(last)) return true;
    final start = _signGroupStart(t);
    return start != null && Tok.isNumber(t[start + 2]);
  }

  // ----------------------------------------------------------------- input

  static List<String> digit(List<String> t, int d) {
    final inGroup = _editSignGroup(t, (x) => digit(x, d));
    if (inGroup != null) return inGroup;
    final last = _last(t);
    final s = '$d';
    if (last != null && Tok.isNumber(last)) {
      if (last.length >= maxNumberLength) return t;
      if (last == '0') return _replaceLast(t, s);
      if (last.endsWith('E0') || last.endsWith('E-0')) {
        return _replaceLast(t, last.substring(0, last.length - 1) + s);
      }
      return _replaceLast(t, last + s);
    }
    if (_full(t)) return t;
    return [...t, s];
  }

  static List<String> decimalPoint(List<String> t) {
    final inGroup = _editSignGroup(t, decimalPoint);
    if (inGroup != null) return inGroup;
    final last = _last(t);
    if (last != null && Tok.isNumber(last)) {
      if (last.contains('.') || last.contains('E')) return t;
      return _replaceLast(t, '$last.');
    }
    if (_full(t)) return t;
    return [...t, '0.'];
  }

  /// EXP: starts the exponent of the current number (`1.5E…`).
  static List<String> exponent(List<String> t) {
    final inGroup = _editSignGroup(t, exponent);
    if (inGroup != null) return inGroup;
    final last = _last(t);
    if (last == null || !Tok.isCompleteNumber(last) || last.contains('E')) {
      return t;
    }
    final mantissa = last.endsWith('.')
        ? last.substring(0, last.length - 1)
        : last;
    return _replaceLast(t, '${mantissa}E');
  }

  static List<String> binary(List<String> t, String op) {
    assert(Tok.binary.contains(op), op);
    final last = _last(t);

    // Negative exponent while typing `2E` → `2E-` (also inside `(−2E)`).
    if (op == Tok.minus && last != null && last.endsWith('E')) {
      return _replaceLast(t, '$last-');
    }
    if (op == Tok.minus) {
      final start = _signGroupStart(t);
      if (start != null && t[start + 2].endsWith('E')) {
        final inGroup = _editSignGroup(t, (x) => ['${x.single}-']);
        if (inGroup != null) return inGroup;
      }
    }
    if (last == null || last == Tok.open || Tok.isFunction(last)) {
      // Only a unary minus can start an operand.
      return op == Tok.minus && !_full(t) ? [...t, op] : t;
    }
    if (Tok.binary.contains(last)) {
      if (op == Tok.minus && last != Tok.minus && last != Tok.plus) {
        return _full(t) ? t : [...t, op]; // `5 × −`
      }
      // Replace the trailing operator (and a unary minus before it).
      var base = t.sublist(0, t.length - 1);
      final prev = _last(base);
      if (prev != null && Tok.binary.contains(prev)) {
        base = base.sublist(0, base.length - 1);
      }
      if (base.isEmpty || Tok.opensGroup(_last(base)!)) {
        return op == Tok.minus ? [...base, op] : base;
      }
      return [...base, op];
    }
    if (!Tok.endsOperand(last) || _full(t) || _waitingForExponent(t)) {
      return t;
    }
    return [...t, op];
  }

  /// `(−2E)` / `(−2E-)`: the exponent digits haven't been typed yet.
  static bool _waitingForExponent(List<String> t) {
    final start = _signGroupStart(t);
    return start != null &&
        !Tok.isCompleteNumber(t[start + 2]) &&
        Tok.isNumber(t[start + 2]);
  }

  static List<String> postfix(List<String> t, String op) {
    assert(Tok.postfix.contains(op), op);
    final last = _last(t);
    if (last == null || !Tok.endsOperand(last) || _full(t)) return t;
    if (_waitingForExponent(t)) return t;
    return [...t, op];
  }

  /// Functions, constants and `(`: implicit multiplication after an operand.
  static List<String> operandStart(List<String> t, String token) {
    final last = _last(t);
    if (_full(t)) return t;
    if (last != null && Tok.isNumber(last) && !Tok.endsOperand(last)) {
      return t; // `2E` waiting for exponent digits
    }
    if (_waitingForExponent(t)) return t;
    return [...t, token];
  }

  static List<String> close(List<String> t) {
    final last = _last(t);
    if (last == null || openGroups(t) <= 0 || !Tok.endsOperand(last)) {
      return t;
    }
    return [...t, Tok.close];
  }

  /// One key for both parentheses.
  static List<String> smartParen(List<String> t) {
    final last = _last(t);
    if (last != null && Tok.endsOperand(last) && openGroups(t) > 0) {
      return close(t);
    }
    return operandStart(t, Tok.open);
  }

  /// ±: wraps the current number as a closed `(−n)` you can keep typing
  /// into, or unwraps it again. With no number yet it starts `(−0)`.
  static List<String> toggleSign(List<String> t) {
    final group = _signGroupStart(t);
    if (group != null) return [...t.sublist(0, group), t[group + 2]];
    final last = _last(t);
    if (last != null && (Tok.isNumber(last) || Tok.isValue(last))) {
      if (t.length + 3 > maxTokens) return t;
      return [
        ...t.sublist(0, t.length - 1),
        Tok.open,
        Tok.minus,
        last,
        Tok.close,
      ];
    }
    if (last != null && Tok.endsOperand(last)) return t;
    if (t.length + 4 > maxTokens) return t;
    return [...t, Tok.open, Tok.minus, '0', Tok.close];
  }

  static List<String> backspace(List<String> t) {
    final inGroup = _editSignGroup(t, backspace);
    if (inGroup != null) return inGroup;
    final last = _last(t);
    if (last == null) return t;
    if (Tok.isNumber(last) && last.length > 1) {
      return _replaceLast(t, last.substring(0, last.length - 1));
    }
    return t.sublist(0, t.length - 1);
  }

  /// C: clears the number being typed; with no number, clears everything.
  static List<String> clearEntry(List<String> t) {
    final group = _signGroupStart(t);
    if (group != null && Tok.isNumber(t[group + 2])) {
      return t.sublist(0, group);
    }
    final last = _last(t);
    if (last != null && Tok.isNumber(last)) return t.sublist(0, t.length - 1);
    return const [];
  }

  /// Closes open groups so `sin(30` can be previewed / evaluated.
  static List<String> autoClose(List<String> t) {
    final missing = openGroups(t);
    return missing > 0
        ? [...t, for (var i = 0; i < missing; i++) Tok.close]
        : t;
  }

  /// True when [t] is just a number literal (nothing to calculate).
  static bool isSingleNumber(List<String> t) =>
      (t.length == 1 && (Tok.isNumber(t.first) || Tok.isValue(t.first))) ||
      (t.length == 4 && _signGroupStart(t) == 0);
}

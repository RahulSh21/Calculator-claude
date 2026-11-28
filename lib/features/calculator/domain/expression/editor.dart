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

  // ----------------------------------------------------------------- input

  static List<String> digit(List<String> t, int d) {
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

    // Negative exponent while typing `2E` → `2E-`.
    if (op == Tok.minus && last != null && last.endsWith('E')) {
      return _replaceLast(t, '$last-');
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
    if (!Tok.endsOperand(last) || _full(t)) return t;
    return [...t, op];
  }

  static List<String> postfix(List<String> t, String op) {
    assert(Tok.postfix.contains(op), op);
    final last = _last(t);
    if (last == null || !Tok.endsOperand(last) || _full(t)) return t;
    return [...t, op];
  }

  /// Functions, constants and `(`: implicit multiplication after an operand.
  static List<String> operandStart(List<String> t, String token) {
    final last = _last(t);
    if (_full(t)) return t;
    if (last != null && Tok.isNumber(last) && !Tok.endsOperand(last)) {
      return t; // `2E` waiting for exponent digits
    }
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

  /// ±: wraps the current number as `(−n`, or unwraps it again.
  static List<String> toggleSign(List<String> t) {
    final last = _last(t);
    if (last != null && (Tok.isNumber(last) || Tok.isValue(last))) {
      final n = t.length;
      if (n >= 3 && t[n - 2] == Tok.minus && t[n - 3] == Tok.open) {
        return [...t.sublist(0, n - 3), last];
      }
      if (n + 2 > maxTokens) return t;
      return [...t.sublist(0, n - 1), Tok.open, Tok.minus, last];
    }
    if (last != null && Tok.endsOperand(last)) return t;
    if (t.length + 2 > maxTokens) return t;
    return [...t, Tok.open, Tok.minus];
  }

  static List<String> backspace(List<String> t) {
    final last = _last(t);
    if (last == null) return t;
    if (Tok.isNumber(last) && last.length > 1) {
      return _replaceLast(t, last.substring(0, last.length - 1));
    }
    return t.sublist(0, t.length - 1);
  }

  /// C: clears the number being typed; with no number, clears everything.
  static List<String> clearEntry(List<String> t) {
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
      t.length == 1 && (Tok.isNumber(t.first) || Tok.isValue(t.first));
}

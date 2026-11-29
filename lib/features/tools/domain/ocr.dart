import 'package:calculator/features/calculator/domain/expression/editor.dart';
import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';

/// Turns text lines read by the camera into calculator expressions, best
/// first. Fixes common OCR slips (`x` for ×, `O` for 0, `l` for 1) and drops
/// question labels ("Q1.") and anything after `=`.
List<String> expressionCandidates(List<String> lines) {
  final scored = <(String, int)>[];
  final seen = <String>{};
  for (final line in lines) {
    final cleaned = cleanOcrLine(line);
    if (cleaned == null || !seen.add(cleaned)) continue;
    scored.add((cleaned, _score(cleaned)));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (s, _) in scored) s];
}

/// A cleaned, parseable expression from one line, or null.
String? cleanOcrLine(String line) {
  var s = line.split('=').first;
  s = s.replaceFirst(RegExp(r'^\s*(?:[A-Za-z]?\d+[.)]|[A-Za-z][.)])\s+'), '');
  s = s
      .replaceAll(RegExp('[—–‒]'), '-')
      .replaceAll('·', '×')
      .replaceAll(':', '÷');
  // Letters that are really digits, when surrounded by digits.
  s = s.replaceAllMapped(
    RegExp(r'(?<=\d)[OolI](?=[\d\s+\-×÷*/)%]|$)'),
    (m) => m[0] == 'O' || m[0] == 'o' ? '0' : '1',
  );
  // "12 x 3", "12x3" → ×
  s = s.replaceAllMapped(RegExp(r'(?<=[\d)])\s*[xX]\s*(?=[\d(])'), (_) => '×');
  s = s.trim();
  if (!RegExp(r'\d').hasMatch(s)) return null;
  final tokens = Tokenizer.tokenize(s);
  if (tokens == null) return null;
  try {
    Parser.parse(ExpressionEditor.autoClose(tokens));
  } on CalcException {
    return null;
  }
  return s.replaceAll(RegExp(r'\s+'), ' ');
}

int _score(String s) =>
    RegExp(r'[+\-×÷*/^%√]').allMatches(s).length * 3 +
    RegExp(r'\d').allMatches(s).length;

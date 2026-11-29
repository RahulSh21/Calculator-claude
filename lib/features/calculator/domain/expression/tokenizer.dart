import 'package:calculator/features/calculator/domain/expression/tokens.dart';

/// Turns pasted or displayed text back into editor tokens.
///
/// Accepts both the on-screen symbols (`×`, `÷`, `−`, `√(`, `sin⁻¹(`) and
/// ASCII (`*`, `/`, `-`, `sqrt(`, `asin(`, `pi`). Grouping separators are
/// ignored. Returns null for anything that isn't a calculator expression.
abstract final class Tokenizer {
  static const maxInputLength = 500;

  static final Map<String, String> _words = {
    for (final f in Tok.functions) f: f,
    for (final e in Tok.functionDisplay.entries) e.value: e.key,
    'arcsin(': 'asin(',
    'arccos(': 'acos(',
    'arctan(': 'atan(',
    'lg(': 'log(',
    'pi': Tok.pi,
    Tok.root: Tok.root,
    Tok.reciprocal: Tok.reciprocal,
  };

  // Longest first so `sinh(` wins over `sin(`.
  static final List<String> _wordList = _words.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  static const Map<String, String> _symbols = {
    '+': Tok.plus,
    '−': Tok.minus,
    '-': Tok.minus,
    '–': Tok.minus,
    '×': Tok.times,
    '*': Tok.times,
    'x': Tok.times,
    'X': Tok.times,
    '·': Tok.times,
    '÷': Tok.divide,
    '/': Tok.divide,
    '^': Tok.power,
    '%': Tok.percent,
    '!': Tok.factorial,
    '²': Tok.square,
    '³': Tok.cube,
    '(': Tok.open,
    ')': Tok.close,
    'π': Tok.pi,
    'e': Tok.e,
    '√': 'sqrt(',
    '∛': 'cbrt(',
  };

  static final RegExp _ignored = RegExp(r'[\s,_   =]');
  static final RegExp _number = RegExp(r'^(\d+\.?\d*|\.\d+)(E[-−]?\d+)?');

  /// With [variable], `x` is the graph variable instead of a times sign.
  static List<String>? tokenize(String input, {bool variable = false}) {
    if (input.length > maxInputLength) return null;
    final s = input.replaceAll(_ignored, '').replaceAll('**', '^');
    if (s.isEmpty) return null;
    final out = <String>[];
    var i = 0;
    while (i < s.length) {
      final rest = s.substring(i);
      final number = _number.firstMatch(rest);
      if (number != null) {
        out.add(number.group(0)!.replaceAll('−', '-'));
        i += number.group(0)!.length;
        continue;
      }
      final word = _wordList.where(rest.startsWith).firstOrNull;
      if (word != null) {
        out.add(_words[word]!);
        i += word.length;
        continue;
      }
      final symbol = variable && (s[i] == 'x' || s[i] == 'X')
          ? Tok.variable
          : _symbols[s[i]];
      if (symbol == null) return null;
      out.add(symbol);
      i++;
      // A bare `√9` is `√(9)`: close it after the following operand.
      if (symbol == 'sqrt(' || symbol == 'cbrt(') {
        final operand = _number.firstMatch(s.substring(i));
        if (operand != null && !s.substring(i).startsWith('(')) {
          out
            ..add(operand.group(0)!)
            ..add(Tok.close);
          i += operand.group(0)!.length;
        }
      }
    }
    return out.length > 150 ? null : out;
  }
}

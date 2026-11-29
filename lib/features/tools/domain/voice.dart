import 'dart:convert';

import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:decimal/decimal.dart';
import 'package:meta/meta.dart';
import 'package:rational/rational.dart';

/// One spoken language: words for numbers, operators and units, loaded from
/// `assets/voice/grammars/<id>.json` (ARCHITECTURE.md §12). Adding a
/// language is a new JSON file plus tests, no code changes.
@immutable
class VoiceGrammar {
  const new({
    required this.id,
    required this.name,
    required this.locale,
    required this.numbers,
    required this.multipliers,
    required this.modifiers,
    required this.operators,
    required this.percent,
    required this.percentOf,
    required this.possessive,
    required this.point,
    required this.separators,
    required this.fillers,
    required this.units,
  });

  /// Parses grammar JSON. [base] is merged underneath when the JSON says
  /// `"extends"` (Hinglish builds on English).
  factory parse(String source, {VoiceGrammar? base}) {
    final j = jsonDecode(source);
    if (j is! Map) throw const FormatException('grammar: not an object');
    Map<String, String> map(String key) {
      final v = j[key];
      final own = v is Map
          ? {
              for (final e in v.entries)
                if (e.key is String && e.value is String)
                  normalize(e.key as String): e.value as String,
            }
          : <String, String>{};
      final inherited = switch (key) {
        'numbers' => base?.numbers,
        'multipliers' => base?.multipliers,
        'modifiers' => base?.modifiers,
        'operators' => base?.operators,
        'units' => base?.units,
        _ => null,
      };
      return {...?inherited, ...own};
    }

    Set<String> set(String key, Set<String>? inherited) {
      final v = j[key];
      return {
        ...?inherited,
        if (v is List)
          for (final s in v.whereType<String>()) normalize(s),
      };
    }

    final id = j['id'];
    if (id is! String) throw const FormatException('grammar: missing id');
    return VoiceGrammar(
      id: id,
      name: j['name'] is String ? j['name'] as String : id,
      locale: j['locale'] is String ? j['locale'] as String : 'en-IN',
      numbers: map('numbers'),
      multipliers: map('multipliers'),
      modifiers: map('modifiers'),
      operators: map('operators'),
      percent: set('percent', base?.percent),
      percentOf: set('percentOf', base?.percentOf),
      possessive: set('possessive', base?.possessive),
      point: set('point', base?.point),
      separators: set('separators', base?.separators),
      fillers: set('fillers', base?.fillers),
      units: map('units'),
    );
  }

  final String id;
  final String name;

  /// Speech-recogniser locale, e.g. `hi-IN`.
  final String locale;
  final Map<String, String> numbers;
  final Map<String, String> multipliers;

  /// Hindi fractions before a number: सवा +¼, साढ़े +½, पौने −¼.
  final Map<String, String> modifiers;

  /// Phrase → calculator token (`+ − × ÷ ^ ² ³ sqrt( …`).
  final Map<String, String> operators;
  final Set<String> percent;

  /// English "X percent of Y".
  final Set<String> percentOf;

  /// Hindi "Y का X प्रतिशत".
  final Set<String> possessive;
  final Set<String> point;
  final Set<String> separators;
  final Set<String> fillers;

  /// Phrase → `category:unitId` (ids from units.json / currency codes).
  final Map<String, String> units;

  /// Lower-case, nukta removed (so हज़ार = हजार), single spaces.
  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll('़', '')
      .replaceAll('ँ', 'ं')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// What a spoken sentence means.
sealed class VoiceResult {
  const new();
}

/// A calculation, as calculator tokens (e.g. `['12', '×', '5']`).
final class VoiceExpression extends VoiceResult {
  const new(this.tokens);
  final List<String> tokens;
}

/// A unit or currency conversion.
final class VoiceConversion extends VoiceResult {
  const new({
    required this.value,
    required this.category,
    required this.from,
    required this.to,
  });

  final Rational value;
  final String category;
  final String from;
  final String to;
}

// Items found in the sentence.
sealed class _Item;

final class _Num extends _Item {
  new(this.value);
  final Rational value;
}

final class _Word extends _Item {
  new(this.kind, this.text, [this.value]);
  final _Kind kind;
  final String text;
  final String? value;
}

enum _Kind {
  number,
  multiplier,
  modifier,
  operator,
  percent,
  percentOf,
  possessive,
  point,
  separator,
  unit,
  filler,
}

abstract final class VoiceParser {
  static const _maxPhraseWords = 4;

  /// Turns recognised speech into a calculation or a conversion.
  /// Returns null when it doesn't understand.
  static VoiceResult? parse(String speech, VoiceGrammar g) {
    final items = _scan(speech, g);
    if (items == null) return null;
    final merged = _numbers(items);
    if (merged == null) return null;
    return _conversion(merged) ?? _expression(merged);
  }

  /// Words → items, longest phrase first. Null on an unknown word.
  static List<_Item>? _scan(String speech, VoiceGrammar g) {
    final text = VoiceGrammar.normalize(
      speech
          .replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}${m[2]}')
          .replaceAllMapped(RegExp(r'([+\-*/×÷^%()=?])'), (m) => ' ${m[1]} ')
          .replaceAllMapped(
            RegExp(r'(\d)([^\d\s.])'),
            (m) => '${m[1]} ${m[2]}',
          ),
    );
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    final symbols = {
      '+': '+',
      '-': '−',
      '*': '×',
      '/': '÷',
      '×': '×',
      '÷': '÷',
      '^': '^',
      '(': '(',
      ')': ')',
    };
    final out = <_Item>[];
    var i = 0;
    while (i < words.length) {
      final w = words[i];
      final digits = RegExp(r'^\d+(\.\d+)?$');
      if (digits.hasMatch(w)) {
        out.add(_Num(Rational.parse(w)));
        i++;
        continue;
      }
      if (symbols.containsKey(w)) {
        out.add(_Word(_Kind.operator, w, symbols[w]));
        i++;
        continue;
      }
      if (w == '=' || w == '?') {
        i++;
        continue;
      }
      _Word? match;
      var len = 0;
      for (var n = _maxPhraseWords; n >= 1 && match == null; n--) {
        if (i + n > words.length) continue;
        final phrase = words.sublist(i, i + n).join(' ');
        match = _lookup(phrase, g);
        len = n;
      }
      if (match == null) return null;
      out.add(match);
      i += len;
    }
    return out;
  }

  static _Word? _lookup(String p, VoiceGrammar g) {
    if (g.percentOf.contains(p)) return _Word(_Kind.percentOf, p);
    if (g.operators.containsKey(p)) {
      return _Word(_Kind.operator, p, g.operators[p]);
    }
    if (g.units.containsKey(p)) return _Word(_Kind.unit, p, g.units[p]);
    if (g.numbers.containsKey(p)) return _Word(_Kind.number, p, g.numbers[p]);
    if (g.multipliers.containsKey(p)) {
      return _Word(_Kind.multiplier, p, g.multipliers[p]);
    }
    if (g.modifiers.containsKey(p)) {
      return _Word(_Kind.modifier, p, g.modifiers[p]);
    }
    if (g.percent.contains(p)) return _Word(_Kind.percent, p);
    if (g.possessive.contains(p)) return _Word(_Kind.possessive, p);
    if (g.point.contains(p)) return _Word(_Kind.point, p);
    if (g.separators.contains(p)) return _Word(_Kind.separator, p);
    if (g.fillers.contains(p)) return _Word(_Kind.filler, p);
    return null;
  }

  static bool _isNumberPart(_Item it) =>
      it is _Num ||
      (it is _Word &&
          (it.kind == _Kind.number ||
              it.kind == _Kind.multiplier ||
              it.kind == _Kind.modifier ||
              it.kind == _Kind.point));

  /// Collapses runs like "two hundred fifty" / "ढाई सौ" / "साढ़े तीन सौ"
  /// into numbers; drops fillers. Null if a run doesn't make sense.
  static List<_Item>? _numbers(List<_Item> items) {
    final out = <_Item>[];
    var i = 0;
    while (i < items.length) {
      final it = items[i];
      if (it is _Word && it.kind == _Kind.filler) {
        // "and" inside "two hundred and fifty" is a filler too.
        i++;
        continue;
      }
      if (!_isNumberPart(it)) {
        out.add(it);
        i++;
        continue;
      }
      final run = <_Item>[];
      while (i < items.length &&
          (_isNumberPart(items[i]) ||
              (items[i] is _Word &&
                  (items[i] as _Word).kind == _Kind.filler &&
                  i + 1 < items.length &&
                  _isNumberPart(items[i + 1]) &&
                  run.isNotEmpty))) {
        if (items[i] is! _Word || (items[i] as _Word).kind != _Kind.filler) {
          run.add(items[i]);
        }
        i++;
      }
      final value = _value(run);
      if (value == null) return null;
      out.add(_Num(value));
    }
    return out;
  }

  /// Value of a number run, Indian-style: लाख and करोड़ group like thousand.
  static Rational? _value(List<_Item> run) {
    var total = Rational.zero;
    Rational? current;
    Rational? modifier;
    // The previous plain number in this group, to allow "twenty five" but
    // reject "two three".
    Rational? previous;
    final ten = Rational.fromInt(10);

    bool canFollow(Rational prev, Rational next) =>
        prev.isInteger &&
        prev >= Rational.fromInt(20) &&
        prev < Rational.fromInt(100) &&
        (prev % ten).signum == 0 &&
        next.isInteger &&
        next > Rational.zero &&
        next < ten;

    Rational? addNumber(Rational v) {
      if (previous != null && !canFollow(previous!, v)) return null;
      final value = _applyModifier(v, modifier);
      modifier = null;
      previous = v;
      return current = (current ?? Rational.zero) + value;
    }

    var i = 0;
    while (i < run.length) {
      final it = run[i];
      if (it is _Num) {
        if (addNumber(it.value) == null) return null;
      } else if (it is _Word) {
        final v = Rational.parse(it.value ?? '0');
        switch (it.kind) {
          case _Kind.number:
            if (addNumber(v) == null) return null;
          case _Kind.modifier:
            if (modifier != null) return null;
            modifier = v;
          case _Kind.multiplier:
            final c = current ?? _applyModifier(Rational.one, modifier);
            modifier = null;
            previous = null;
            if (v >= Rational.fromInt(1000)) {
              total += c * v;
              current = null;
            } else {
              current = c * v;
            }
          case _Kind.point:
            // Following single digits are decimals: "two point five".
            var scale = Rational.fromInt(1, 10);
            var frac = Rational.zero;
            var j = i + 1;
            while (j < run.length) {
              final d = run[j];
              final dv = d is _Num
                  ? d.value
                  : (d is _Word && d.kind == _Kind.number
                        ? Rational.parse(d.value!)
                        : null);
              if (dv == null || !dv.isInteger || dv >= ten) break;
              frac += dv * scale;
              scale *= Rational.fromInt(1, 10);
              j++;
            }
            if (j == i + 1) return null;
            current = (current ?? Rational.zero) + frac;
            previous = null;
            i = j;
            continue;
          // Not number parts: unreachable for a run.
          // ignore: no_default_cases
          default:
            return null;
        }
      }
      i++;
    }
    if (modifier != null) return null;
    return total + (current ?? Rational.zero);
  }

  /// सवा 2 = 2¼, साढ़े 3 = 3½, पौने 2 = 1¾.
  static Rational _applyModifier(Rational v, Rational? m) =>
      m == null ? v : v + m;

  /// "250 litre (को) gallon (में)" / "convert 5 km to miles".
  static VoiceConversion? _conversion(List<_Item> items) {
    final units = items
        .whereType<_Word>()
        .where((w) => w.kind == _Kind.unit)
        .toList();
    final nums = items.whereType<_Num>().toList();
    if (units.length != 2 || nums.length != 1) return null;
    final ops = items.whereType<_Word>().where(
      (w) => w.kind == _Kind.operator && w.value != '−',
    );
    if (ops.isNotEmpty) return null;
    // The unit right after the number is the one being converted from:
    // "2 gallons in litres" and "how many litres in 2 gallons".
    final n = items.indexOf(nums.single);
    final after = n + 1 < items.length ? items[n + 1] : null;
    final fromWord = after is _Word && after.kind == _Kind.unit
        ? after
        : units[0];
    final toWord = identical(fromWord, units[0]) ? units[1] : units[0];
    final [fromCat, fromId] = fromWord.value!.split(':');
    final [toCat, toId] = toWord.value!.split(':');
    if (fromCat != toCat) return null;
    // A leading minus ("minus 40 celsius") negates the value.
    final negative = items.whereType<_Word>().any(
      (w) => w.kind == _Kind.operator && w.value == '−',
    );
    return VoiceConversion(
      value: negative ? -nums.single.value : nums.single.value,
      category: fromCat,
      from: fromId,
      to: toId,
    );
  }

  static VoiceExpression? _expression(List<_Item> items) {
    var list = List.of(items);
    // English "X percent of Y" → X % × Y.
    list = [
      for (final it in list)
        if (it is _Word && it.kind == _Kind.percentOf) ...[
          _Word(_Kind.percent, '%'),
          _Word(_Kind.operator, '×', '×'),
        ] else
          it,
    ];
    // Hindi "Y का X प्रतिशत" → X % × Y.
    for (var i = 0; i + 3 < list.length; i++) {
      final a = list[i];
      final p = list[i + 1];
      final b = list[i + 2];
      final pct = list[i + 3];
      if (a is _Num &&
          p is _Word &&
          p.kind == _Kind.possessive &&
          b is _Num &&
          pct is _Word &&
          pct.kind == _Kind.percent) {
        list.replaceRange(i, i + 4, [
          b,
          _Word(_Kind.percent, '%'),
          _Word(_Kind.operator, '×', '×'),
          a,
        ]);
      }
    }
    final tokens = <String>[];
    for (final it in list) {
      switch (it) {
        case _Num(:final value):
          tokens.add(_numberToken(value));
        case _Word(kind: _Kind.operator, :final value):
          tokens.add(value!);
        case _Word(kind: _Kind.percent):
          tokens.add(Tok.percent);
        case _Word(kind: _Kind.possessive):
          // "X का वर्ग" is handled by the grammar; a lone का is filler.
          break;
        case _Word():
          return null; // separators / units outside a conversion
      }
    }
    if (tokens.isEmpty) return null;
    try {
      Parser.parse(_autoClose(tokens));
    } on CalcException {
      return null;
    }
    return VoiceExpression(_autoClose(tokens));
  }

  static List<String> _autoClose(List<String> t) {
    var open = 0;
    for (final x in t) {
      if (Tok.opensGroup(x)) open++;
      if (x == Tok.close) open--;
    }
    return [...t, for (var i = 0; i < open; i++) Tok.close];
  }

  static String _numberToken(Rational r) {
    if (r.isInteger) return r.numerator.toString();
    return r.toDecimal(scaleOnInfinitePrecision: 10).toString();
  }
}

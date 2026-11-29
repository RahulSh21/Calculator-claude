import 'dart:convert';

import 'package:calculator/features/calculator/domain/math/big_math.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:meta/meta.dart';
import 'package:rational/rational.dart';

/// One unit: `base = value × factor + offset`, or `base = factor ÷ value`
/// when [inverse] (e.g. L/100 km against km/L).
@immutable
class UnitDef {
  const new({
    required this.id,
    required this.symbol,
    required this.names,
    required this.factor,
    this.offset,
    this.inverse = false,
  });

  final String id;
  final String symbol;
  final Map<String, String> names;
  final Value factor;
  final Value? offset;
  final bool inverse;

  /// Name in [languageCode], falling back to English, then the symbol.
  String name(String languageCode) =>
      names[languageCode] ?? names['en'] ?? symbol;

  /// Converts [x] in this unit to the category's base unit.
  Value toBase(Value x) {
    if (inverse) return factor / x;
    final scaled = x * factor;
    return offset == null ? scaled : scaled + offset!;
  }

  /// Converts [base] (in the category's base unit) to this unit.
  Value fromBase(Value base) {
    if (inverse) return factor / base;
    final shifted = offset == null ? base : base - offset!;
    return shifted / factor;
  }
}

@immutable
class UnitCategory {
  const new({
    required this.id,
    required this.names,
    required this.icon,
    required this.units,
    this.defaultPair,
  });

  final String id;
  final Map<String, String> names;

  /// `(from, to)` unit ids shown first; falls back to the first two units.
  final (String, String)? defaultPair;

  (String, String) get defaults {
    final d = defaultPair;
    if (d != null && unit(d.$1) != null && unit(d.$2) != null) return d;
    return (units.first.id, units.length > 1 ? units[1].id : units.first.id);
  }

  /// Material icon name, mapped to an icon in the UI.
  final String icon;
  final List<UnitDef> units;

  String name(String languageCode) => names[languageCode] ?? names['en'] ?? id;

  UnitDef? unit(String id) => units.where((u) => u.id == id).firstOrNull;
}

/// Converts [x] from one unit to another of the same category.
Value convert(Value x, UnitDef from, UnitDef to) =>
    from.id == to.id ? x : to.fromBase(from.toBase(x));

/// All categories from `assets/units/units.json`.
@immutable
class UnitCatalog {
  const new(this.categories);

  /// Parses the JSON format documented in `assets/units/units.json`.
  /// Throws [FormatException] on malformed data.
  factory parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map || json['categories'] is! List) {
      throw const FormatException('units.json: missing "categories"');
    }
    return UnitCatalog([
      for (final c in json['categories'] as List) _category(c),
    ]);
  }

  final List<UnitCategory> categories;

  UnitCategory? category(String id) =>
      categories.where((c) => c.id == id).firstOrNull;

  static UnitCategory _category(Object? c) {
    if (c is! Map) throw const FormatException('units.json: bad category');
    final id = _string(c, 'id');
    final units = c['units'];
    if (units is! List || units.isEmpty) {
      throw FormatException('units.json: "$id" has no units');
    }
    final parsed = [for (final u in units) _unit(u, id)];
    final ids = parsed.map((u) => u.id).toSet();
    if (ids.length != parsed.length) {
      throw FormatException('units.json: duplicate unit id in "$id"');
    }
    if (!ids.contains(c['base'])) {
      throw FormatException(
        'units.json: base of "$id" is not one of its units',
      );
    }
    final d = c['default'];
    return UnitCategory(
      id: id,
      names: _names(c['name'], id),
      icon: c['icon'] is String ? c['icon'] as String : 'category',
      units: parsed,
      defaultPair: d is List && d.length == 2 && d.every((x) => x is String)
          ? (d[0] as String, d[1] as String)
          : null,
    );
  }

  static UnitDef _unit(Object? u, String category) {
    if (u is! Map) throw FormatException('units.json: bad unit in "$category"');
    final id = _string(u, 'id');
    final offset = u['offset'];
    return UnitDef(
      id: id,
      symbol: _string(u, 'symbol'),
      names: _names(u['name'], id),
      factor: parseFactor(_string(u, 'factor')),
      offset: offset is String ? parseFactor(offset) : null,
      inverse: u['inverse'] == true,
    );
  }

  static String _string(Map<dynamic, dynamic> m, String key) {
    final v = m[key];
    if (v is! String || v.isEmpty) {
      throw FormatException('units.json: missing "$key"');
    }
    return v;
  }

  static Map<String, String> _names(Object? n, String fallback) {
    if (n is! Map) return {'en': fallback};
    return {
      for (final e in n.entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
  }
}

/// Parses `"0.3048"`, `"5/9"`, `"1.6E-19"` or `"180/pi"` exactly
/// (anything with `pi` is a 34-digit approximation).
Value parseFactor(String s) {
  final parts = s.split('/');
  if (parts.length > 2) throw FormatException('Bad factor "$s"');
  var exact = true;
  Rational part(String p) {
    final t = p.trim();
    if (t == 'pi') {
      exact = false;
      return piRational();
    }
    final r = Rational.tryParse(t);
    if (r == null) throw FormatException('Bad factor "$s"');
    return r;
  }

  final num = part(parts[0]);
  final den = parts.length == 2 ? part(parts[1]) : Rational.one;
  if (den.signum == 0) throw FormatException('Zero denominator in "$s"');
  final r = num / den;
  return exact ? Value(r) : Value.approx(r);
}

/// True when the error just means "no answer for this input" (e.g. 0 L/100 km).
bool isNoResult(Object e) =>
    e is CalcException && e.kind == CalcErrorKind.divisionByZero;

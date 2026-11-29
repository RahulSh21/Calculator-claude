// Long JSON fixtures are split across lines on purpose.
// ignore_for_file: no_adjacent_strings_in_list

import 'dart:io';

import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

final catalog = UnitCatalog.parse(
  File('assets/units/units.json').readAsStringSync(),
);

const _fmt = NumberFormatter(NumberFormatStyle.international);

/// Converts `value` of `from` into `to` within `category`, as display text.
String conv(String category, String value, String from, String to) {
  final c = catalog.category(category)!;
  final v = Value(Rational.parse(value));
  return _fmt.plain(convert(v, c.unit(from)!, c.unit(to)!));
}

/// Independent equivalences: `value from` = `expected to`.
/// Every unit in units.json must appear in at least one row.
const checks = <String, List<(String, String, String, String)>>{
  'length': [
    ('1', 'km', 'm', '1000'),
    ('1', 'm', 'cm', '100'),
    ('1', 'cm', 'mm', '10'),
    ('1', 'ft', 'in', '12'),
    ('1', 'yd', 'ft', '3'),
    ('1', 'mi', 'yd', '1760'),
    ('1', 'mi', 'km', '1.609344'),
    ('1', 'in', 'cm', '2.54'),
    ('1', 'nmi', 'm', '1852'),
    ('1', 'mm', 'um', '1000'),
    ('1', 'um', 'nm', '1000'),
  ],
  'area': [
    ('1', 'acre', 'ft2', '43560'),
    ('1', 'ha', 'acre', '2.47105381467165'),
    ('1', 'acre', 'guntha', '40'),
    ('1', 'acre', 'cent', '100'),
    ('1', 'km2', 'ha', '100'),
    ('1', 'mi2', 'acre', '640'),
    ('1', 'yd2', 'ft2', '9'),
    ('1', 'ft2', 'in2', '144'),
    ('1', 'm2', 'cm2', '10000'),
    ('1', 'm2', 'ft2', '10.7639104167097'),
  ],
  'volume': [
    ('1', 'galUS', 'qtUS', '4'),
    ('1', 'qtUS', 'ptUS', '2'),
    ('1', 'ptUS', 'cupUS', '2'),
    ('1', 'cupUS', 'flozUS', '8'),
    ('1', 'flozUS', 'tbspUS', '2'),
    ('1', 'tbspUS', 'tspUS', '3'),
    ('1', 'galUS', 'in3', '231'),
    ('1', 'galUK', 'flozUK', '160'),
    ('1', 'galUK', 'ptUK', '8'),
    ('1', 'galUS', 'L', '3.785411784'),
    ('1', 'L', 'galUK', '0.219969248299088'),
    ('1', 'm3', 'L', '1000'),
    ('1', 'L', 'mL', '1000'),
    ('1', 'mL', 'cm3', '1'),
    ('1', 'ft3', 'in3', '1728'),
  ],
  'weight': [
    ('1', 'lb', 'oz', '16'),
    ('1', 'st', 'lb', '14'),
    ('1', 'tonUS', 'lb', '2000'),
    ('1', 'tonUK', 'lb', '2240'),
    ('1', 'kg', 'lb', '2.20462262184878'),
    ('1', 't', 'kg', '1000'),
    ('1', 'quintal', 'kg', '100'),
    ('1', 'kg', 'g', '1000'),
    ('1', 'g', 'mg', '1000'),
    ('1', 'ct', 'mg', '200'),
    ('1', 'tola', 'g', '11.6638038'),
  ],
  'temperature': [
    ('100', 'C', 'F', '212'),
    ('0', 'C', 'F', '32'),
    ('-40', 'C', 'F', '-40'),
    ('98.6', 'F', 'C', '37'),
    ('0', 'C', 'K', '273.15'),
    ('0', 'K', 'C', '-273.15'),
    ('0', 'F', 'R', '459.67'),
    ('491.67', 'R', 'C', '0'),
  ],
  'speed': [
    ('36', 'kmh', 'mps', '10'),
    ('60', 'mph', 'kmh', '96.56064'),
    ('1', 'kn', 'kmh', '1.852'),
    ('1', 'mps', 'fps', '3.28083989501312'),
  ],
  'time': [
    ('1', 'min', 's', '60'),
    ('1', 'h', 'min', '60'),
    ('1', 'day', 'h', '24'),
    ('1', 'week', 'day', '7'),
    ('1', 'year', 'day', '365.2425'),
    ('12', 'month', 'year', '1'),
    ('1', 's', 'ms', '1000'),
    ('1', 'ms', 'us', '1000'),
  ],
  'data': [
    ('1', 'B', 'bit', '8'),
    ('1', 'kB', 'B', '1000'),
    ('1', 'MB', 'kB', '1000'),
    ('1', 'GB', 'MB', '1000'),
    ('1', 'TB', 'GB', '1000'),
    ('1', 'KiB', 'B', '1024'),
    ('1', 'MiB', 'KiB', '1024'),
    ('1', 'GiB', 'MiB', '1024'),
    ('1', 'TiB', 'GiB', '1024'),
    ('1', 'GiB', 'GB', '1.073741824'),
    ('1', 'kbit', 'bit', '1000'),
    ('1', 'Mbit', 'kbit', '1000'),
    ('1', 'Gbit', 'Mbit', '1000'),
    ('100', 'Mbit', 'MB', '12.5'),
  ],
  'pressure': [
    ('1', 'atm', 'Pa', '101325'),
    ('1', 'atm', 'psi', '14.6959487755134'),
    ('1', 'atm', 'torr', '760'),
    ('1', 'mmHg', 'Pa', '133.322387415'),
    ('1', 'bar', 'kPa', '100'),
    ('1', 'MPa', 'bar', '10'),
    ('1', 'inHg', 'Pa', '3386.389'),
  ],
  'energy': [
    ('1', 'kcal', 'cal', '1000'),
    ('1', 'kJ', 'J', '1000'),
    ('1', 'kWh', 'Wh', '1000'),
    ('1', 'Wh', 'J', '3600'),
    ('1', 'kWh', 'BTU', '3412.14163312794'),
    ('1', 'eV', 'J', '1.602176634E-19'),
    ('1', 'ftlbf', 'J', '1.3558179483314'),
  ],
  'power': [
    ('1', 'hp', 'W', '745.69987158227'),
    ('1', 'PS', 'W', '735.49875'),
    ('1', 'kW', 'W', '1000'),
    ('1', 'MW', 'kW', '1000'),
    ('1', 'TR', 'BTUh', '12000'),
    ('1', 'kW', 'BTUh', '3412.14163312794'),
  ],
  'fuel': [
    ('10', 'kmpl', 'l100km', '10'),
    ('5', 'l100km', 'kmpl', '20'),
    ('30', 'mpgUS', 'l100km', '7.84048611111111'),
    ('30', 'mpgUK', 'l100km', '9.41603121106074'),
    ('1', 'mpgUK', 'mpgUS', '0.832674184628989'),
  ],
  'angle': [
    ('180', 'deg', 'rad', '3.14159265358979'),
    ('1', 'rad', 'deg', '57.2957795130823'),
    ('1', 'turn', 'deg', '360'),
    ('1', 'turn', 'grad', '400'),
    ('1', 'deg', 'arcmin', '60'),
    ('1', 'arcmin', 'arcsec', '60'),
    ('1', 'turn', 'mil', '6400'),
  ],
};

void main() {
  test('catalog has the 13 categories from MILESTONES M2', () {
    expect(catalog.categories.map((c) => c.id), [
      'length',
      'area',
      'volume',
      'weight',
      'temperature',
      'speed',
      'time',
      'data',
      'pressure',
      'energy',
      'power',
      'fuel',
      'angle',
    ]);
  });

  for (final category in catalog.categories) {
    group(category.id, () {
      final rows = checks[category.id]!;
      for (final (value, from, to, expected) in rows) {
        test('$value $from = $expected $to', () {
          expect(conv(category.id, value, from, to), expected);
        });
      }

      test('every unit is checked', () {
        final checked = {
          for (final r in rows) ...[r.$2, r.$3],
        };
        final unchecked = category.units
            .map((u) => u.id)
            .where((id) => !checked.contains(id));
        expect(unchecked, isEmpty);
      });

      test('every unit round-trips through the base unit', () {
        final x = Value(Rational.parse('123.456'));
        for (final u in category.units) {
          final back = u.fromBase(u.toBase(x));
          expect(
            (back.r - x.r).abs() < Rational.parse('1E-25'),
            isTrue,
            reason: u.id,
          );
        }
      });

      test('every unit has an English and a Hindi name', () {
        for (final u in category.units) {
          expect(u.names['en'], isNotNull, reason: u.id);
          expect(u.names['hi'], isNotNull, reason: u.id);
        }
        expect(category.names['hi'], isNotNull);
      });
    });
  }

  group('exactness', () {
    test('exact factors give exact answers', () {
      final c = catalog.category('length')!;
      final r = convert(Value.fromInt(1), c.unit('mi')!, c.unit('km')!);
      expect(r.exact, isTrue);
      expect(r.r, Rational.parse('1.609344'));
    });
    test('°F uses an exact fraction (no 0.999… drift)', () {
      final c = catalog.category('temperature')!;
      final r = convert(Value.fromInt(212), c.unit('F')!, c.unit('C')!);
      expect(r, Value.fromInt(100));
    });
    test('radians involve π, so they are approximate', () {
      final c = catalog.category('angle')!;
      expect(c.unit('rad')!.factor.exact, isFalse);
    });
  });

  group('edge cases', () {
    test('0 L/100 km has no km/L value', () {
      final c = catalog.category('fuel')!;
      expect(
        () => convert(Value.zero, c.unit('l100km')!, c.unit('kmpl')!),
        throwsA(
          isA<CalcException>().having(
            (e) => e.kind,
            'kind',
            CalcErrorKind.divisionByZero,
          ),
        ),
      );
      expect(
        isNoResult(const CalcException(CalcErrorKind.divisionByZero)),
        isTrue,
      );
      expect(isNoResult(const CalcException(CalcErrorKind.domain)), isFalse);
    });
    test('same unit returns the input', () {
      final u = catalog.category('time')!.unit('s')!;
      expect(convert(Value.fromInt(5), u, u), Value.fromInt(5));
    });
    test('names fall back to English, then the symbol', () {
      final u = catalog.category('length')!.unit('m')!;
      expect(u.name('fr'), 'Metre');
      expect(u.name('hi'), 'मीटर');
      const bare = UnitCategory(id: 'x', names: {}, icon: 'x', units: []);
      expect(bare.name('en'), 'x');
    });
  });

  group('parsing', () {
    test('factor formats', () {
      expect(parseFactor('5/9').r, Rational.fromInt(5, 9));
      expect(parseFactor('1.5E-3').r, Rational.parse('0.0015'));
      expect(parseFactor(' 1 / 4 ').r, Rational.fromInt(1, 4));
      expect(parseFactor('180/pi').exact, isFalse);
      for (final bad in ['x', '1/0', '1/2/3', '']) {
        expect(() => parseFactor(bad), throwsFormatException, reason: bad);
      }
    });

    test('malformed catalogs are rejected with a clear error', () {
      for (final bad in [
        '[]',
        '{"categories": [1]}',
        '{"categories": [{"id": "a", "units": []}]}',
        '{"categories": [{"id": "a", "base": "x", "units": [1]}]}',
        '{"categories": [{"id": "a", "base": "x", "units": '
            '[{"id": "y", "symbol": "y", "factor": "1"}]}]}',
        '{"categories": [{"id": "a", "base": "y", "units": '
            '[{"id": "y", "symbol": "y", "factor": "1"},'
            ' {"id": "y", "symbol": "y", "factor": "2"}]}]}',
        '{"categories": [{"id": "a", "base": "y", "units": '
            '[{"id": "y", "factor": "1"}]}]}',
      ]) {
        expect(
          () => UnitCatalog.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('a minimal catalog with defaults', () {
      final c = UnitCatalog.parse(
        '{"categories": [{"id": "a", "base": "y", "units": '
        '[{"id": "y", "symbol": "y", "factor": "1"}]}]}',
      );
      final cat = c.category('a')!;
      expect(cat.icon, 'category');
      expect(cat.name('en'), 'a');
      expect(cat.unit('y')!.name('en'), 'y');
      expect(c.category('nope'), isNull);
    });
  });
}

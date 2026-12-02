// Long JSON fixtures are split across lines on purpose.
// ignore_for_file: no_adjacent_strings_in_list

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/converter/data/currency_repository.dart';
import 'package:calculator/features/converter/domain/currency.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rational/rational.dart';

import '../../helpers.dart';

final catalog = UnitCatalog.parse(
  File('assets/units/units.json').readAsStringSync(),
);
UnitCategory cat(String id) => catalog.category(id)!;

void main() {
  group('CurrencyRates', () {
    test('parses the API response', () {
      final r = CurrencyRates.fromApiJson(sampleRatesJson)!;
      expect(r.perUsd['INR'], Rational.parse('83.5'));
      expect(r.updatedAt.isUtc, isTrue);
      expect(r.updatedAt.millisecondsSinceEpoch, 1795824001000);
    });

    test('rejects anything unexpected', () {
      for (final bad in [
        'not json',
        '[]',
        '{"result":"error"}',
        '{"result":"success","base_code":"EUR","time_last_update_unix":1,'
            '"rates":{"USD":1,"INR":2}}',
        '{"result":"success","base_code":"USD","time_last_update_unix":"x",'
            '"rates":{}}',
        '{"result":"success","base_code":"USD","time_last_update_unix":1,'
            '"rates":{"USD":1}}',
      ]) {
        expect(CurrencyRates.fromApiJson(bad), isNull, reason: bad);
      }
    });

    test('skips bad codes and non-positive rates', () {
      final r = CurrencyRates.fromApiJson(
        '{"result":"success","base_code":"USD","time_last_update_unix":1,'
        '"rates":{"USD":1,"INR":83,"bad":5,"ZZZ":0,"XXX":"7"}}',
      )!;
      expect(r.perUsd.keys, unorderedEquals(['USD', 'INR']));
    });

    test('category: popular currencies first, then A–Z', () {
      final r = CurrencyRates(
        updatedAt: DateTime.utc(2026),
        perUsd: {
          for (final c in ['ZAR', 'BRL', 'USD', 'INR', 'XAF', 'EUR'])
            c: Rational.one,
        },
      );
      final c = r.toCategory();
      expect(c.units.map((u) => u.id), [
        'INR',
        'USD',
        'EUR',
        'ZAR',
        'BRL',
        'XAF',
      ]);
      expect(c.unit('INR')!.name('en'), 'Indian rupee');
      expect(c.unit('XAF')!.name('en'), 'XAF');
      expect(c.defaults, ('USD', 'INR'));
    });

    test('converts through USD', () {
      final c = CurrencyRates.fromApiJson(sampleRatesJson)!.toCategory();
      final inr = convert(Value.fromInt(100), c.unit('USD')!, c.unit('INR')!);
      expect(inr.r, Rational.fromInt(8350));
      final eur = convert(Value.fromInt(92), c.unit('EUR')!, c.unit('USD')!);
      expect(eur.r, Rational.fromInt(100));
    });

    test('cache JSON round trip and corrupt cache', () {
      final r = CurrencyRates.fromApiJson(sampleRatesJson)!;
      final back = CurrencyRates.fromJson(jsonDecode(jsonEncode(r.toJson())))!;
      expect(back.perUsd, r.perUsd);
      expect(back.updatedAt, r.updatedAt);
      expect(CurrencyRates.fromJson('x'), isNull);
      expect(
        CurrencyRates.fromJson({'updatedAt': 1, 'perUsd': <String, String>{}}),
        isNull,
      );
      expect(
        CurrencyRates.fromJson({
          'updatedAt': 1,
          'perUsd': {'INR': '1/0', 'USD': 'x', 'EUR': '9/10'},
        })!.perUsd.keys,
        ['EUR'],
      );
    });
  });

  group('CurrencyRepository', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1795824001000);

    test('fetch caches good rates; GET only, no user data', () async {
      final store = InMemoryKeyValueStore();
      late http.Request seen;
      final repo = CurrencyRepository(
        store,
        MockClient((req) async {
          seen = req;
          return http.Response(sampleRatesJson, 200);
        }),
        now: () => now,
      );
      expect(repo.cached(), isNull);
      expect(repo.isStale(null), isTrue);
      final r = await repo.fetch();
      expect(r, isNotNull);
      expect(seen.method, 'GET');
      expect(seen.url, CurrencyRepository.endpoint);
      expect(seen.body, isEmpty);
      expect(repo.cached()!.perUsd['INR'], Rational.parse('83.5'));
      expect(repo.isStale(r), isFalse);
    });

    test('stale after 12 hours', () {
      final repo = CurrencyRepository(
        InMemoryKeyValueStore(),
        offlineClient(),
        now: () => now.add(const Duration(hours: 13)),
      );
      expect(repo.isStale(CurrencyRates.fromApiJson(sampleRatesJson)), isTrue);
    });

    test(
      'server errors, bad bodies and network failures keep the cache',
      () async {
        for (final client in [
          offlineClient(),
          ratesClient('{"result":"error"}'),
          MockClient((_) async => throw const SocketException('down')),
          MockClient((_) async => throw TimeoutException('slow')),
        ]) {
          final store = InMemoryKeyValueStore({'converter.rates': 'keep'});
          final repo = CurrencyRepository(store, client);
          expect(await repo.fetch(), isNull);
          expect(store.values['converter.rates'], 'keep');
        }
      },
    );

    test('corrupt cache reads as no rates', () {
      final repo = CurrencyRepository(
        InMemoryKeyValueStore({'converter.rates': '{oops'}),
        offlineClient(),
      );
      expect(repo.cached(), isNull);
    });
  });

  group('CurrencyController', () {
    test('downloads when missing, then keeps fresh rates', () async {
      var calls = 0;
      final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final fresh = sampleRatesJson.replaceFirst('1795824001', '$nowUnix');
      final c = testContainer(
        client: MockClient((_) async {
          calls++;
          return http.Response(fresh, 200);
        }),
      );
      expect(c.read(currencyProvider).rates, isNull);
      final pending = c.read(currencyProvider.notifier).refresh();
      expect(c.read(currencyProvider).status, RatesStatus.loading);
      await c.read(currencyProvider.notifier).refresh(); // ignored
      await pending;
      expect(c.read(currencyProvider).status, RatesStatus.idle);
      expect(c.read(currencyProvider).rates, isNotNull);
      // Fresh: a non-forced refresh does nothing.
      await c.read(currencyProvider.notifier).refresh();
      expect(calls, 1);
      await c.read(currencyProvider.notifier).refresh(force: true);
      expect(calls, 2);
    });

    test('a failed download keeps old rates and reports offline', () async {
      final store = InMemoryKeyValueStore({
        'converter.rates': jsonEncode(
          CurrencyRates.fromApiJson(sampleRatesJson)!.toJson(),
        ),
      });
      final c = testContainer(store: store);
      await c.read(currencyProvider.notifier).refresh(force: true);
      final s = c.read(currencyProvider);
      expect(s.status, RatesStatus.failed);
      expect(s.rates, isNotNull);
    });
  });

  group('ConverterState', () {
    test('parses typed input', () {
      ConverterState s(String t) => ConverterState(input: t);
      expect(s('1,234.5').value, Value(Rational.parse('1234.5')));
      expect(s('-2').value, Value.fromInt(-2));
      for (final t in ['', '-', '.', '1.2.3', '--1']) {
        expect(s(t).value, isNull, reason: t);
      }
    });

    test('pair falls back to defaults when units are unknown', () {
      final length = cat('length');
      expect(const ConverterState().pairFor(length), ('km', 'mi'));
      expect(
        const ConverterState(pairs: {'length': ('ft', 'nope')}).pairFor(length),
        ('km', 'mi'),
      );
      expect(
        const ConverterState(pairs: {'length': ('ft', 'm')}).pairFor(length),
        ('ft', 'm'),
      );
    });

    test('convertInput', () {
      final length = cat('length');
      expect(
        convertInput(const ConverterState(), length, 'm'),
        Value.fromInt(1000),
      );
      expect(
        convertInput(const ConverterState(input: ''), length, 'm'),
        isNull,
      );
      expect(convertInput(const ConverterState(), length, 'nope'), isNull);
      final fuel = cat('fuel');
      expect(
        convertInput(
          const ConverterState(input: '0', pairs: {'fuel': ('l100km', 'kmpl')}),
          fuel,
          'kmpl',
        ),
        isNull,
        reason: '0 L/100 km has no km/L value',
      );
    });

    test('JSON round trip and garbage', () {
      const s = ConverterState(
        categoryId: 'length',
        pairs: {'length': ('ft', 'm')},
        input: '12',
        favourites: ['length|ft|m'],
      );
      final back = ConverterState.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect(back.categoryId, 'length');
      expect(back.pairs, s.pairs);
      expect(back.input, '12');
      expect(back.favourites, s.favourites);
      final junk = ConverterState.fromJson(const {
        'category': 5,
        'pairs': {
          'a': 'x',
          'b': ['1'],
          'c': ['1', 2],
        },
        'input': 3,
        'favourites': [1, 'ok'],
      });
      expect(junk.categoryId, currencyCategoryId);
      expect(junk.pairs, isEmpty);
      expect(junk.input, '1');
      expect(junk.favourites, ['ok']);
      expect(ConverterState.fromJson(null).input, '1');
    });
  });

  group('ConverterController', () {
    test('select, set units, swap carries the result', () {
      final store = InMemoryKeyValueStore();
      final c = testContainer(store: store);
      final ctrl = c.read(converterProvider.notifier)
        ..selectCategory('length')
        ..setFrom(cat('length'), 'm')
        ..setTo(cat('length'), 'cm')
        ..setInput('2.5');
      expect(
        convertInput(c.read(converterProvider), cat('length'), 'cm'),
        Value.fromInt(250),
      );
      ctrl.swap(cat('length'));
      final s = c.read(converterProvider);
      expect(s.pairFor(cat('length')), ('cm', 'm'));
      expect(s.input, '250');
      // Persisted.
      final again = testContainer(store: store).read(converterProvider);
      expect(again.categoryId, 'length');
      expect(again.input, '250');
    });

    test('swap with no input keeps the input', () {
      final c = testContainer();
      c.read(converterProvider.notifier)
        ..setInput('')
        ..swap(cat('length'));
      expect(c.read(converterProvider).input, '');
    });

    test('favourites toggle and apply', () {
      final c = testContainer();
      final ctrl = c.read(converterProvider.notifier)
        ..selectCategory('temperature');
      expect(ctrl.isFavourite(cat('temperature')), isFalse);
      ctrl.toggleFavourite(cat('temperature'));
      expect(c.read(converterProvider).favourites, ['temperature|C|F']);
      expect(ctrl.isFavourite(cat('temperature')), isTrue);
      ctrl
        ..selectCategory('length')
        ..applyFavourite('temperature|C|F');
      expect(c.read(converterProvider).categoryId, 'temperature');
      ctrl
        ..applyFavourite('broken')
        ..toggleFavourite(cat('temperature'));
      expect(c.read(converterProvider).favourites, isEmpty);
    });

    test('corrupt saved state starts fresh', () {
      final c = testContainer(
        store: InMemoryKeyValueStore({'converter.state': '{nope'}),
      );
      expect(c.read(converterProvider).categoryId, currencyCategoryId);
    });
  });
}

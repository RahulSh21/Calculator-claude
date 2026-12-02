import 'dart:convert';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/converter/data/currency_repository.dart';
import 'package:calculator/features/converter/domain/currency.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';
import 'package:rational/rational.dart';

final unitCatalogProvider = FutureProvider<UnitCatalog>(
  // Loaded once per app run, so no bundle cache (a cached future would also
  // leak between widget tests and never complete).
  (ref) async => UnitCatalog.parse(
    await rootBundle.loadString('assets/units/units.json', cache: false),
  ),
);

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final currencyRepositoryProvider = Provider<CurrencyRepository>(
  (ref) => CurrencyRepository(
    ref.watch(keyValueStoreProvider),
    ref.watch(httpClientProvider),
  ),
);

// ------------------------------------------------------------------ currency

enum RatesStatus { idle, loading, failed }

@immutable
class CurrencyState {
  const new({this.rates, this.status = RatesStatus.idle});

  final CurrencyRates? rates;
  final RatesStatus status;
}

final currencyProvider = NotifierProvider<CurrencyController, CurrencyState>(
  CurrencyController.new,
);

class CurrencyController extends Notifier<CurrencyState> {
  CurrencyRepository get _repo => ref.read(currencyRepositoryProvider);

  @override
  CurrencyState build() =>
      CurrencyState(rates: ref.watch(currencyRepositoryProvider).cached());

  /// Downloads rates when they are missing or older than 12 hours
  /// (or always, when [force]). Keeps the old rates if the download fails.
  Future<void> refresh({bool force = false}) async {
    if (state.status == RatesStatus.loading) return;
    if (!force && !_repo.isStale(state.rates)) return;
    state = CurrencyState(rates: state.rates, status: RatesStatus.loading);
    final fresh = await _repo.fetch();
    if (!ref.mounted) return;
    state = CurrencyState(
      rates: fresh ?? state.rates,
      status: fresh == null ? RatesStatus.failed : RatesStatus.idle,
    );
  }
}

// ----------------------------------------------------------------- converter

@immutable
class ConverterState {
  const new({
    this.categoryId = currencyCategoryId,
    this.pairs = const {},
    this.input = '1',
    this.favourites = const [],
  });
  factory fromJson(Object? json) {
    if (json is! Map) return const ConverterState();
    final pairs = <String, (String, String)>{};
    final rawPairs = json['pairs'];
    if (rawPairs is Map) {
      for (final e in rawPairs.entries) {
        final v = e.value;
        if (e.key is String &&
            v is List &&
            v.length == 2 &&
            v.every((x) => x is String)) {
          pairs[e.key as String] = (v[0] as String, v[1] as String);
        }
      }
    }
    final favs = json['favourites'];
    return ConverterState(
      categoryId: json['category'] is String
          ? json['category'] as String
          : currencyCategoryId,
      pairs: pairs,
      input: json['input'] is String ? json['input'] as String : '1',
      favourites: favs is List ? favs.whereType<String>().toList() : const [],
    );
  }

  final String categoryId;

  /// Chosen `(from, to)` unit ids per category.
  final Map<String, (String, String)> pairs;

  /// What the user typed, as typed.
  final String input;

  /// `category|from|to` keys.
  final List<String> favourites;

  ConverterState copyWith({
    String? categoryId,
    Map<String, (String, String)>? pairs,
    String? input,
    List<String>? favourites,
  }) => ConverterState(
    categoryId: categoryId ?? this.categoryId,
    pairs: pairs ?? this.pairs,
    input: input ?? this.input,
    favourites: favourites ?? this.favourites,
  );

  /// The pair for [category], falling back to its defaults when the stored
  /// units no longer exist (e.g. a currency the API dropped).
  (String, String) pairFor(UnitCategory category) {
    final p = pairs[category.id];
    if (p != null &&
        category.unit(p.$1) != null &&
        category.unit(p.$2) != null) {
      return p;
    }
    return category.defaults;
  }

  /// The typed value, or null while empty / incomplete (`-`, `.`).
  Value? get value {
    final cleaned = input.replaceAll(RegExp(r'[,\s]'), '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned == '.') return null;
    final r = Rational.tryParse(cleaned);
    return r == null ? null : Value(r);
  }

  Map<String, Object> toJson() => {
    'category': categoryId,
    'pairs': {
      for (final e in pairs.entries) e.key: [e.value.$1, e.value.$2],
    },
    'input': input,
    'favourites': favourites,
  };
}

/// The value of [state]'s input in [to], or null when there's nothing to show.
/// `0 L/100 km` etc. has no answer and also returns null.
Value? convertInput(ConverterState state, UnitCategory category, String to) {
  final v = state.value;
  if (v == null) return null;
  final (fromId, _) = state.pairFor(category);
  final from = category.unit(fromId);
  final target = category.unit(to);
  if (from == null || target == null) return null;
  try {
    return convert(v, from, target);
  } on CalcException {
    return null;
  }
}

final converterProvider = NotifierProvider<ConverterController, ConverterState>(
  ConverterController.new,
);

class ConverterController extends Notifier<ConverterState> {
  static const _key = 'converter.state';

  KeyValueStore get _store => ref.read(keyValueStoreProvider);

  @override
  ConverterState build() {
    final raw = ref.watch(keyValueStoreProvider).getString(_key);
    if (raw == null) return const ConverterState();
    try {
      return ConverterState.fromJson(jsonDecode(raw));
    } on FormatException {
      return const ConverterState();
    }
  }

  void _set(ConverterState next) {
    state = next;
    _store.setString(_key, jsonEncode(next.toJson())).ignore();
  }

  void selectCategory(String id) => _set(state.copyWith(categoryId: id));

  /// Opens a conversion (from voice input).
  void open({
    required String category,
    required String from,
    required String to,
    required String input,
  }) => _set(
    state.copyWith(
      categoryId: category,
      pairs: {...state.pairs, category: (from, to)},
      input: input,
    ),
  );

  void setInput(String text) => _set(state.copyWith(input: text));

  void setFrom(UnitCategory c, String unitId) {
    final (_, to) = state.pairFor(c);
    _setPair(c, (unitId, to));
  }

  void setTo(UnitCategory c, String unitId) {
    final (from, _) = state.pairFor(c);
    _setPair(c, (from, unitId));
  }

  /// Swaps the units and carries the current result over as the new input.
  void swap(UnitCategory c) {
    final (from, to) = state.pairFor(c);
    final result = convertInput(state, c, to);
    _set(
      state.copyWith(
        pairs: {...state.pairs, c.id: (to, from)},
        input: result == null ? state.input : _plain(result),
      ),
    );
  }

  void _setPair(UnitCategory c, (String, String) pair) =>
      _set(state.copyWith(pairs: {...state.pairs, c.id: pair}));

  static String favouriteKey(String category, String from, String to) =>
      '$category|$from|$to';

  bool isFavourite(UnitCategory c) {
    final (from, to) = state.pairFor(c);
    return state.favourites.contains(favouriteKey(c.id, from, to));
  }

  void toggleFavourite(UnitCategory c) {
    final (from, to) = state.pairFor(c);
    final key = favouriteKey(c.id, from, to);
    _set(
      state.copyWith(
        favourites: state.favourites.contains(key)
            ? (List.of(state.favourites)..remove(key))
            : [...state.favourites, key],
      ),
    );
  }

  /// Opens a favourite: its category and both units.
  void applyFavourite(String key) {
    final parts = key.split('|');
    if (parts.length != 3) return;
    _set(
      state.copyWith(
        categoryId: parts[0],
        pairs: {...state.pairs, parts[0]: (parts[1], parts[2])},
      ),
    );
  }

  /// Plain text for the input field (`-1234.5`, `1.5E20`).
  static String _plain(Value v) =>
      const NumberFormatter(NumberFormatStyle.international).plain(v);
}

import 'dart:async';
import 'dart:convert';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/converter/domain/currency.dart';
import 'package:http/http.dart' as http;

/// Downloads and caches exchange rates.
///
/// Source: https://www.exchangerate-api.com open access endpoint (no key,
/// daily updates, attribution required — shown in the converter). Only a
/// plain GET is sent; no user data leaves the phone.
class CurrencyRepository {
  new(this._store, this._client, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static final Uri endpoint = Uri.parse(
    'https://open.er-api.com/v6/latest/USD',
  );
  static const _key = 'converter.rates';

  /// Rates are refreshed when older than this.
  static const maxAge = Duration(hours: 12);
  static const timeout = Duration(seconds: 10);

  final KeyValueStore _store;
  final http.Client _client;
  final DateTime Function() _now;

  CurrencyRates? cached() {
    final raw = _store.getString(_key);
    if (raw == null) return null;
    try {
      return CurrencyRates.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  bool isStale(CurrencyRates? rates) =>
      rates == null || _now().difference(rates.updatedAt) > maxAge;

  /// Fetches fresh rates and caches them. Returns null when offline or the
  /// response is unusable (the cache is left untouched).
  Future<CurrencyRates?> fetch() async {
    try {
      final response = await _client.get(endpoint).timeout(timeout);
      if (response.statusCode != 200) return null;
      final rates = CurrencyRates.fromApiJson(response.body);
      if (rates == null) return null;
      await _store.setString(_key, jsonEncode(rates.toJson()));
      return rates;
    } on Exception {
      return null;
    }
  }
}

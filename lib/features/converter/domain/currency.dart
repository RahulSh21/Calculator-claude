import 'dart:convert';

import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:meta/meta.dart';
import 'package:rational/rational.dart';

/// Exchange rates against the US dollar (`1 USD = rate × currency`).
@immutable
class CurrencyRates {
  const new({required this.updatedAt, required this.perUsd});

  /// Parses the open.er-api.com `/v6/latest/USD` response.
  /// Returns null for anything unexpected.
  static CurrencyRates? fromApiJson(String body) {
    try {
      final json = jsonDecode(body);
      if (json is! Map ||
          json['result'] != 'success' ||
          json['base_code'] != 'USD') {
        return null;
      }
      final updated = json['time_last_update_unix'];
      final rates = json['rates'];
      if (updated is! int || rates is! Map) return null;
      final perUsd = <String, Rational>{};
      for (final e in rates.entries) {
        final code = e.key;
        final rate = e.value;
        if (code is! String || !_code.hasMatch(code) || rate is! num) {
          continue;
        }
        final r = Rational.tryParse(rate.toString());
        if (r != null && r.signum > 0) perUsd[code] = r;
      }
      if (!perUsd.containsKey('USD') || perUsd.length < 2) return null;
      return CurrencyRates(
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          updated * 1000,
          isUtc: true,
        ),
        perUsd: perUsd,
      );
    } on FormatException {
      return null;
    }
  }

  static final RegExp _code = RegExp(r'^[A-Z]{3}$');

  final DateTime updatedAt;
  final Map<String, Rational> perUsd;

  /// A converter category with one unit per currency (base: USD).
  UnitCategory toCategory() {
    final codes = perUsd.keys.toList()
      ..sort((a, b) {
        final ia = popularCurrencies.indexOf(a);
        final ib = popularCurrencies.indexOf(b);
        if (ia >= 0 || ib >= 0) {
          return (ia < 0 ? 999 : ia).compareTo(ib < 0 ? 999 : ib);
        }
        return a.compareTo(b);
      });
    return UnitCategory(
      id: currencyCategoryId,
      names: const {'en': 'Currency', 'hi': 'मुद्रा'},
      icon: 'currency_exchange',
      defaultPair: const ('USD', 'INR'),
      units: [
        for (final code in codes)
          UnitDef(
            id: code,
            symbol: code,
            names: {'en': currencyNames[code] ?? code},
            // 1 unit of `code` in USD, exact for the published rate, so
            // 100 USD at 83.5 is exactly 8,350 INR.
            factor: Value(perUsd[code]!.inverse),
          ),
      ],
    );
  }

  Map<String, Object> toJson() => {
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'perUsd': {for (final e in perUsd.entries) e.key: e.value.toString()},
  };

  static CurrencyRates? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = json['updatedAt'];
    final rates = json['perUsd'];
    if (at is! int || rates is! Map) return null;
    final perUsd = <String, Rational>{};
    for (final e in rates.entries) {
      if (e.key is! String || e.value is! String) continue;
      final parts = (e.value as String).split('/');
      final n = BigInt.tryParse(parts.first);
      final d = parts.length == 2 ? BigInt.tryParse(parts[1]) : BigInt.one;
      if (n == null || d == null || d == BigInt.zero) continue;
      perUsd[e.key as String] = Rational(n, d);
    }
    if (perUsd.isEmpty) return null;
    return CurrencyRates(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      perUsd: perUsd,
    );
  }
}

const currencyCategoryId = 'currency';

/// Shown first, in this order (most used from India first).
const popularCurrencies = [
  'INR', 'USD', 'EUR', 'GBP', 'AED', 'SAR', 'SGD', 'AUD', 'CAD', 'JPY', //
  'CNY', 'CHF', 'HKD', 'NZD', 'QAR', 'KWD', 'OMR', 'BHD', 'MYR', 'THB',
  'NPR', 'LKR', 'BDT', 'ZAR', 'KRW',
];

const currencyNames = {
  'AED': 'UAE dirham',
  'AUD': 'Australian dollar',
  'BDT': 'Bangladeshi taka',
  'BHD': 'Bahraini dinar',
  'BRL': 'Brazilian real',
  'CAD': 'Canadian dollar',
  'CHF': 'Swiss franc',
  'CNY': 'Chinese yuan',
  'DKK': 'Danish krone',
  'EUR': 'Euro',
  'GBP': 'British pound',
  'HKD': 'Hong Kong dollar',
  'IDR': 'Indonesian rupiah',
  'INR': 'Indian rupee',
  'JPY': 'Japanese yen',
  'KRW': 'South Korean won',
  'KWD': 'Kuwaiti dinar',
  'LKR': 'Sri Lankan rupee',
  'MXN': 'Mexican peso',
  'MYR': 'Malaysian ringgit',
  'NOK': 'Norwegian krone',
  'NPR': 'Nepalese rupee',
  'NZD': 'New Zealand dollar',
  'OMR': 'Omani rial',
  'PHP': 'Philippine peso',
  'PKR': 'Pakistani rupee',
  'QAR': 'Qatari riyal',
  'RUB': 'Russian rouble',
  'SAR': 'Saudi riyal',
  'SEK': 'Swedish krona',
  'SGD': 'Singapore dollar',
  'THB': 'Thai baht',
  'TRY': 'Turkish lira',
  'USD': 'US dollar',
  'ZAR': 'South African rand',
};

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small synchronous-read key/value store for public (non-vault) settings
/// and calculator history.
///
/// Never store vault data here: it is not encrypted. Vault data lives in the
/// SQLCipher index (M4+).
abstract interface class KeyValueStore {
  String? getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

/// Backed by platform preferences with an in-memory read cache.
class PrefsKeyValueStore implements KeyValueStore {
  new _(this._prefs);

  static Future<PrefsKeyValueStore> create() async => PrefsKeyValueStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  final SharedPreferencesWithCache _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// For tests and previews.
class InMemoryKeyValueStore implements KeyValueStore {
  new([Map<String, String>? initial]) : values = {...?initial};

  final Map<String, String> values;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}

/// Overridden in `bootstrap` with [PrefsKeyValueStore].
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => InMemoryKeyValueStore(),
);

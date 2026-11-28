import 'dart:convert';

import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/domain/history_entry.dart';

/// Stores the latest calculations, newest first.
class HistoryRepository {
  new(this._store);

  static const maxEntries = 100;
  static const _key = 'calc.history';

  final KeyValueStore _store;

  List<HistoryEntry> load() {
    final raw = _store.getString(_key);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list.map(HistoryEntry.fromJson).nonNulls.toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> save(List<HistoryEntry> entries) => entries.isEmpty
      ? _store.remove(_key)
      : _store.setString(
          _key,
          jsonEncode([for (final e in entries.take(maxEntries)) e.toJson()]),
        );
}

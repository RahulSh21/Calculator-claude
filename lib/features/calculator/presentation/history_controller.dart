import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/data/history_repository.dart';
import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(keyValueStoreProvider)),
);

final historyProvider = NotifierProvider<HistoryController, List<HistoryEntry>>(
  HistoryController.new,
);

class HistoryController extends Notifier<List<HistoryEntry>> {
  @override
  List<HistoryEntry> build() => ref.watch(historyRepositoryProvider).load();

  void _set(List<HistoryEntry> next) {
    state = next;
    ref.read(historyRepositoryProvider).save(next).ignore();
  }

  void add(HistoryEntry entry) =>
      _set([entry, ...state].take(HistoryRepository.maxEntries).toList());

  void remove(HistoryEntry entry) => _set([...state]..remove(entry));

  /// Puts an entry back (undo after swipe-to-delete).
  void insert(int index, HistoryEntry entry) =>
      _set([...state]..insert(index.clamp(0, state.length), entry));

  void clear() => _set(const []);
}

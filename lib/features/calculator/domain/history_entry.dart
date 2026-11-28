import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:meta/meta.dart';

/// One finished calculation.
@immutable
class HistoryEntry {
  const new({required this.tokens, required this.result, required this.at});

  final List<String> tokens;
  final Value result;
  final DateTime at;

  Map<String, Object> toJson() => {
    't': tokens,
    'r': valueToken(result),
    'at': at.millisecondsSinceEpoch,
  };

  /// Returns null for malformed records (they are skipped, never crash).
  static HistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final tokens = json['t'];
    final result = json['r'];
    final at = json['at'];
    if (tokens is! List || result is! String || at is! int) return null;
    try {
      return HistoryEntry(
        tokens: tokens.cast<String>().toList(),
        result: parseValueToken(result),
        at: DateTime.fromMillisecondsSinceEpoch(at),
      );
    } on Object {
      return null;
    }
  }
}

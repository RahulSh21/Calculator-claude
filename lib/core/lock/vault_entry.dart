import 'package:calculator/core/storage/key_value_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// Keypad keys that can be chosen as the hidden vault key
/// (ARCHITECTURE.md §6). "−" is the default.
enum VaultKey { minus, plus, times, divide, percent, equals }

/// Which key opens the vault, and whether it needs a long-press.
@immutable
class VaultKeyConfig {
  const new({this.key = VaultKey.minus, this.longPress = false});

  /// Parses the stored form `"<key>"` or `"<key>:long"`.
  factory parse(String? stored) {
    if (stored == null) return const VaultKeyConfig();
    final parts = stored.split(':');
    final key = VaultKey.values.where((k) => k.name == parts.first).firstOrNull;
    if (key == null) return const VaultKeyConfig();
    return VaultKeyConfig(
      key: key,
      longPress: parts.length > 1 && parts[1] == 'long',
    );
  }

  final VaultKey key;
  final bool longPress;

  String get stored => longPress ? '${key.name}:long' : key.name;

  @override
  bool operator ==(Object other) =>
      other is VaultKeyConfig &&
      other.key == key &&
      other.longPress == longPress;

  @override
  int get hashCode => Object.hash(key, longPress);
}

/// Where the calculator hands keypad input to the (future) vault.
///
/// M1 ships only [InactiveVaultEntryHook]: nothing happens and nothing is
/// stored. M4 replaces it with the real lock state machine, which checks the
/// PIN against an Argon2id hash in constant time.
abstract interface class VaultEntryHook {
  /// Long-press of the vault key (starts vault setup when none exists).
  void onSetupGesture();

  /// Digits typed immediately before the vault key. Implementations must not
  /// log or persist [digits]. The calculator keeps working normally whatever
  /// this returns.
  Future<void> onPinCandidate(String digits);
}

class InactiveVaultEntryHook implements VaultEntryHook {
  const new();

  @override
  void onSetupGesture() {}

  @override
  Future<void> onPinCandidate(String digits) async {}
}

const vaultKeyStorageKey = 'vault.key';

/// The configured vault key. Only changeable from inside the vault (M10).
final vaultKeyConfigProvider = Provider<VaultKeyConfig>(
  (ref) => VaultKeyConfig.parse(
    ref.watch(keyValueStoreProvider).getString(vaultKeyStorageKey),
  ),
);

final vaultEntryHookProvider = Provider<VaultEntryHook>(
  (ref) => const InactiveVaultEntryHook(),
);

import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HistoryPage extends ConsumerWidget {
  const new({super.key});

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.clearHistoryConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          TextButton(
            key: const Key('confirm_clear_history'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.clear),
          ),
        ],
      ),
    );
    if (ok ?? false) ref.read(historyProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final entries = ref.watch(historyProvider);
    final fmt = NumberFormatter(ref.watch(settingsProvider).numberFormat);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.history),
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              key: const Key('clear_history'),
              tooltip: l.clearHistory,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClear(context, ref),
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(child: Text(l.historyEmpty))
          : ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final entry = entries[i];
                return Dismissible(
                  key: ObjectKey(entry),
                  background: ColoredBox(
                    color: theme.colorScheme.errorContainer,
                  ),
                  onDismissed: (_) => _deleted(context, ref, i, entry),
                  child: ListTile(
                    onTap: () {
                      ref.read(calculatorProvider.notifier).reuse(entry);
                      context.pop();
                    },
                    onLongPress: () async {
                      await Clipboard.setData(
                        ClipboardData(text: fmt.plain(entry.result)),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l.copied)));
                      }
                    },
                    title: Text(
                      fmt.expression(entry.tokens),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyLarge!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    subtitle: Text(
                      '= ${fmt.format(entry.result)}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _deleted(
    BuildContext context,
    WidgetRef ref,
    int index,
    HistoryEntry entry,
  ) {
    final l = AppLocalizations.of(context);
    final history = ref.read(historyProvider.notifier)..remove(entry);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(l.deleted),
          action: SnackBarAction(
            label: l.undo,
            onPressed: () => history.insert(index, entry),
          ),
        ),
      );
  }
}

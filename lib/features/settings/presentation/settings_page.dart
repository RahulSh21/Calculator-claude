import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Calculator settings. Vault settings are never shown here (M10 adds them
/// inside the vault only).
class SettingsPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall!.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        children: [
          header(l.theme),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              key: const Key('theme_selector'),
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text(l.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text(l.themeLight),
                ),
                ButtonSegment(value: ThemeMode.dark, label: Text(l.themeDark)),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => c.setThemeMode(v.single),
            ),
          ),
          header(l.numberFormat),
          RadioGroup<NumberFormatStyle>(
            groupValue: s.numberFormat,
            onChanged: (v) => c.setNumberFormat(v!),
            child: Column(
              children: [
                RadioListTile(
                  key: const Key('format_indian'),
                  value: NumberFormatStyle.indian,
                  title: Text(l.numberFormatIndian),
                  subtitle: const Text('12,34,567.89'),
                ),
                RadioListTile(
                  key: const Key('format_international'),
                  value: NumberFormatStyle.international,
                  title: Text(l.numberFormatInternational),
                  subtitle: const Text('1,234,567.89'),
                ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            key: const Key('haptics_switch'),
            title: Text(l.haptics),
            value: s.haptics,
            onChanged: (v) => c.setHaptics(enabled: v),
          ),
        ],
      ),
    );
  }
}

import 'package:calculator/app/router.dart';
import 'package:calculator/app/theme.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/widget/home_widget_sync.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CalculatorApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps the home-screen widget showing the last calculation.
    ref.watch(homeWidgetPublisherProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
      // material_ui ships its own Material/Cupertino localizations; the
      // generated list would wire in the legacy ones and crash in Hindi.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

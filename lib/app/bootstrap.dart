import 'package:calculator/app/app.dart';
import 'package:calculator/app/flavor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shared entry point for every flavor's `main_*.dart`.
void bootstrap(Flavor flavor) {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(AppConfig.fromEnvironment(flavor)),
      ],
      child: const CalculatorApp(),
    ),
  );
}

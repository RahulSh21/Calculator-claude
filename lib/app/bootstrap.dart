import 'dart:ui';

import 'package:calculator/app/app.dart';
import 'package:calculator/app/flavor.dart';
import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shared entry point for every flavor's `main_*.dart`.
Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await PrefsKeyValueStore.create();
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(AppConfig.fromEnvironment(flavor)),
        keyValueStoreProvider.overrideWithValue(store),
        deviceRegionProvider.overrideWithValue(
          PlatformDispatcher.instance.locale.countryCode,
        ),
      ],
      child: const CalculatorApp(),
    ),
  );
}

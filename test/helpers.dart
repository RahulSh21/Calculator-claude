import 'package:calculator/app/app.dart';
import 'package:calculator/app/flavor.dart';
import 'package:calculator/core/lock/vault_entry.dart';
import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Records what the calculator hands to the vault (for the M1 stub tests).
class RecordingVaultHook implements VaultEntryHook {
  final List<String> pins = [];
  int setupGestures = 0;

  @override
  void onSetupGesture() => setupGestures++;

  @override
  Future<void> onPinCandidate(String digits) async => pins.add(digits);
}

/// Sample open.er-api.com response (1 USD = 83.5 INR, 0.92 EUR, ...).
const sampleRatesJson = '''
{"result":"success","base_code":"USD","time_last_update_unix":1795824001,
 "rates":{"USD":1,"INR":83.5,"EUR":0.92,"GBP":0.79,"AED":3.6725,"JPY":151.2}}
''';

/// Offline by default: tests never reach the real network.
http.Client offlineClient() =>
    MockClient((_) async => http.Response('offline', 503));

http.Client ratesClient([String body = sampleRatesJson]) =>
    MockClient((_) async => http.Response(body, 200));

List<Override> testOverrides({
  KeyValueStore? store,
  VaultEntryHook? hook,
  Flavor flavor = Flavor.dev,
  http.Client? client,
}) => [
  appConfigProvider.overrideWithValue(AppConfig.fromEnvironment(flavor)),
  keyValueStoreProvider.overrideWithValue(store ?? InMemoryKeyValueStore()),
  httpClientProvider.overrideWithValue(client ?? offlineClient()),
  if (hook != null) vaultEntryHookProvider.overrideWithValue(hook),
];

ProviderContainer testContainer({
  KeyValueStore? store,
  VaultEntryHook? hook,
  http.Client? client,
}) {
  final c = ProviderContainer(
    overrides: testOverrides(store: store, hook: hook, client: client),
  );
  addTearDown(c.dispose);
  return c;
}

/// Pumps the whole app on a portrait phone-sized screen.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  KeyValueStore? store,
  VaultEntryHook? hook,
  Flavor flavor = Flavor.dev,
  Size size = const Size(400, 860),
  http.Client? client,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      ...testOverrides(
        store: store,
        hook: hook,
        flavor: flavor,
        client: client,
      ),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CalculatorApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

/// Taps keys by name, e.g. `tapKeys(tester, [CalcKey.d1, CalcKey.plus])`.
Future<void> tapKeys(WidgetTester tester, List<CalcKey> keys) async {
  for (final k in keys) {
    await tester.tap(find.byKey(ValueKey('key_${k.name}')));
    await tester.pump();
  }
}

String displayText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('calculator_display'))).data!;

String expressionText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('calculator_expression'))).data!;

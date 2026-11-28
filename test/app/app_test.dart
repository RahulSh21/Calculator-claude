import 'package:calculator/app/app.dart';
import 'package:calculator/app/flavor.dart';
import 'package:calculator/app/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({Flavor flavor = Flavor.dev}) => ProviderScope(
  overrides: [
    appConfigProvider.overrideWithValue(AppConfig.fromEnvironment(flavor)),
  ],
  child: const CalculatorApp(),
);

void main() {
  testWidgets('boots to the calculator screen', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calculator_display')), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('app title is "Calculator"', (tester) async {
    await tester.pumpWidget(_app(flavor: Flavor.prod));
    await tester.pumpAndSettle();

    final title = tester.widget<Title>(find.byType(Title)).title;
    expect(title, 'Calculator');
  });

  testWidgets('shows no login, vault or permission UI on first launch', (
    tester,
  ) async {
    await tester.pumpWidget(_app(flavor: Flavor.prod));
    await tester.pumpAndSettle();

    for (final word in ['Login', 'Sign in', 'Vault', 'Permission', 'PIN']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('theme mode defaults to system and can be changed', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.system);
    container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('AppConfig reports missing backend when no defines are given', () {
    final config = AppConfig.fromEnvironment(Flavor.staging);
    expect(config.flavor, Flavor.staging);
    expect(config.isProd, isFalse);
    expect(config.hasBackend, isFalse);
  });
}

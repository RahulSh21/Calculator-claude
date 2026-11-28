import 'package:calculator/main_dev.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app launches to the calculator', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calculator_display')), findsOneWidget);
  });
}

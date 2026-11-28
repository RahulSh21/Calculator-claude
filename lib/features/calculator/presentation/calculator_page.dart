import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home screen. The real keypad and engine arrive in M1.
class CalculatorPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Semantics(
              label: l10n.displayLabel,
              child: Text(
                '0',
                key: const Key('calculator_display'),
                style: Theme.of(context).textTheme.displayLarge,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

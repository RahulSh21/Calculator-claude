import 'package:calculator/features/calculator/presentation/calculator_page.dart';
import 'package:calculator/features/calculator/presentation/history_page.dart';
import 'package:calculator/features/settings/presentation/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

abstract final class Routes {
  static const calculator = '/';
  static const history = '/history';
  static const settings = '/settings';
}

/// App router. Vault routes are added in M4 behind a lock-state guard
/// (`redirect`), so they can never be reached from the public side.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.calculator,
    routes: [
      GoRoute(
        path: Routes.calculator,
        builder: (context, state) => const CalculatorPage(),
      ),
      GoRoute(
        path: Routes.history,
        builder: (context, state) => const HistoryPage(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

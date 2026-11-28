import 'package:calculator/features/calculator/presentation/calculator_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

abstract final class Routes {
  static const calculator = '/';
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
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

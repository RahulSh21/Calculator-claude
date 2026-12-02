import 'package:calculator/app/shell.dart';
import 'package:calculator/features/calculator/presentation/calculator_page.dart';
import 'package:calculator/features/calculator/presentation/history_page.dart';
import 'package:calculator/features/converter/presentation/converter_page.dart';
import 'package:calculator/features/settings/presentation/settings_page.dart';
import 'package:calculator/features/tools/presentation/tools_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

abstract final class Routes {
  static const calculator = '/';
  static const converter = '/converter';
  static const tools = '/tools';
  static const history = '/history';
  static const settings = '/settings';
}

/// App router (see docs/SCREEN_FLOW.md). Vault routes are added in M4 behind
/// a lock-state guard (`redirect`), so they can never be reached from the
/// public side.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.calculator,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.calculator,
                builder: (context, state) => const CalculatorPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.converter,
                builder: (context, state) => const ConverterPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.tools,
                builder: (context, state) => const ToolsPage(),
                routes: [
                  GoRoute(
                    path: ':tool',
                    redirect: (context, state) =>
                        ToolId.byName(state.pathParameters['tool']) == null
                        ? Routes.tools
                        : null,
                    builder: (context, state) =>
                        ToolId.byName(state.pathParameters['tool'])!.page(),
                  ),
                ],
              ),
            ],
          ),
        ],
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

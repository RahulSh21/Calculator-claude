import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Calculator / Converter (and Tools in M3) tabs: a bottom bar in portrait,
/// a side rail in landscape. Each tab keeps its state when you switch.
class AppShell extends StatelessWidget {
  const new({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  void _go(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final destinations = [
      (
        Icons.calculate_outlined,
        Icons.calculate,
        l.tabCalculator,
        'calculator',
      ),
      (Icons.swap_horiz, Icons.swap_horiz, l.tabConverter, 'converter'),
      (Icons.handyman_outlined, Icons.handyman, l.tabTools, 'tools'),
    ];

    if (size.width > size.height) {
      return Scaffold(
        body: SafeArea(
          right: false,
          child: Row(
            children: [
              NavigationRail(
                key: const Key('nav_rail'),
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _go,
                labelType: NavigationRailLabelType.all,
                minWidth: 64,
                destinations: [
                  for (final (icon, selected, label, id) in destinations)
                    NavigationRailDestination(
                      icon: Icon(icon, key: Key('tab_$id')),
                      selectedIcon: Icon(selected, key: Key('tab_$id')),
                      label: Text(label),
                    ),
                ],
              ),
              Expanded(child: navigationShell),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        key: const Key('nav_bar'),
        height: 64,
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _go,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final (icon, selected, label, id) in destinations)
            NavigationDestination(
              key: Key('tab_$id'),
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: label,
            ),
        ],
      ),
    );
  }
}

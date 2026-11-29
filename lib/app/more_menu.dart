import 'package:calculator/app/router.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// ⋮ menu shared by the public screens.
class MoreMenu extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      key: const Key('more_menu'),
      tooltip: l.more,
      onSelected: (_) => context.push(Routes.settings),
      itemBuilder: (_) => [
        PopupMenuItem(value: 'settings', child: Text(l.settings)),
      ],
    );
  }
}

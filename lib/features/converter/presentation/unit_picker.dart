import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom sheet listing a category's units, with search. Returns the chosen
/// unit id, or null when dismissed.
Future<String?> showUnitPicker({
  required BuildContext context,
  required UnitCategory category,
  required String selected,
  required String lang,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    maxChildSize: 0.95,
    builder: (context, scroll) => _UnitPicker(
      category: category,
      selected: selected,
      lang: lang,
      scroll: scroll,
    ),
  ),
);

class _UnitPicker extends StatefulWidget {
  const new({
    required this.category,
    required this.selected,
    required this.lang,
    required this.scroll,
  });

  final UnitCategory category;
  final String selected;
  final String lang;
  final ScrollController scroll;

  @override
  State<_UnitPicker> createState() => _UnitPickerState();
}

class _UnitPickerState extends State<_UnitPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final q = _query.toLowerCase();
    final units = widget.category.units
        .where(
          (u) =>
              q.isEmpty ||
              u.symbol.toLowerCase().contains(q) ||
              u.id.toLowerCase().contains(q) ||
              u.names.values.any((n) => n.toLowerCase().contains(q)),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('unit_search'),
            decoration: InputDecoration(
              hintText: l.searchUnits,
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: widget.scroll,
            itemCount: units.length,
            itemBuilder: (context, i) {
              final u = units[i];
              return ListTile(
                key: Key('pick_${u.id}'),
                selected: u.id == widget.selected,
                leading: SizedBox(
                  width: 72,
                  child: Text(
                    u.symbol,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                title: Text(u.name(widget.lang)),
                trailing: u.id == widget.selected
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, u.id),
              );
            },
          ),
        ),
      ],
    );
  }
}

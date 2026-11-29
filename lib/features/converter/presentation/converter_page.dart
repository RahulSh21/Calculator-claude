import 'package:calculator/app/more_menu.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/converter/domain/currency.dart';
import 'package:calculator/features/converter/domain/unit_catalog.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:calculator/features/converter/presentation/unit_picker.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const _icons = <String, IconData>{
  'currency_exchange': Icons.currency_exchange,
  'straighten': Icons.straighten,
  'square_foot': Icons.square_foot,
  'water_drop': Icons.water_drop_outlined,
  'scale': Icons.scale_outlined,
  'thermostat': Icons.thermostat,
  'speed': Icons.speed,
  'schedule': Icons.schedule,
  'storage': Icons.storage,
  'compress': Icons.compress,
  'bolt': Icons.bolt,
  'electric_bolt': Icons.electric_bolt,
  'local_gas_station': Icons.local_gas_station_outlined,
  'architecture': Icons.architecture,
};

/// Placeholder shown in the chip row before rates were ever downloaded.
const _currencyPlaceholder = UnitCategory(
  id: currencyCategoryId,
  names: {'en': 'Currency', 'hi': 'मुद्रा'},
  icon: 'currency_exchange',
  units: [],
);

class ConverterPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<ConverterPage> createState() => _ConverterPageState();
}

class _ConverterPageState extends ConsumerState<ConverterPage> {
  final _input = TextEditingController();

  ConverterController get _c => ref.read(converterProvider.notifier);

  @override
  void initState() {
    super.initState();
    _input.text = ref.read(converterProvider).input;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeRefreshRates(ref.read(converterProvider).categoryId);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  /// Rates are downloaded only when the currency tab is opened (and stale).
  void _maybeRefreshRates(String categoryId) {
    if (categoryId == currencyCategoryId) {
      ref.read(currencyProvider.notifier).refresh().ignore();
    }
  }

  void _selectCategory(String id) {
    _c.selectCategory(id);
    _maybeRefreshRates(id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final catalog = ref.watch(unitCatalogProvider);
    final state = ref.watch(converterProvider);
    final currency = ref.watch(currencyProvider);
    final lang = Localizations.localeOf(context).languageCode;

    // Keep the field in step with swaps / favourites.
    if (_input.text != state.input) {
      _input.value = TextEditingValue(
        text: state.input,
        selection: TextSelection.collapsed(offset: state.input.length),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: catalog.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (catalog) {
            final categories = [
              currency.rates?.toCategory() ?? _currencyPlaceholder,
              ...catalog.categories,
            ];
            final category =
                categories.where((c) => c.id == state.categoryId).firstOrNull ??
                categories.first;
            return Column(
              children: [
                _Header(title: l.tabConverter),
                _CategoryChips(
                  categories: categories,
                  selected: category.id,
                  lang: lang,
                  onSelected: _selectCategory,
                ),
                if (state.favourites.isNotEmpty)
                  _FavouriteChips(
                    favourites: state.favourites,
                    categories: categories,
                    onTap: (key) {
                      _c.applyFavourite(key);
                      _maybeRefreshRates(key.split('|').first);
                    },
                  ),
                Expanded(
                  child: category.units.isEmpty
                      ? _RatesMissing(status: currency.status)
                      : _ConverterBody(
                          category: category,
                          input: _input,
                          lang: lang,
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        const MoreMenu(),
      ],
    ),
  );
}

class _CategoryChips extends StatelessWidget {
  const new({
    required this.categories,
    required this.selected,
    required this.lang,
    required this.onSelected,
  });

  final List<UnitCategory> categories;
  final String selected;
  final String lang;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const Key('category_chips'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: Row(
      spacing: 8,
      children: [
        for (final c in categories)
          ChoiceChip(
            key: Key('category_${c.id}'),
            avatar: Icon(_icons[c.icon] ?? Icons.category, size: 18),
            label: Text(c.name(lang)),
            selected: c.id == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(c.id),
          ),
      ],
    ),
  );
}

class _FavouriteChips extends StatelessWidget {
  const new({
    required this.favourites,
    required this.categories,
    required this.onTap,
  });

  final List<String> favourites;
  final List<UnitCategory> categories;
  final ValueChanged<String> onTap;

  String _label(String key) {
    final [cat, from, to] = key.split('|');
    final c = categories.where((x) => x.id == cat).firstOrNull;
    String sym(String id) => c?.unit(id)?.symbol ?? id;
    return '${sym(from)} → ${sym(to)}';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView.separated(
      key: const Key('favourite_chips'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: favourites.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) => ActionChip(
        avatar: const Icon(Icons.star, size: 16),
        label: Text(_label(favourites[i])),
        onPressed: () => onTap(favourites[i]),
      ),
    ),
  );
}

class _ConverterBody extends ConsumerWidget {
  const new({required this.category, required this.input, required this.lang});

  final UnitCategory category;
  final TextEditingController input;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(converterProvider);
    final c = ref.read(converterProvider.notifier);
    final fmt = NumberFormatter(ref.watch(settingsProvider).numberFormat);
    final (fromId, toId) = state.pairFor(category);
    final from = category.unit(fromId)!;
    final to = category.unit(toId)!;
    final result = convertInput(state, category, toId);
    final favourite = c.isFavourite(category);
    final theme = Theme.of(context);

    Future<void> pick(String current, void Function(String) apply) async {
      final id = await showUnitPicker(
        context: context,
        category: category,
        selected: current,
        lang: lang,
      );
      if (id != null) apply(id);
    }

    String show(Value? v) => v == null ? l.noResult : fmt.format(v);

    return ListView(
      key: const Key('converter_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _UnitCard(
          label: l.from,
          unit: from,
          lang: lang,
          unitKey: const Key('from_unit'),
          onPickUnit: () => pick(fromId, (id) => c.setFrom(category, id)),
          child: TextField(
            key: const Key('converter_input'),
            controller: input,
            textAlign: TextAlign.end,
            style: theme.textTheme.headlineMedium,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              LengthLimitingTextInputFormatter(30),
            ],
            decoration: InputDecoration(
              hintText: l.enterValue,
              border: InputBorder.none,
              isDense: true,
            ),
            onChanged: c.setInput,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              key: const Key('swap_units'),
              tooltip: l.swapUnits,
              icon: const Icon(Icons.swap_vert),
              onPressed: () => c.swap(category),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('toggle_favourite'),
              tooltip: favourite ? l.removeFavourite : l.addFavourite,
              isSelected: favourite,
              icon: const Icon(Icons.star_border),
              selectedIcon: const Icon(Icons.star),
              onPressed: () => c.toggleFavourite(category),
            ),
          ],
        ),
        _UnitCard(
          label: l.to,
          unit: to,
          lang: lang,
          unitKey: const Key('to_unit'),
          onPickUnit: () => pick(toId, (id) => c.setTo(category, id)),
          child: GestureDetector(
            onLongPress: result == null
                ? null
                : () async {
                    await Clipboard.setData(
                      ClipboardData(text: fmt.plain(result)),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l.copied)));
                    }
                  },
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  show(result),
                  key: const Key('converter_result'),
                  style: theme.textTheme.headlineMedium!.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (category.id == currencyCategoryId) const _RatesStatus(),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Text(l.allUnits, style: theme.textTheme.titleSmall),
        ),
        for (final u in category.units)
          ListTile(
            key: Key('row_${u.id}'),
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            selected: u.id == toId,
            title: Text(u.name(lang)),
            subtitle: Text(u.symbol),
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                show(convertInput(state, category, u.id)),
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            onTap: () => c.setTo(category, u.id),
          ),
      ],
    );
  }
}

class _UnitCard extends StatelessWidget {
  const new({
    required this.label,
    required this.unit,
    required this.lang,
    required this.unitKey,
    required this.onPickUnit,
    required this.child,
  });

  final String label;
  final UnitDef unit;
  final String lang;
  final Key unitKey;
  final VoidCallback onPickUnit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            InkWell(
              key: unitKey,
              borderRadius: BorderRadius.circular(8),
              onTap: onPickUnit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${unit.symbol} · ${unit.name(lang)}',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _RatesStatus extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(currencyProvider);
    final rates = s.rates;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = rates == null
        ? ''
        : DateFormat.yMMMd(locale).add_jm().format(rates.updatedAt.toLocal());
    final text = switch (s.status) {
      RatesStatus.loading => l.ratesLoading,
      RatesStatus.failed => l.ratesOffline(date),
      RatesStatus.idle => l.ratesUpdated(date),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  key: const Key('rates_status'),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  l.ratesAttribution,
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('refresh_rates'),
            tooltip: l.refreshRates,
            icon: s.status == RatesStatus.loading
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: s.status == RatesStatus.loading
                ? null
                : () => ref
                      .read(currencyProvider.notifier)
                      .refresh(force: true)
                      .ignore(),
          ),
        ],
      ),
    );
  }
}

class _RatesMissing extends ConsumerWidget {
  const new({required this.status});

  final RatesStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 16),
            Text(
              status == RatesStatus.loading
                  ? l.ratesLoading
                  : l.ratesUnavailable,
              key: const Key('rates_missing'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (status == RatesStatus.loading)
              const CircularProgressIndicator()
            else
              FilledButton.tonal(
                key: const Key('retry_rates'),
                onPressed: () => ref
                    .read(currencyProvider.notifier)
                    .refresh(force: true)
                    .ignore(),
                child: Text(l.retry),
              ),
          ],
        ),
      ),
    );
  }
}

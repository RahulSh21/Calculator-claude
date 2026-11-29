import 'package:calculator/app/more_menu.dart';
import 'package:calculator/features/tools/presentation/everyday_tools.dart';
import 'package:calculator/features/tools/presentation/graph_page.dart';
import 'package:calculator/features/tools/presentation/money_tools.dart';
import 'package:calculator/features/tools/presentation/programmer_page.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum ToolGroup { money, maths, everyday }

/// Every tool on the Tools tab. Route: `/tools/<name>`.
enum ToolId {
  emi(ToolGroup.money, Icons.home_work_outlined),
  gst(ToolGroup.money, Icons.receipt_long_outlined),
  discount(ToolGroup.money, Icons.sell_outlined),
  tip(ToolGroup.money, Icons.groups_outlined),
  sip(ToolGroup.money, Icons.trending_up),
  fd(ToolGroup.money, Icons.savings_outlined),
  rd(ToolGroup.money, Icons.event_repeat_outlined),
  interest(ToolGroup.money, Icons.percent),
  programmer(ToolGroup.maths, Icons.memory),
  graph(ToolGroup.maths, Icons.show_chart),
  age(ToolGroup.everyday, Icons.cake_outlined),
  dates(ToolGroup.everyday, Icons.date_range_outlined),
  bmi(ToolGroup.everyday, Icons.monitor_weight_outlined),
  percent(ToolGroup.everyday, Icons.trending_flat);

  new(this.group, this.icon);

  final ToolGroup group;
  final IconData icon;

  (String, String) labels(AppLocalizations l) => switch (this) {
    emi => (l.toolEmi, l.toolEmiSub),
    gst => (l.toolGst, l.toolGstSub),
    discount => (l.toolDiscount, l.toolDiscountSub),
    tip => (l.toolTip, l.toolTipSub),
    sip => (l.toolSip, l.toolSipSub),
    fd => (l.toolFd, l.toolFdSub),
    rd => (l.toolRd, l.toolRdSub),
    interest => (l.toolInterest, l.toolInterestSub),
    programmer => (l.toolProgrammer, l.toolProgrammerSub),
    graph => (l.toolGraph, l.toolGraphSub),
    age => (l.toolAge, l.toolAgeSub),
    dates => (l.toolDates, l.toolDatesSub),
    bmi => (l.toolBmi, l.toolBmiSub),
    percent => (l.toolPercent, l.toolPercentSub),
  };

  Widget page() => switch (this) {
    emi => const EmiPage(),
    gst => const GstPage(),
    discount => const DiscountPage(),
    tip => const TipPage(),
    sip => const SipPage(),
    fd => const FdPage(),
    rd => const RdPage(),
    interest => const InterestPage(),
    programmer => const ProgrammerPage(),
    graph => const GraphPage(),
    age => const AgePage(),
    dates => const DatesPage(),
    bmi => const BmiPage(),
    percent => const PercentChangePage(),
  };

  static ToolId? byName(String? name) =>
      values.where((t) => t.name == name).firstOrNull;
}

class ToolsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget section(String title, ToolGroup group) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            title,
            style: theme.textTheme.titleSmall!.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        for (final t in ToolId.values.where((t) => t.group == group))
          ListTile(
            key: Key('tool_${t.name}'),
            leading: Icon(t.icon),
            title: Text(t.labels(l).$1),
            subtitle: Text(t.labels(l).$2),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/tools/${t.name}'),
          ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: [
                  Text(l.tabTools, style: theme.textTheme.titleLarge),
                  const Spacer(),
                  const MoreMenu(),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const Key('tools_list'),
                children: [
                  section(l.toolsMoney, ToolGroup.money),
                  section(l.toolsMaths, ToolGroup.maths),
                  section(l.toolsEveryday, ToolGroup.everyday),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Expression and result, right-aligned. Long-press for copy / paste.
class CalculatorDisplay extends ConsumerWidget {
  const new({required this.onLongPress, super.key});

  final void Function(Offset globalPosition) onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(calculatorProvider);
    final settings = ref.watch(settingsProvider);
    final fmt = NumberFormatter(settings.numberFormat);
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = theme.colorScheme;

    final expressionText = fmt.expression(
      s.showingResult ? s.evaluatedTokens : s.tokens,
    );
    final error = s.error;
    final String resultText;
    final Color resultColor;
    if (error != null) {
      resultText = _errorText(error, l);
      resultColor = c.error;
    } else if (s.result != null) {
      resultText = fmt.format(s.result!);
      resultColor = c.onSurface;
    } else if (s.preview != null) {
      resultText = fmt.format(s.preview!);
      resultColor = c.onSurfaceVariant;
    } else {
      resultText = s.tokens.isEmpty ? '0' : '';
      resultColor = c.onSurfaceVariant;
    }

    // The idle "0" uses the large result style too.
    final idle = s.tokens.isEmpty && !s.showingResult && error == null;
    final bigResult = s.showingResult || error != null || idle;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (d) => onLongPress(d.globalPosition),
      child: LayoutBuilder(
        builder: (context, box) {
          // The indicator row, gaps and padding are fixed; the two text
          // lines share the rest, up to their design size. The user's text
          // scale is part of the budget so large text never overflows.
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final fixed = 16 + 22 * textScale;
          final designHeight =
              (bigResult ? 28 + 64 : 44 + 32) * 1.25 * textScale;
          final scale = ((box.maxHeight - fixed) / designHeight).clamp(
            0.1,
            1.0,
          );
          final expressionStyle = theme.textTheme.displaySmall!.copyWith(
            color: bigResult ? c.onSurfaceVariant : c.onSurface,
            fontSize: (bigResult ? 28 : 44) * scale,
            height: 1.2,
          );
          final resultStyle = theme.textTheme.displayLarge!.copyWith(
            color: resultColor,
            fontSize: (bigResult ? 64 : 32) * scale,
            fontWeight: bigResult ? FontWeight.w400 : FontWeight.w300,
            height: 1.2,
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Indicators(
                  angleUnit: settings.angleUnit,
                  hasMemory: s.memory != null,
                ),
                const Spacer(),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Text(
                    expressionText,
                    key: const Key('calculator_expression'),
                    maxLines: 1,
                    style: expressionStyle,
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  label: l.displayLabel,
                  child: SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        resultText,
                        key: const Key('calculator_display'),
                        maxLines: 1,
                        style: resultStyle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _errorText(CalcErrorKind kind, AppLocalizations l) =>
      switch (kind) {
        CalcErrorKind.divisionByZero => l.errorDivideByZero,
        CalcErrorKind.domain => l.errorDomain,
        CalcErrorKind.overflow => l.errorOverflow,
        CalcErrorKind.syntax => l.errorSyntax,
      };
}

class _Indicators extends StatelessWidget {
  const new({required this.angleUnit, required this.hasMemory});

  final AngleUnit angleUnit;
  final bool hasMemory;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.labelLarge!
        .copyWith(color: Theme.of(context).colorScheme.primary);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (hasMemory)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(
              'M',
              key: const Key('memory_indicator'),
              semanticsLabel: l.memoryStored,
              style: style,
            ),
          ),
        Text(
          angleUnit == AngleUnit.degrees ? 'DEG' : 'RAD',
          semanticsLabel: angleUnit == AngleUnit.degrees
              ? l.degrees
              : l.radians,
          style: style,
        ),
      ],
    );
  }
}

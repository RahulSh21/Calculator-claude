import 'package:calculator/features/calculator/domain/history_entry.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/history_controller.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// Shared with the native widgets: Android
/// `CalculatorWidgetProvider.kt` and iOS `CalculatorWidget.swift`.
abstract final class WidgetKeys {
  static const expression = 'widget_expression';
  static const result = 'widget_result';

  /// iOS App Group shared by the app and the widget extension.
  static const appGroupId =
      'group.io.github.rahulsh21.calculatorconvertertools';
  static const iOSName = 'CalculatorWidget';
  static const androidName =
      'io.github.rahulsh21.calculatorconvertertools.CalculatorWidgetProvider';
}

/// Pushes the last calculation to the home-screen widget.
abstract interface class HomeWidgetSync {
  Future<void> publish({required String expression, required String result});
}

class PlatformHomeWidgetSync implements HomeWidgetSync {
  bool _groupSet = false;

  @override
  Future<void> publish({
    required String expression,
    required String result,
  }) async {
    try {
      if (!_groupSet) {
        await HomeWidget.setAppGroupId(WidgetKeys.appGroupId);
        _groupSet = true;
      }
      await HomeWidget.saveWidgetData(WidgetKeys.expression, expression);
      await HomeWidget.saveWidgetData(WidgetKeys.result, result);
      await HomeWidget.updateWidget(
        qualifiedAndroidName: WidgetKeys.androidName,
        iOSName: WidgetKeys.iOSName,
      );
    } on PlatformException {
      // No widget support (or none added): nothing to update.
    } on MissingPluginException {
      // Tests and platforms without the plugin.
    }
  }
}

final homeWidgetSyncProvider = Provider<HomeWidgetSync>(
  (ref) => PlatformHomeWidgetSync(),
);

/// The widget's text for the newest history entry (or a blank calculator).
({String expression, String result}) widgetTextFor(
  List<HistoryEntry> history,
  NumberFormatter fmt,
) {
  if (history.isEmpty) return (expression: '', result: '0');
  final latest = history.first;
  return (
    expression: fmt.expression(latest.tokens),
    result: fmt.format(latest.result),
  );
}

/// Keeps the widget in step with history and the number format. Watch it
/// once from the app root.
final homeWidgetPublisherProvider = Provider<void>((ref) {
  void publish() {
    final text = widgetTextFor(
      ref.read(historyProvider),
      NumberFormatter(ref.read(settingsProvider).numberFormat),
    );
    ref
        .read(homeWidgetSyncProvider)
        .publish(expression: text.expression, result: text.result)
        .ignore();
  }

  ref
    ..listen(historyProvider, (_, _) => publish())
    ..listen(
      settingsProvider.select((s) => s.numberFormat),
      (_, _) => publish(),
    );
});

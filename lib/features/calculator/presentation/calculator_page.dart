import 'dart:async';

import 'package:calculator/app/more_menu.dart';
import 'package:calculator/app/router.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/calculator/presentation/widgets/display.dart';
import 'package:calculator/features/calculator/presentation/widgets/keypad.dart';
import 'package:calculator/features/settings/presentation/settings_controller.dart';
import 'package:calculator/features/tools/presentation/input_sheets.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class CalculatorPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends ConsumerState<CalculatorPage> {
  bool _scientific = false;

  CalculatorController get _calc => ref.read(calculatorProvider.notifier);

  void _haptic() {
    if (ref.read(settingsProvider).haptics) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _press(CalcKey key) {
    _haptic();
    _calc.press(key);
  }

  void _longPress(CalcKey key) => _calc.longPress(key);

  Future<void> _showClipboardMenu(Offset position) async {
    final l = AppLocalizations.of(context);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        if (_calc.copyableValue != null)
          PopupMenuItem(value: 'copy', child: Text(l.copy)),
        PopupMenuItem(value: 'paste', child: Text(l.paste)),
      ],
    );
    if (!mounted || choice == null) return;
    final messenger = ScaffoldMessenger.of(context);
    if (choice == 'copy') {
      final format = ref.read(settingsProvider).numberFormat;
      await Clipboard.setData(
        ClipboardData(
          text: NumberFormatter(format).plain(_calc.copyableValue!),
        ),
      );
      messenger.showSnackBar(SnackBar(content: Text(l.copied)));
    } else {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!_calc.paste(data?.text ?? '')) {
        messenger.showSnackBar(SnackBar(content: Text(l.pasteInvalid)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final showScientific = landscape || _scientific;

    final basic = KeyGrid(
      rows: basicRows,
      onKey: _press,
      onLongKey: _longPress,
    );
    final scientific = KeyGrid(
      rows: scientificRows,
      onKey: _press,
      onLongKey: _longPress,
    );

    const moreMenu = MoreMenu();
    final historyButton = IconButton(
      key: const Key('open_history'),
      tooltip: l.history,
      icon: const Icon(Icons.history),
      onPressed: () => context.push(Routes.history),
    );
    // InkResponse rather than IconButton: a tooltip would swallow the
    // long-press (clear all).
    final backspaceButton = Semantics(
      button: true,
      label: l.keyBackspace,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('key_backspace'),
        radius: 24,
        onTap: () => _press(CalcKey.backspace),
        onLongPress: () {
          _haptic();
          _calc
            ..press(CalcKey.clear)
            ..press(CalcKey.clear);
        },
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.backspace_outlined),
        ),
      ),
    );
    final voiceButton = IconButton(
      key: const Key('open_voice'),
      tooltip: l.voiceInput,
      icon: const Icon(Icons.mic_none),
      onPressed: () => showVoiceSheet(context),
    );
    final cameraButton = IconButton(
      key: const Key('open_camera'),
      tooltip: l.cameraMath,
      icon: const Icon(Icons.photo_camera_outlined),
      onPressed: () => scanMaths(context, ref),
    );
    final display = CalculatorDisplay(onLongPress: _showClipboardMenu);

    final Widget body;
    if (landscape) {
      body = Column(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Expanded(child: display),
                // Shrinks on very short screens instead of overflowing.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(children: [historyButton, moreMenu]),
                      Row(children: [voiceButton, cameraButton]),
                      backspaceButton,
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 7,
            child: Row(
              children: [
                Expanded(flex: 5, child: scientific),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: basic),
              ],
            ),
          ),
        ],
      );
    } else {
      body = Column(
        children: [
          const Align(alignment: Alignment.centerRight, child: moreMenu),
          Expanded(flex: 4, child: display),
          Row(
            children: [
              IconButton(
                key: const Key('toggle_scientific'),
                tooltip: showScientific ? l.hideScientific : l.showScientific,
                isSelected: showScientific,
                icon: const Icon(Icons.functions),
                onPressed: () => setState(() => _scientific = !_scientific),
              ),
              historyButton,
              voiceButton,
              cameraButton,
              const Spacer(),
              backspaceButton,
            ],
          ),
          if (showScientific) Expanded(flex: 4, child: scientific),
          Expanded(flex: 7, child: basic),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: body,
        ),
      ),
    );
  }
}

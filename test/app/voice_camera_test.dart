import 'package:calculator/core/storage/key_value_store.dart';
import 'package:calculator/features/calculator/presentation/calculator_controller.dart';
import 'package:calculator/features/converter/presentation/converter_controller.dart';
import 'package:calculator/features/tools/data/input_services.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Plays back scripted speech; records the locales it was asked for.
class FakeSpeech implements SpeechService {
  new(this.script);

  /// Each listen() pops the next entry: a String (final text) or a failure.
  final List<Object> script;
  final List<String> locales = [];
  int stops = 0;

  @override
  Future<void> listen({
    required String locale,
    required void Function(String text) onPartial,
    required void Function(String text) onDone,
    required void Function(SpeechFailure reason) onFailure,
  }) async {
    locales.add(locale);
    final next = script.removeAt(0);
    if (next is SpeechFailure) {
      onFailure(next);
    } else {
      final text = next as String;
      onPartial(text.split(' ').first);
      onDone(text);
    }
  }

  @override
  Future<void> stop() async => stops++;
}

class FakeScanner implements TextScanner {
  new(this.result, {this.error = false});

  final List<String>? result;
  final bool error;

  @override
  Future<List<String>?> scan() async {
    if (error) throw PlatformException(code: 'camera_access_denied');
    return result;
  }
}

Future<ProviderContainer> pumpWith(
  WidgetTester tester, {
  SpeechService? speech,
  TextScanner? scanner,
  KeyValueStore? store,
}) => pumpApp(
  tester,
  store: store,
  overrides: [
    if (speech != null) speechServiceProvider.overrideWithValue(speech),
    if (scanner != null) textScannerProvider.overrideWithValue(scanner),
  ],
);

Future<void> openVoice(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open_voice')));
  await tester.pumpAndSettle();
}

void main() {
  group('voice', () {
    testWidgets('a calculation goes into the calculator', (tester) async {
      final speech = FakeSpeech(['twelve times five']);
      final c = await pumpWith(tester, speech: speech);
      await openVoice(tester);
      expect(speech.locales, ['en-IN']);
      expect(find.text('Heard: “twelve times five”'), findsOneWidget);
      expect(find.text('12×5 = 60'), findsOneWidget);
      await tester.tap(find.byKey(const Key('voice_use')));
      await tester.pumpAndSettle();
      expect(c.read(calculatorProvider).tokens, ['12', '×', '5']);
      expect(displayText(tester), '60');
      expect(speech.stops, greaterThan(0), reason: 'stops when closed');
    });

    testWidgets('Hindi conversion opens the converter', (tester) async {
      final speech = FakeSpeech(['ढाई सौ लीटर को गैलन में', 'दो जोड़ दो']);
      final store = InMemoryKeyValueStore({'voice.lang': 'hi'});
      final c = await pumpWith(tester, speech: speech, store: store);
      await openVoice(tester);
      expect(speech.locales, ['hi-IN']);
      expect(find.text('250 L = 66.0430130895371 gal (US)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('voice_use')));
      await tester.pumpAndSettle();
      final s = c.read(converterProvider);
      expect(s.categoryId, 'volume');
      expect(s.pairs['volume'], ('L', 'galUS'));
      expect(s.input, '250');
      expect(find.byKey(const Key('converter_result')), findsOneWidget);
    });

    testWidgets('switching language listens again in that locale', (
      tester,
    ) async {
      final speech = FakeSpeech(['hello', 'do sau guna teen']);
      final store = InMemoryKeyValueStore();
      await pumpWith(tester, speech: speech, store: store);
      await openVoice(tester);
      expect(find.byKey(const Key('voice_error')), findsOneWidget);
      expect(
        find.text("Didn't catch a calculation. Try again or type it instead."),
        findsOneWidget,
      );
      await tester.tap(find.text('Hinglish'));
      await tester.pumpAndSettle();
      expect(speech.locales, ['en-IN', 'en-IN']);
      expect(store.values['voice.lang'], 'hinglish');
      expect(find.text('200×3 = 600'), findsOneWidget);
    });

    testWidgets('no offline recogniser: explains and offers retry', (
      tester,
    ) async {
      final speech = FakeSpeech([SpeechFailure.unavailable, '2 plus 2']);
      await pumpWith(tester, speech: speech);
      await openVoice(tester);
      expect(find.textContaining("isn't available offline"), findsOneWidget);
      final use = tester.widget<FilledButton>(
        find.byKey(const Key('voice_use')),
      );
      expect(use.onPressed, isNull);
      await tester.tap(find.byKey(const Key('voice_retry')));
      await tester.pumpAndSettle();
      expect(find.text('2+2 = 4'), findsOneWidget);
    });
  });

  group('camera', () {
    testWidgets('scanned maths can be checked, changed and used', (
      tester,
    ) async {
      final c = await pumpWith(
        tester,
        scanner: FakeScanner(['Exercise 3', '125 x 8 =', '7 + 3']),
      );
      await tester.tap(find.byKey(const Key('open_camera')));
      await tester.pumpAndSettle();
      expect(find.text('Check the expression'), findsOneWidget);
      expect(find.text('= 1,000'), findsOneWidget);

      await tester.tap(find.text('7 + 3'));
      await tester.pumpAndSettle();
      expect(find.text('= 10'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('scan_text')), '7 + 3 ×');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('scan_text')), '7 + 30');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan_use')));
      await tester.pumpAndSettle();
      expect(c.read(calculatorProvider).tokens, ['7', '+', '30']);
    });

    testWidgets('nothing found, cancelled, or no camera access', (
      tester,
    ) async {
      await pumpWith(tester, scanner: FakeScanner(['hello world']));
      await tester.tap(find.byKey(const Key('open_camera')));
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't find any maths in the photo."),
        findsOneWidget,
      );

      await pumpWith(tester, scanner: FakeScanner(null));
      await tester.tap(find.byKey(const Key('open_camera')));
      await tester.pumpAndSettle();
      expect(find.text('Check the expression'), findsNothing);

      await pumpWith(tester, scanner: FakeScanner(null, error: true));
      await tester.tap(find.byKey(const Key('open_camera')));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  testWidgets('landscape shows the mic and camera too', (tester) async {
    await pumpApp(tester, size: const Size(860, 400));
    expect(find.byKey(const Key('open_voice')), findsOneWidget);
    expect(find.byKey(const Key('open_camera')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

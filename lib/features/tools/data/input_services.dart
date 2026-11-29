import 'dart:io';

import 'package:calculator/features/tools/domain/voice.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why listening stopped without a result.
enum SpeechFailure {
  /// No permission, or no recogniser at all.
  unavailable,

  /// The recogniser ran but couldn't hear anything usable.
  noMatch,
}

/// The phone's speech recogniser. Permission prompts appear on the first
/// [listen] (when the user taps the mic), never earlier.
abstract interface class SpeechService {
  /// Listens once in [locale] (e.g. `hi-IN`), reporting text as it is
  /// recognised. Calls [onDone] with the final text, or [onFailure].
  Future<void> listen({
    required String locale,
    required void Function(String text) onPartial,
    required void Function(String text) onDone,
    required void Function(SpeechFailure reason) onFailure,
  });

  Future<void> stop();
}

/// speech_to_text, forced on-device: audio never leaves the phone
/// (ARCHITECTURE.md §3, §12). Languages without an offline model report
/// [SpeechFailure.unavailable] and the UI suggests typing.
class PlatformSpeechService implements SpeechService {
  final SpeechToText _stt = SpeechToText();
  void Function(SpeechFailure)? _onFailure;
  bool _finished = false;

  @override
  Future<void> listen({
    required String locale,
    required void Function(String text) onPartial,
    required void Function(String text) onDone,
    required void Function(SpeechFailure reason) onFailure,
  }) async {
    _finished = false;
    _onFailure = onFailure;
    final ok = await _stt.initialize(
      onError: (e) {
        if (_finished) return;
        _finished = true;
        final noMatch =
            e.errorMsg.contains('no_match') ||
            e.errorMsg.contains('speech_timeout');
        _onFailure?.call(
          noMatch ? SpeechFailure.noMatch : SpeechFailure.unavailable,
        );
      },
    );
    if (!ok) {
      onFailure(SpeechFailure.unavailable);
      return;
    }
    await _stt.listen(
      onResult: (r) {
        if (_finished) return;
        if (r.finalResult) {
          _finished = true;
          onDone(r.recognizedWords);
        } else {
          onPartial(r.recognizedWords);
        }
      },
      listenOptions: SpeechListenOptions(
        localeId: locale.replaceAll('-', '_'),
        onDevice: true,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Future<void> stop() => _stt.stop();
}

/// Takes a photo and reads its text on the device (ML Kit).
abstract interface class TextScanner {
  /// Opens the camera. Returns the text lines, or null if cancelled.
  /// The camera permission is asked by the system on first use.
  Future<List<String>?> scan();
}

class MlKitTextScanner implements TextScanner {
  @override
  Future<List<String>?> scan() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 2000,
      imageQuality: 90,
    );
    if (photo == null) return null;
    final recognizer = TextRecognizer();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(photo.path),
      );
      return [
        for (final block in result.blocks)
          for (final line in block.lines) line.text,
      ];
    } finally {
      await recognizer.close();
      // The photo is only needed for reading; don't leave it behind.
      final file = File(photo.path);
      if (file.existsSync()) await file.delete();
    }
  }
}

final speechServiceProvider = Provider<SpeechService>(
  (ref) => PlatformSpeechService(),
);

final textScannerProvider = Provider<TextScanner>((ref) => MlKitTextScanner());

/// English, Hindi and Hinglish grammars (Hinglish extends English).
final voiceGrammarsProvider = FutureProvider<List<VoiceGrammar>>((ref) async {
  Future<String> load(String id) =>
      rootBundle.loadString('assets/voice/grammars/$id.json', cache: false);
  final en = VoiceGrammar.parse(await load('en'));
  final hi = VoiceGrammar.parse(await load('hi'));
  final hinglish = VoiceGrammar.parse(await load('hinglish'), base: en);
  return [en, hi, hinglish];
});

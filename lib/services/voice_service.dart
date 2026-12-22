import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Handles on-device Speech-to-Text (STT) and Text-to-Speech (TTS).
class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _sttInitialized = false;
  bool _isSpeaking = false;

  bool get isListening => _stt.isListening;
  bool get isSpeaking => _isSpeaking;
  bool _wakeWordActive = false;
  bool get isWakeWordActive => _wakeWordActive;

  /// Checks if [transcript] contains a wake word ("hey jarvis", "ok jarvis", "jarvis").
  /// Returns `null` if no wake word is found, or the remaining command text
  /// (which may be empty if the user only said the wake word).
  static String? extractWakeCommand(String transcript) {
    final match = RegExp(
      r'\b(?:hey|ok|okay)?\s*jarvis\b[,\s]*(.*)',
      caseSensitive: false,
    ).firstMatch(transcript);
    if (match == null) return null;
    return (match.group(1) ?? '').trim();
  }

  Future<bool> init() async {
    if (_sttInitialized) return true;
    _sttInitialized = await _stt.initialize();
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.52);
    await _tts.setPitch(0.95);
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
    });
    return _sttInitialized;
  }

  /// Continuously listens for the "Hey Jarvis" wake word.
  Future<void> startWakeWordListening({
    required void Function(String commandAfterWakeWord) onWakeDetected,
  }) async {
    final ok = await init();
    if (!ok) return;
    _wakeWordActive = true;
    _listenForWakeLoop(onWakeDetected);
  }

  Future<void> _listenForWakeLoop(
    void Function(String commandAfterWakeWord) onWakeDetected,
  ) async {
    if (!_wakeWordActive) return;
    await _stt.listen(
      onResult: (result) {
        if (!_wakeWordActive) return;
        final cmd = extractWakeCommand(result.recognizedWords);
        if (cmd != null && result.finalResult) {
          onWakeDetected(cmd);
        }
      },
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        cancelOnError: false,
        partialResults: true,
      ),
    );
  }

  Future<void> stopWakeWordListening() async {
    _wakeWordActive = false;
    if (_stt.isListening) {
      await _stt.stop();
    }
  }

  Future<void> startListening({
    required void Function(String text, bool isFinal) onResult,
  }) async {
    final ok = await init();
    if (!ok) return;
    await _stt.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.confirmation,
        cancelOnError: true,
        partialResults: true,
      ),
    );
  }

  Future<void> stopListening() async {
    if (_stt.isListening) {
      await _stt.stop();
    }
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    _isSpeaking = true;
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async {
    _isSpeaking = false;
    await _tts.stop();
  }
}

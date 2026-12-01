import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/constants.dart';

/// Synthèse vocale française, voix aiguë et rapide façon dessin animé.
class SpeechService {
  final FlutterTts _tts = FlutterTts();
  Future<bool>? _init;

  VoidCallback? onStart;
  VoidCallback? onDone;
  VoidCallback? onCancel;
  ValueChanged<String>? onError;

  Future<bool> _ensureReady() => _init ??= _setup();

  Future<bool> _setup() async {
    _tts.setStartHandler(() => onStart?.call());
    _tts.setCompletionHandler(() => onDone?.call());
    _tts.setCancelHandler(() => onCancel?.call());
    _tts.setErrorHandler((msg) => onError?.call('$msg'));
    try {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(AppConstants.ttsLanguage);
      await _tts.setPitch(AppConstants.ttsPitch);
      await _tts.setSpeechRate(AppConstants.ttsRate);
      await _pickFrenchVoice();
      return true;
    } catch (e) {
      debugPrint('TTS indisponible : $e');
      return false;
    }
  }

  /// Choisit une voix française installée (la voix locale de préférence).
  Future<void> _pickFrenchVoice() async {
    final voices = await _tts.getVoices;
    if (voices is! List) return;
    final french = [
      for (final v in voices)
        if (v is Map && '${v['locale']}'.toLowerCase().replaceAll('_', '-').startsWith('fr-fr')) v,
    ];
    if (french.isEmpty) return;
    final local = french.where((v) => '${v['name']}'.contains('local'));
    final chosen = local.isNotEmpty ? local.first : french.first;
    await _tts.setVoice({'name': '${chosen['name']}', 'locale': '${chosen['locale']}'});
  }

  /// Lance la phrase. Retourne faux si la voix n'a pas pu démarrer.
  Future<bool> speak(String text, {required double volume}) async {
    if (!await _ensureReady()) return false;
    try {
      await _tts.setVolume(volume.clamp(0.0, 1.0));
      final result = await _tts.speak(text);
      return result == 1 || result == true;
    } catch (e) {
      debugPrint('TTS speak : $e');
      return false;
    }
  }

  Future<void> stop() async {
    if (_init == null) return;
    try {
      await _tts.stop();
    } catch (_) {
      // rien à arrêter
    }
  }
}

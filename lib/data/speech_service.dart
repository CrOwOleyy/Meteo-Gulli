import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/constants.dart';

/// Synthèse vocale française façon voix d'enfant : très aiguë, débit posé,
/// voix féminine de préférence (elle sonne plus jeune une fois montée).
class SpeechService {
  final FlutterTts _tts = FlutterTts();
  Future<bool>? _init;
  List<Map<String, String>> _french = const [];
  String? _voice;
  double? _pitch;
  double? _rate;

  VoidCallback? onStart;
  VoidCallback? onDone;
  VoidCallback? onCancel;
  ValueChanged<String>? onError;

  /// Voix Google françaises qui donnent le meilleur résultat en voix d'enfant,
  /// par ordre de préférence (les autres restent proposées dans les réglages).
  static const _preferred = ['fr-fr-x-frc', 'fr-fr-x-vlf', 'fr-fr-x-fra', 'fr-fr-x-frd', 'fr-fr-x-frb'];

  Future<bool> _ensureReady() => _init ??= _setup();

  Future<bool> _setup() async {
    _tts.setStartHandler(() => onStart?.call());
    _tts.setCompletionHandler(() => onDone?.call());
    _tts.setCancelHandler(() => onCancel?.call());
    _tts.setErrorHandler((msg) => onError?.call('$msg'));
    try {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(AppConstants.ttsLanguage);
      _french = await _loadFrenchVoices();
      return true;
    } catch (e) {
      debugPrint('TTS indisponible : $e');
      return false;
    }
  }

  Future<List<Map<String, String>>> _loadFrenchVoices() async {
    final voices = await _tts.getVoices;
    if (voices is! List) return const [];
    final french = [
      for (final v in voices)
        if (v is Map && '${v['locale']}'.toLowerCase().replaceAll('_', '-').startsWith('fr-fr'))
          {'name': '${v['name']}', 'locale': '${v['locale']}'},
    ];
    // Voix locales d'abord (pas besoin d'Internet), puis l'ordre de préférence.
    int rank(Map<String, String> v) {
      final name = v['name']!;
      final i = _preferred.indexWhere(name.startsWith);
      return (name.contains('local') ? 0 : 100) + (i < 0 ? 50 : i);
    }

    french.sort((a, b) => rank(a).compareTo(rank(b)));
    return french;
  }

  /// Noms des voix françaises installées, la plus adaptée en premier.
  Future<List<String>> frenchVoices() async {
    if (!await _ensureReady()) return const [];
    return [for (final v in _french) v['name']!];
  }

  Future<void> _apply({required double pitch, required double rate, String? voiceName}) async {
    final wanted = voiceName != null && _french.any((v) => v['name'] == voiceName)
        ? voiceName
        : (_french.isEmpty ? null : _french.first['name']);
    if (wanted != null && wanted != _voice) {
      final v = _french.firstWhere((v) => v['name'] == wanted);
      await _tts.setVoice({'name': v['name']!, 'locale': v['locale']!});
      _voice = wanted;
    }
    if (pitch != _pitch) {
      await _tts.setPitch(pitch.clamp(0.5, 2.0));
      _pitch = pitch;
    }
    if (rate != _rate) {
      await _tts.setSpeechRate(rate.clamp(0.2, 1.0));
      _rate = rate;
    }
  }

  /// Lance la phrase. Retourne faux si la voix n'a pas pu démarrer.
  Future<bool> speak(
    String text, {
    required double volume,
    double pitch = AppConstants.ttsPitch,
    double rate = AppConstants.ttsRate,
    String? voiceName,
  }) async {
    if (!await _ensureReady()) return false;
    try {
      await _apply(pitch: pitch, rate: rate, voiceName: voiceName);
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

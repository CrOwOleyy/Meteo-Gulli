import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/failures.dart';
import '../data/models/map_weather.dart';
import '../data/models/weather.dart';
import '../data/providers.dart';
import '../data/speech_service.dart';
import 'settings_controller.dart';
import 'toboo_phrases.dart';
import 'weather_mapping.dart';

/// Ce que le metteur en scène pilote : le singe 3D (ou son remplaçant).
abstract interface class MonkeyPuppet {
  void play(String clip, {bool once = false});
}

class MonkeyState {
  const MonkeyState({
    this.clip = 'idle',
    this.speaking = false,
    this.bubble,
    this.winterOutfit = false,
    this.modelReady = false,
  });

  final String clip;
  final bool speaking;

  /// Dernière réplique affichée dans la bulle.
  final String? bubble;
  final bool winterOutfit;
  final bool modelReady;

  MonkeyState copyWith({
    String? clip,
    bool? speaking,
    String? bubble,
    bool? winterOutfit,
    bool? modelReady,
  }) =>
      MonkeyState(
        clip: clip ?? this.clip,
        speaking: speaking ?? this.speaking,
        bubble: bubble ?? this.bubble,
        winterOutfit: winterOutfit ?? this.winterOutfit,
        modelReady: modelReady ?? this.modelReady,
      );
}

final monkeyProvider = NotifierProvider<MonkeyDirector, MonkeyState>(MonkeyDirector.new);

/// Synchronise la voix et les animations de Toboo.
///
/// Priorités : clip unique en cours (jump, wave) > parole (talk)
/// > clip météo joué après la parole > idle.
/// La voix ne part que sur un événement (nouveau bulletin, jour ou heure
/// touchés, bouton) : jamais en boucle.
class MonkeyDirector extends Notifier<MonkeyState> {
  final TobooPhrases phrases = TobooPhrases();

  late SpeechService _speech;
  MonkeyPuppet? _puppet;
  Set<String> _clips = const {};
  String? _playing;

  String? _oneShotClip;
  Timer? _oneShotTimer;
  String? _moodClip;
  Timer? _moodTimer;
  String? _pendingMood;

  bool _speaking = false;
  bool _ignoreNextCancel = false;
  int _utterance = 0;

  bool _introStarted = false;
  bool _greeted = false;

  /// Appli cachée (écran d'accueil du téléphone, autre appli) : Toboo se tait.
  bool _hidden = false;

  String? _presentedKey;
  int _failureVersion = -1;
  String? _lastText;
  String? _lastMood;

  @override
  MonkeyState build() {
    _speech = ref.read(speechServiceProvider)
      ..onStart = _onSpeechStart
      ..onDone = _finishSpeech
      ..onCancel = _onSpeechCancel
      ..onError = (msg) {
        debugPrint('TTS erreur : $msg');
        _finishSpeech();
      };
    ref.onDispose(() {
      _oneShotTimer?.cancel();
      _moodTimer?.cancel();
    });
    return const MonkeyState();
  }

  // ------------------------------------------------------------ Marionnette
  void attach(MonkeyPuppet puppet, Set<String> clips) {
    _puppet = puppet;
    _clips = clips;
    _playing = null;
    state = state.copyWith(modelReady: true);
    _refresh(force: true);
  }

  void detach(MonkeyPuppet puppet) {
    if (!identical(_puppet, puppet)) return;
    _puppet = null;
    _playing = null;
    // Hors du cycle de construction des widgets.
    Future.microtask(() {
      if (ref.mounted && _puppet == null) state = state.copyWith(modelReady: false);
    });
  }

  /// Clip absent du GLB : on retombe sur idle.
  String _resolve(String clip) {
    if (_clips.isEmpty || _clips.contains(clip)) return clip;
    return _clips.contains('idle') ? 'idle' : _clips.first;
  }

  void _setClip(String clip, {bool once = false, bool force = false}) {
    final resolved = _resolve(clip);
    final tag = once ? '$resolved#once' : resolved;
    if (!force && tag == _playing) return;
    _playing = tag;
    _puppet?.play(resolved, once: once);
    if (state.clip != resolved) state = state.copyWith(clip: resolved);
  }

  void _refresh({bool force = false}) {
    final oneShot = _oneShotClip;
    if (oneShot != null) {
      if (force) _setClip(oneShot, once: true, force: true);
      return;
    }
    if (_speaking) return _setClip('talk', force: force);
    final mood = _moodClip;
    if (mood != null) return _setClip(mood, force: force);
    _setClip('idle', force: force);
  }

  void _playOnce(String clip, Duration duration, {VoidCallback? then}) {
    _oneShotTimer?.cancel();
    _oneShotClip = clip;
    _setClip(clip, once: true);
    _oneShotTimer = Timer(duration, () {
      _oneShotClip = null;
      _oneShotTimer = null;
      then?.call();
      _refresh();
    });
  }

  // ------------------------------------------------------------------ Voix
  Future<void> say(String text, {String? mood}) async {
    final id = ++_utterance;
    _moodTimer?.cancel();
    _moodTimer = null;
    _moodClip = null;
    _pendingMood = mood;
    _lastText = text;
    _lastMood = mood;
    state = state.copyWith(bubble: text);
    if (_speaking) {
      _speaking = false;
      _ignoreNextCancel = true;
      await _speech.stop();
    }
    if (id != _utterance) return;
    final s = ref.read(settingsProvider);
    if (!s.voiceEnabled || _hidden) {
      _finishSpeech();
      return;
    }
    final started = await _speech.speak(
      text,
      volume: s.volume,
      pitch: s.voicePitch,
      rate: s.voiceRate,
      voiceName: s.voiceName,
    );
    if (!started && id == _utterance) _finishSpeech();
  }

  void _onSpeechStart() {
    _speaking = true;
    state = state.copyWith(speaking: true);
    _refresh();
  }

  void _finishSpeech() {
    _speaking = false;
    if (state.speaking) state = state.copyWith(speaking: false);
    final mood = _pendingMood;
    _pendingMood = null;
    if (mood != null) {
      _moodClip = mood;
      _moodTimer?.cancel();
      _moodTimer = Timer(AppConstants.moodDuration, () {
        _moodClip = null;
        _moodTimer = null;
        _refresh();
      });
    }
    _refresh();
  }

  void _onSpeechCancel() {
    if (_ignoreNextCancel) {
      _ignoreNextCancel = false;
      return;
    }
    _speaking = false;
    _pendingMood = null;
    if (state.speaking) state = state.copyWith(speaking: false);
    _refresh();
  }

  Future<void> stopVoice() async {
    _utterance++;
    _pendingMood = null;
    _speaking = false;
    if (state.speaking) state = state.copyWith(speaking: false);
    await _speech.stop();
    _refresh();
  }

  /// La voix ne sort que quand l'appli est à l'écran : elle se coupe dès
  /// qu'on la quitte et ne reprend pas toute seule au retour.
  void setVisible(bool visible) {
    if (_hidden == !visible) return;
    _hidden = !visible;
    if (_hidden) stopVoice();
  }

  /// Rejoue la dernière réplique (bouton « relancer la voix »).
  void replay() {
    final text = _lastText;
    if (text != null) say(text, mood: _lastMood);
  }

  void toggleVoice() => state.speaking ? stopVoice() : replay();

  // ----------------------------------------------------------------- Intro
  /// Arrivée de Toboo : un saut, puis un coucou. Le bonjour est dit au début
  /// de la première présentation météo, qui peut démarrer en même temps.
  void playIntro() {
    if (_introStarted) return;
    _introStarted = true;
    _playOnce('jump', AppConstants.jumpDuration, then: () {
      _playOnce('wave', AppConstants.waveDuration);
    });
  }

  // ---------------------------------------------------------------- Météo
  /// Présente un bulletin une seule fois (sauf [force] : bouton ou jour touché).
  void present(WeatherReport report, {bool offline = false, bool force = false}) {
    if (!force && report.key == _presentedKey) return;
    _presentedKey = report.key;
    final c = report.current;
    final winter = WeatherMapping.needsWinterOutfit(c.weatherCode, c.temperature);
    if (winter != state.winterOutfit) state = state.copyWith(winterOutfit: winter);
    final look = WeatherMapping.of(c.weatherCode, isDay: c.isDay, temperature: c.temperature);
    final unit = ref.read(settingsProvider).unit;
    final greet = !_greeted;
    _greeted = true;
    say(phrases.present(report, look, unit, offline: offline, greet: greet, now: DateTime.now()), mood: look.clip);
  }

  void announceDay(WeatherReport report, int index) {
    if (index == 0) return present(report, force: true);
    final day = report.days[index];
    final look = WeatherMapping.of(day.weatherCode, temperature: day.tempMean);
    final unit = ref.read(settingsProvider).unit;
    say(phrases.announceDay(report, index, look, unit), mood: look.clip);
  }

  /// Une heure touchée dans la journée.
  void announceHour(WeatherReport report, HourlyForecast hour) {
    final look = WeatherMapping.of(hour.weatherCode, isDay: hour.isDay, temperature: hour.temperature);
    final unit = ref.read(settingsProvider).unit;
    say(phrases.announceHour(report, hour, look, unit), mood: look.clip);
  }

  /// Une ville touchée sur la carte de France.
  void announceCity(CityWeatherNow c) {
    final look = WeatherMapping.of(c.weatherCode, isDay: c.isDay, temperature: c.temperature);
    final unit = ref.read(settingsProvider).unit;
    say(phrases.cityFlash(c.city.name, look, c.temperature, unit), mood: look.clip);
  }

  void introduceMap({bool france = true, String? inCountry}) =>
      say(phrases.mapIntro(france: france, inCountry: inCountry));

  /// Toboo explique une case de la fiche détaillée.
  void explain(String text) => say(text);

  /// Essai de la voix depuis les réglages.
  void testVoice() => say(phrases.voiceTest());

  /// Message d'erreur dit une seule fois par chargement.
  void sayFailure(AppFailure failure, {required int version, bool hasCache = false}) {
    if (version == _failureVersion) return;
    _failureVersion = version;
    say(phrases.failure(failure, hasCache: hasCache));
  }
}

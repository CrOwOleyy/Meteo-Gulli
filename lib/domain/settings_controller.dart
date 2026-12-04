import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/settings.dart';
import '../data/providers.dart';

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Voix françaises installées sur le téléphone (pour le choix dans les réglages).
final frenchVoicesProvider = FutureProvider<List<String>>(
  (ref) => ref.read(speechServiceProvider).frenchVoices(),
);

/// Réglages persistés dans le stockage local.
class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(localStoreProvider).loadSettings();

  void _save(AppSettings s) {
    state = s;
    ref.read(localStoreProvider).saveSettings(s);
  }

  void setVoiceEnabled(bool value) => _save(state.copyWith(voiceEnabled: value));

  void setVolume(double value) => _save(state.copyWith(volume: value));

  void setUnit(TempUnit unit) => _save(state.copyWith(unit: unit));

  void setUseLocation(bool value) => _save(state.copyWith(useLocation: value));

  void setPitch(double value) => _save(state.copyWith(voicePitch: value));

  void setRate(double value) => _save(state.copyWith(voiceRate: value));

  /// null : Toboo choisit tout seul la voix la plus adaptée.
  void setVoiceName(String? name) =>
      _save(name == null ? state.copyWith(autoVoice: true) : state.copyWith(voiceName: name));

  /// Revient à la voix d'enfant par défaut.
  void resetVoice() => _save(state.copyWith(
        voicePitch: AppSettings.defaultPitch,
        voiceRate: AppSettings.defaultRate,
        autoVoice: true,
      ));
}

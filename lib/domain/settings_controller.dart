import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/settings.dart';
import '../data/providers.dart';

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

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
}

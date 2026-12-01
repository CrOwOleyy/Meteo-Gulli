import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/models/settings.dart';
import '../../data/providers.dart';
import '../../domain/monkey_director.dart';
import '../../domain/settings_controller.dart';
import '../../domain/weather_controller.dart';
import '../../domain/weather_mapping.dart';
import '../widgets/common.dart';
import '../widgets/weather_backdrop.dart';

/// Réglages : voix, volume, unité, position.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final settings = ref.read(settingsProvider.notifier);
    final director = ref.read(monkeyProvider.notifier);
    final weather = ref.read(weatherProvider.notifier);

    TextStyle title() => AppText.title(18, color: AppColors.ink);
    TextStyle sub() => AppText.body(13, color: AppColors.inkSoft);

    return Scaffold(
      body: WeatherBackdrop(
        decor: Decor.clouds,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const ScreenHeader(title: 'RÉGLAGES'),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    children: [
                      WhiteCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            SwitchListTile(
                              title: Text('Voix de Toboo', style: title()),
                              subtitle: Text('Toboo lit la météo à voix haute', style: sub()),
                              value: s.voiceEnabled,
                              onChanged: (v) {
                                settings.setVoiceEnabled(v);
                                if (!v) director.stopVoice();
                              },
                            ),
                            ListTile(
                              enabled: s.voiceEnabled,
                              title: Text('Volume', style: title()),
                              subtitle: Slider(
                                value: s.volume,
                                divisions: 10,
                                onChanged: s.voiceEnabled ? settings.setVolume : null,
                                onChangeEnd: (_) => director.say(director.phrases.voiceTest()),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      WhiteCard(
                        child: Row(
                          children: [
                            Expanded(child: Text('Unité', style: title())),
                            SegmentedButton<TempUnit>(
                              segments: const [
                                ButtonSegment(value: TempUnit.celsius, label: Text('°C')),
                                ButtonSegment(value: TempUnit.fahrenheit, label: Text('°F')),
                              ],
                              selected: {s.unit},
                              showSelectedIcon: false,
                              onSelectionChanged: (set) => settings.setUnit(set.first),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      WhiteCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            SwitchListTile(
                              title: Text('Autoriser la position', style: title()),
                              subtitle: Text("La météo suit l'endroit où tu es", style: sub()),
                              value: s.useLocation,
                              onChanged: (v) => v ? weather.useMyLocation() : weather.disableLocation(),
                            ),
                            ListTile(
                              leading: const Icon(Icons.open_in_new_rounded, color: AppColors.panelBlue),
                              title: Text('Réglages du téléphone', style: title()),
                              subtitle: Text('Si la position est bloquée', style: sub()),
                              onTap: ref.read(locationServiceProvider).openAppSettings,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      WhiteCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('À propos', style: title()),
                            const SizedBox(height: 6),
                            Text('Données météo : Open-Meteo.com (CC BY 4.0)', style: sub()),
                            Text('Polices : Fredoka et Varela Round (SIL Open Font License)', style: sub()),
                            Text('Toboo est un personnage original.', style: sub()),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

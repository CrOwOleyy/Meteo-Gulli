import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/failures.dart';
import '../../data/models/city.dart';
import '../../data/providers.dart';
import '../../domain/monkey_director.dart';
import '../../domain/weather_controller.dart';
import '../../domain/weather_mapping.dart';
import '../widgets/common.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/weather_backdrop.dart';

/// Recherche de ville (géocodage Open-Meteo) + historique des dernières villes.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _field = TextEditingController();
  Timer? _debounce;
  List<City> _results = const [];
  late List<City> _history = ref.read(localStoreProvider).loadHistory();
  bool _loading = false;
  String? _message;

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().length < 2) {
      setState(() {
        _results = const [];
        _message = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(text, speak: false));
  }

  /// [speak] : Toboo ne parle qu'à la validation, pas à chaque lettre tapée.
  Future<void> _search(String text, {required bool speak}) async {
    final query = text.trim();
    if (query.length < 2) return;
    _debounce?.cancel();
    setState(() => _loading = true);
    final director = ref.read(monkeyProvider.notifier);
    try {
      final found = await ref.read(weatherRepositoryProvider).search(query);
      if (!mounted || _field.text.trim() != query) return;
      final message = found.isEmpty ? director.phrases.searchNotFound(query) : null;
      setState(() {
        _results = found;
        _loading = false;
        _message = message;
      });
      if (message != null && speak) director.say(message);
    } on AppFailure catch (f) {
      if (!mounted) return;
      final message = director.phrases.failure(f);
      setState(() {
        _loading = false;
        _message = message;
      });
      if (speak) director.say(message);
    }
  }

  void _pick(City city) {
    ref.read(weatherProvider.notifier).selectCity(city);
    Navigator.of(context).pop();
  }

  void _useLocation() {
    ref.read(weatherProvider.notifier).useMyLocation();
    Navigator.of(context).pop();
  }

  Future<void> _clearHistory() async {
    await ref.read(localStoreProvider).clearHistory();
    setState(() => _history = const []);
  }

  @override
  Widget build(BuildContext context) {
    final talking = ref.watch(monkeyProvider.select((s) => s.speaking));
    final typing = _field.text.trim().length >= 2;
    return Scaffold(
      body: WeatherBackdrop(
        decor: Decor.clouds,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ScreenHeader(title: 'CHERCHER UNE VILLE'),
                const SizedBox(height: 16),
                TextField(
                  controller: _field,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  textCapitalization: TextCapitalization.words,
                  onChanged: _onChanged,
                  onSubmitted: (q) => _search(q, speak: true),
                  style: AppText.body(18),
                  decoration: InputDecoration(
                    hintText: 'Paris, Lyon, Dakar…',
                    hintStyle: AppText.body(18, color: AppColors.inkSoft),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.panelBlue),
                    suffixIcon: _loading
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                          )
                        : _field.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Effacer',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _field.clear();
                                  _onChanged('');
                                },
                              ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 12),
                _CityTile(
                  icon: Icons.my_location_rounded,
                  title: 'Utiliser ma position',
                  subtitle: 'Toboo trouve ta ville tout seul',
                  onTap: _useLocation,
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  SpeechBubble(text: _message!, talking: talking),
                ],
                const SizedBox(height: 12),
                if (!typing && _history.isNotEmpty)
                  Row(
                    children: [
                      Expanded(child: Text('DERNIÈRES VILLES', style: AppText.title(18))),
                      TextButton(
                        onPressed: _clearHistory,
                        child: Text('Effacer', style: AppText.body(14, color: Colors.white)),
                      ),
                    ],
                  ),
                Expanded(
                  child: ListView.separated(
                    itemCount: typing ? _results.length : _history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final city = typing ? _results[i] : _history[i];
                      return _CityTile(
                        icon: typing ? Icons.location_city_rounded : Icons.history_rounded,
                        title: city.name,
                        subtitle: city.subtitle,
                        onTap: () => _pick(city),
                      );
                    },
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

class _CityTile extends StatelessWidget {
  const _CityTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: AppColors.panelBlue, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.title(18, color: AppColors.ink)),
                    if (subtitle.isNotEmpty) Text(subtitle, style: AppText.body(13, color: AppColors.inkSoft)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

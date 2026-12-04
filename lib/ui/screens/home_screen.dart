import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/france_geo.dart';
import '../../core/theme.dart';
import '../../data/failures.dart';
import '../../data/home_widget_channel.dart';
import '../../data/models/map_weather.dart';
import '../../data/models/weather.dart';
import '../../data/providers.dart';
import '../../domain/map_controller.dart';
import '../../domain/monkey_director.dart';
import '../../domain/phrases/country_lines.dart';
import '../../domain/settings_controller.dart';
import '../../domain/weather_controller.dart';
import '../../domain/weather_mapping.dart';
import '../../domain/widget_snapshot.dart';
import '../widgets/common.dart';
import '../widgets/details_sheet.dart';
import '../widgets/forecast_widgets.dart';
import '../widgets/france_map.dart';
import '../widgets/info_panel.dart';
import '../widgets/monkey_stage.dart';
import '../widgets/sparkles.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/sun_transition.dart';
import '../widgets/tv_style.dart';
import '../widgets/weather_backdrop.dart';
import '../widgets/weather_icon.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

/// Écran principal, façon plateau de bulletin météo télé : panneau bleu
/// (météo ou carte de France) à gauche, Toboo en 3D sur ses nuages à droite,
/// bulle de dialogue, puis détails du jour, 7 jours ou villes de la carte.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Hauteur de la bulle repliée (elle grandit si le texte est plus long).
  static const _bubbleHeight = 106.0;

  int _tab = 0;
  int _reactedVersion = -1;
  String? _mapCity;
  Timer? _introFallback;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Plus d'écran d'intro : la météo se charge dès l'ouverture, et Toboo
    // arrive (saut puis coucou) dès que son modèle 3D est prêt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(weatherProvider.notifier).loadInitial();
      if (ref.read(monkeyProvider).modelReady) _startIntro();
    });
    _introFallback = Timer(const Duration(seconds: 8), _startIntro);
    // Toboo ne parle que quand l'appli est visible.
    _lifecycle = AppLifecycleListener(
      onStateChange: (s) => ref.read(monkeyProvider.notifier).setVisible(
            s == AppLifecycleState.resumed || s == AppLifecycleState.inactive,
          ),
    );
  }

  void _startIntro() {
    _introFallback?.cancel();
    if (mounted) ref.read(monkeyProvider.notifier).playIntro();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _introFallback?.cancel();
    super.dispose();
  }

  /// Toboo parle quand un chargement se termine (une seule fois par bulletin).
  /// Vérifié à chaque construction plutôt qu'avec ref.listen : l'écran est
  /// reconstruit au retour de la recherche, même si un chargement a fini
  /// pendant qu'il était caché.
  void _scheduleReaction(WeatherState s) {
    if (s.loading || s.version == _reactedVersion) return;
    _reactedVersion = s.version;
    WidgetsBinding.instance.addPostFrameCallback((_) => _react(ref.read(weatherProvider)));
  }

  void _react(WeatherState s) {
    if (!mounted || s.loading) return;
    final director = ref.read(monkeyProvider.notifier);
    final report = s.report;
    final failure = s.failure;
    if (report != null && (failure == null || s.offline)) {
      director.present(report, offline: s.offline);
      _publishWidgets(report);
    } else if (failure != null) {
      director.sayFailure(failure, version: s.version, hasCache: report != null);
    }
  }

  /// Met à jour les widgets d'écran d'accueil avec le bulletin affiché.
  void _publishWidgets(WeatherReport report) {
    final unit = ref.read(settingsProvider).unit;
    ref.read(homeWidgetChannelProvider).publish(WidgetSnapshot.build(report, unit), WidgetSnapshot.shortPhrases());
  }

  void _openSearch() => Navigator.of(context).push(SunPageRoute(builder: (_) => const SearchScreen()));

  void _openSettings() => Navigator.of(context).push(SunPageRoute(builder: (_) => const SettingsScreen()));

  void _fixLocation(FailureKind kind) {
    final location = ref.read(locationServiceProvider);
    switch (kind) {
      case FailureKind.permissionDeniedForever:
        location.openAppSettings();
      case FailureKind.locationDisabled:
        location.openLocationSettings();
      default:
        ref.read(weatherProvider.notifier).useMyLocation();
    }
  }

  void _onTab(int i) {
    if (i == _tab) return;
    setState(() => _tab = i);
    if (i == 2) _introduceMap();
  }

  /// Toboo présente la carte de France ou celle du pays de la ville.
  void _introduceMap() {
    final key = mapKeyOf(ref.read(weatherProvider).report?.city);
    final plan = ref.read(mapPlanProvider(key)).value;
    final code = plan?.code ?? key.code;
    final france = plan?.isFrance ?? (code == 'FR' || (code == null && FranceGeo.contains(key.lat, key.lon)));
    ref.read(monkeyProvider.notifier).introduceMap(
          france: france,
          inCountry: france || code == null ? null : countryLines[code]?.inCountry,
        );
  }

  void _onDayTap(int index) {
    final report = ref.read(weatherProvider).report;
    if (report == null) return;
    ref.read(weatherProvider.notifier).selectDay(index);
    ref.read(monkeyProvider.notifier).announceDay(report, index);
  }

  void _onMapCity(CityWeatherNow city) {
    setState(() => _mapCity = city.city.name);
    ref.read(monkeyProvider.notifier).announceCity(city);
  }

  void _onHourTap(HourlyForecast hour) {
    final report = ref.read(weatherProvider).report;
    if (report != null) ref.read(monkeyProvider.notifier).announceHour(report, hour);
  }

  /// Fiche détaillée d'une heure : humidité, vent, soleil, UV, air...
  void _openDetails(HourlyForecast hour) {
    final ws = ref.read(weatherProvider);
    final report = ws.report;
    if (report == null) return;
    final day = report.days.isEmpty ? 0 : ws.selectedDay.clamp(0, report.days.length - 1);
    showDetailsSheet(
      context,
      report: report,
      dayIndex: day,
      hour: hour,
      unit: ref.read(settingsProvider).unit,
      onExplain: ref.read(monkeyProvider.notifier).explain,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(monkeyProvider.select((s) => s.modelReady), (_, ready) {
      if (ready) _startIntro();
    });
    // Changement °C / °F : les widgets suivent.
    ref.listen(settingsProvider.select((s) => s.unit), (_, _) {
      final report = ref.read(weatherProvider).report;
      if (report != null) _publishWidgets(report);
    });
    final ws = ref.watch(weatherProvider);
    _scheduleReaction(ws);
    final unit = ref.watch(settingsProvider.select((s) => s.unit));
    final bubble = ref.watch(monkeyProvider.select((s) => s.bubble));
    final talking = ref.watch(monkeyProvider.select((s) => s.speaking));
    final weather = ref.read(weatherProvider.notifier);

    final report = ws.report;
    final index = report == null || report.days.isEmpty ? 0 : ws.selectedDay.clamp(0, report.days.length - 1);
    WeatherLook? look;
    if (report != null) {
      final c = report.current;
      look = index == 0
          ? WeatherMapping.of(c.weatherCode, isDay: c.isDay, temperature: c.temperature)
          : WeatherMapping.of(report.days[index].weatherCode);
    }

    final Widget leftPanel = _tab == 2
        ? MapPanel(key: const ValueKey('map'), selected: _mapCity, onCity: _onMapCity, city: report?.city)
        : InfoPanel(
            key: const ValueKey('info'),
            state: ws,
            unit: unit,
            onRetry: weather.refresh,
            onSearch: _openSearch,
            onFixLocation: _fixLocation,
          );

    final Widget bottom = switch (_tab) {
      _ when report == null && _tab != 2 => const SizedBox.shrink(),
      0 => HourlyStrip(
          key: ValueKey('hours-${report!.key}-$index'),
          report: report,
          dayIndex: index,
          unit: unit,
          onTap: _onHourTap,
          onDetails: _openDetails,
        ),
      1 => ForecastStrip(key: const ValueKey('week'), report: report!, selected: index, unit: unit, onTap: _onDayTap),
      _ => MapCityStrip(key: const ValueKey('cities'), selected: _mapCity, onCity: _onMapCity, city: report?.city),
    };

    return Scaffold(
      body: WeatherBackdrop(
        decor: look?.decor ?? Decor.clouds,
        night: look?.isNight ?? false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    const WeatherIcon(WeatherIconType.sun, size: 40),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Image.asset(
                          'assets/ui/logo.png',
                          height: 62,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: 'Météo Toboo',
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    RoundButton(icon: Icons.refresh_rounded, tooltip: 'Actualiser', onTap: weather.refresh),
                    const SizedBox(width: 6),
                    RoundButton(icon: Icons.my_location_rounded, tooltip: 'Ma position', onTap: weather.useMyLocation),
                    const SizedBox(width: 6),
                    RoundButton(icon: Icons.search_rounded, tooltip: 'Chercher une ville', onTap: _openSearch),
                    const SizedBox(width: 6),
                    RoundButton(icon: Icons.settings_rounded, tooltip: 'Réglages', onTap: _openSettings),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      // En mode carte, la France prend plus de place.
                      final leftWidth = (c.maxWidth - 10) * (_tab == 2 ? 0.68 : 0.55);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeOutCubic,
                            width: leftWidth,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 500),
                              transitionBuilder: _flip,
                              child: leftPanel,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(child: _MonkeyPanel()),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                // La bulle s'agrandit par-dessus les onglets quand Toboo a
                // beaucoup à dire : les panneaux et le singe ne bougent pas.
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: _bubbleHeight),
                        const SizedBox(height: 10),
                        HomeTabs(index: _tab, onChanged: _onTab),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 118,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            transitionBuilder: (child, anim) => SlideTransition(
                              position: Tween(begin: const Offset(0, 0.25), end: Offset.zero)
                                  .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: bottom,
                          ),
                        ),
                      ],
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ExpandingSpeechBubble(
                        text: bubble ?? 'Toboo se prépare…',
                        talking: talking,
                        collapsedHeight: _bubbleHeight,
                        maxHeight: _bubbleHeight + 10 + 44 + 8 + 118,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Le panneau se retourne comme un carton télé quand on change d'onglet.
  static Widget _flip(Widget child, Animation<double> anim) {
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, child) {
        final angle = (1 - anim.value) * 1.5708;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY(angle),
          child: Opacity(opacity: anim.value < 0.5 ? 0 : 1, child: child),
        );
      },
    );
  }
}

/// Panneau de droite : ciel clair pailleté, Toboo en 3D debout sur un tapis
/// de nuages, bouton voix et badge à son nom.
class _MonkeyPanel extends ConsumerWidget {
  const _MonkeyPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final talking = ref.watch(monkeyProvider.select((s) => s.speaking));
    return GlossyPanel(
      // Blanc en haut, bleu ciel en bas : le tapis de nuages ressort.
      colors: const [Color(0xFFFFFFFF), Color(0xFFB9E3FF)],
      gloss: 0,
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.3),
                  radius: 0.9,
                  colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: CloudFloor(height: 84)),
          const Positioned.fill(child: MonkeyStage()),
          Positioned(
            top: 8,
            right: 8,
            child: RoundButton(
              icon: talking ? Icons.volume_off_rounded : Icons.record_voice_over_rounded,
              tooltip: talking ? 'Couper la voix' : 'Relancer la voix',
              color: AppColors.sunOrange,
              onTap: ref.read(monkeyProvider.notifier).toggleVoice,
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: IgnorePointer(
              child: Center(
                child: GlossyPill(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: TvText('TOBOO', size: 15, outlineWidth: 3.5, shadow: false),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/failures.dart';
import '../data/models/city.dart';
import '../data/models/weather.dart';
import '../data/providers.dart';
import 'settings_controller.dart';

class WeatherState {
  const WeatherState({
    this.report,
    this.loading = false,
    this.failure,
    this.offline = false,
    this.selectedDay = 0,
    this.version = 0,
  });

  /// Bulletin affiché (frais, ou sorti du cache).
  final WeatherReport? report;
  final bool loading;
  final AppFailure? failure;

  /// Vrai quand [report] vient du cache faute de réseau.
  final bool offline;

  /// Jour sélectionné dans les prévisions (0 = aujourd'hui).
  final int selectedDay;

  /// Incrémenté à chaque chargement terminé : sert à ne parler qu'une fois.
  final int version;

  WeatherState copyWith({
    WeatherReport? report,
    bool? loading,
    AppFailure? failure,
    bool clearFailure = false,
    bool? offline,
    int? selectedDay,
    int? version,
  }) =>
      WeatherState(
        report: report ?? this.report,
        loading: loading ?? this.loading,
        failure: clearFailure ? null : failure ?? this.failure,
        offline: offline ?? this.offline,
        selectedDay: selectedDay ?? this.selectedDay,
        version: version ?? this.version,
      );
}

final weatherProvider = NotifierProvider<WeatherController, WeatherState>(WeatherController.new);

/// Charge la météo selon la position ou la ville choisie, avec repli sur le cache.
class WeatherController extends Notifier<WeatherState> {
  int _request = 0;
  bool _started = false;

  @override
  WeatherState build() => WeatherState(report: ref.read(weatherRepositoryProvider).cached());

  /// Premier chargement (appelé par l'écran d'intro).
  Future<void> loadInitial() async {
    if (_started) return;
    _started = true;
    await refresh();
  }

  Future<void> refresh() {
    final settings = ref.read(settingsProvider);
    if (settings.useLocation) return _load(_locate, allowCityFallback: true);
    final city = ref.read(localStoreProvider).loadSelectedCity() ?? state.report?.city;
    if (city != null) return _load(() async => city);
    state = state.copyWith(
      loading: false,
      failure: const AppFailure(FailureKind.needCity),
      version: state.version + 1,
    );
    return Future.value();
  }

  /// Ville choisie dans la recherche : on quitte le mode « position ».
  Future<void> selectCity(City city) async {
    final store = ref.read(localStoreProvider);
    await store.saveSelectedCity(city);
    await store.pushHistory(city);
    ref.read(settingsProvider.notifier).setUseLocation(false);
    await _load(() async => city);
  }

  /// Revient au mode « position du téléphone ».
  Future<void> useMyLocation() {
    ref.read(settingsProvider.notifier).setUseLocation(true);
    return _load(_locate, allowCityFallback: false);
  }

  /// Désactive la position : on garde la ville actuelle comme ville choisie.
  Future<void> disableLocation() async {
    ref.read(settingsProvider.notifier).setUseLocation(false);
    final current = state.report?.city;
    if (current != null) {
      await ref.read(localStoreProvider).saveSelectedCity(current);
    }
  }

  void selectDay(int index) {
    final days = state.report?.days.length ?? 0;
    if (index < 0 || index >= days) return;
    state = state.copyWith(selectedDay: index);
  }

  Future<City> _locate() => ref.read(locationServiceProvider).currentCity();

  Future<void> _load(Future<City> Function() resolveCity, {bool allowCityFallback = false}) async {
    final token = ++_request;
    state = state.copyWith(loading: true, clearFailure: true);
    try {
      final city = await resolveCity();
      final report = await ref.read(weatherRepositoryProvider).fetch(city);
      if (!ref.mounted || token != _request) return;
      state = WeatherState(report: report, version: state.version + 1);
    } on AppFailure catch (f) {
      if (!ref.mounted || token != _request) return;
      // Position refusée : repli sur la dernière ville choisie si on en a une.
      final saved = ref.read(localStoreProvider).loadSelectedCity();
      if (f.isLocationProblem && allowCityFallback && saved != null) {
        await _load(() async => saved);
        return;
      }
      state = state.copyWith(
        loading: false,
        failure: f,
        offline: f.kind == FailureKind.noNetwork && state.report != null,
        selectedDay: 0,
        version: state.version + 1,
      );
    } catch (e) {
      if (!ref.mounted || token != _request) return;
      state = state.copyWith(
        loading: false,
        failure: AppFailure(FailureKind.unknown, '$e'),
        version: state.version + 1,
      );
    }
  }
}

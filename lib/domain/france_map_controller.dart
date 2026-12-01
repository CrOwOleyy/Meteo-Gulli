import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/map_weather.dart';
import '../data/providers.dart';

/// Météo des grandes villes pour la carte de France (chargée à la demande,
/// rechargée avec ref.invalidate).
final franceMapProvider = FutureProvider<List<CityWeatherNow>>(
  (ref) => ref.read(weatherRepositoryProvider).franceNow(),
);

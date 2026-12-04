import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/france_geo.dart';
import '../core/world_geo.dart';
import '../data/models/city.dart';
import '../data/models/map_weather.dart';
import '../data/providers.dart';
import 'phrases/country_lines.dart';

/// Ville autour de laquelle la carte est construite.
typedef MapKey = ({String name, double lat, double lon, String? code});

/// Sans ville (premier lancement hors ligne), la carte montre la France.
MapKey mapKeyOf(City? city) => city == null
    ? (name: 'Paris', lat: 48.86, lon: 2.35, code: 'FR')
    : (name: city.name, lat: city.latitude, lon: city.longitude, code: city.countryCode?.toUpperCase());

/// La carte à montrer : la France en relief (rendu Blender), ou le pays de
/// la ville choisie dessiné à partir de ses contours.
class MapPlan {
  const MapPlan.france()
      : view = null,
        cities = FranceGeo.cities,
        code = 'FR',
        countryName = 'France';

  /// [place] : code de la ville quand Toboo connaît ce lieu à part (La
  /// Réunion, dessinée avec la France dans les contours).
  MapPlan.country(CountryView this.view, {String? place})
      : cities = view.cities,
        code = place != null && countryLines.containsKey(place) ? place : view.country.code,
        countryName = view.country.name;

  /// Null pour la carte de France en relief.
  final CountryView? view;
  final List<MapCity> cities;
  final String code;
  final String countryName;

  bool get isFrance => view == null;

  /// « CARTE DE FRANCE », « CARTE D'ALGÉRIE », « CARTE DU JAPON ».
  String get title {
    if (isFrance) return 'CARTE DE FRANCE';
    final where = countryLines[code]?.inCountry;
    if (where == null) return 'CARTE : ${countryName.toUpperCase()}';
    return 'CARTE ${ofCountry(where).toUpperCase()}';
  }

  /// « en Algérie » → « d'Algérie », « au Japon » → « du Japon »,
  /// « aux États-Unis » → « des États-Unis », « à Cuba » → « de Cuba ».
  static String ofCountry(String inCountry) {
    final space = inCountry.indexOf(' ');
    if (space < 0) return 'de $inCountry';
    final word = inCountry.substring(0, space), rest = inCountry.substring(space + 1);
    return switch (word) {
      'au' => 'du $rest',
      'aux' => 'des $rest',
      _ => RegExp(r'^[AEIOUYÂÉÈÊÎÏÔaeiouyâéèêîïô]').hasMatch(rest) ? "d'$rest" : 'de $rest',
    };
  }
}

/// Choisit la carte (contours chargés à la demande).
Future<MapPlan> planMap(MapKey key) async {
  if (key.code == 'FR' && FranceGeo.contains(key.lat, key.lon)) return const MapPlan.france();
  final geo = await WorldGeo.load();
  var country = geo[key.code];
  // Code inconnu des contours (La Réunion est dans la France) ou ville hors
  // du pays annoncé : on cherche le pays qui la contient.
  if (country == null || !country.contains(key.lat, key.lon)) {
    country = geo.countryAt(key.lat, key.lon) ?? country;
  }
  if (country == null || (country.code == 'FR' && FranceGeo.contains(key.lat, key.lon))) {
    return const MapPlan.france();
  }
  return MapPlan.country(CountryView.around(country, key.name, key.lat, key.lon), place: key.code);
}

final mapPlanProvider = FutureProvider.family<MapPlan, MapKey>((ref, key) => planMap(key));

/// Météo du moment des villes de la carte (un seul appel Open-Meteo).
final mapWeatherProvider = FutureProvider.family<List<CityWeatherNow>, MapKey>((ref, key) async {
  final plan = await ref.watch(mapPlanProvider(key).future);
  return ref.read(weatherRepositoryProvider).citiesNow(plan.cities);
});

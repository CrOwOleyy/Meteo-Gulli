import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:meteo_toboo/core/france_geo.dart';
import 'package:meteo_toboo/core/world_geo.dart';
import 'package:meteo_toboo/data/failures.dart';
import 'package:meteo_toboo/data/models/city.dart';
import 'package:meteo_toboo/data/models/map_weather.dart';
import 'package:meteo_toboo/data/models/settings.dart';
import 'package:meteo_toboo/data/models/weather.dart';
import 'package:meteo_toboo/domain/phrases/cloudy_lines.dart';
import 'package:meteo_toboo/domain/phrases/cold_lines.dart';
import 'package:meteo_toboo/domain/phrases/country_lines.dart';
import 'package:meteo_toboo/domain/phrases/night_lines.dart';
import 'package:meteo_toboo/domain/phrases/rain_lines.dart';
import 'package:meteo_toboo/domain/phrases/snow_lines.dart';
import 'package:meteo_toboo/domain/phrases/storm_lines.dart';
import 'package:meteo_toboo/domain/phrases/sunny_lines.dart';
import 'package:meteo_toboo/domain/map_controller.dart';
import 'package:meteo_toboo/domain/toboo_phrases.dart';
import 'package:meteo_toboo/domain/units.dart';
import 'package:meteo_toboo/domain/weather_details.dart';
import 'package:meteo_toboo/domain/weather_mapping.dart';
import 'package:meteo_toboo/domain/widget_snapshot.dart';

WeatherReport _report({required int code, required double temp, bool isDay = true, int rain = 10, double wind = 10, City? city}) {
  final now = DateTime(2026, 12, 1, 10);
  return WeatherReport(
    city: city ?? const City(name: 'Lyon', latitude: 45.75, longitude: 4.85, country: 'France', countryCode: 'FR'),
    current: CurrentWeather(
      time: now,
      temperature: temp,
      apparentTemperature: temp - 2,
      weatherCode: code,
      isDay: isDay,
      windSpeed: wind,
    ),
    days: [
      for (var i = 0; i < 7; i++)
        DailyForecast(
          date: now.add(Duration(days: i)),
          weatherCode: code,
          tempMax: temp + 3,
          tempMin: temp - 3,
          precipitationProbability: rain,
          windSpeedMax: wind,
        ),
    ],
    fetchedAt: now,
    hours: [
      for (var i = 0; i < 48; i++)
        HourlyForecast(
          time: DateTime(2026, 12, 1).add(Duration(hours: i)),
          weatherCode: code,
          temperature: temp + (i % 24) / 6,
          precipitationProbability: rain,
          isDay: (i % 24) >= 8 && (i % 24) < 17,
        ),
    ],
  );
}

void main() {
  group('Correspondance WMO → décor, animation', () {
    // Les six cas du cahier des charges.
    final cases = <String, (int, bool, double, Decor, String, WeatherKind)>{
      'soleil': (0, true, 22, Decor.sun, 'sun', WeatherKind.sunny),
      'nuageux': (3, true, 12, Decor.clouds, 'cloud', WeatherKind.cloudy),
      'pluie': (63, true, 11, Decor.rain, 'rain', WeatherKind.rain),
      'neige': (73, true, -2, Decor.snow, 'cold', WeatherKind.snow),
      'orage': (95, true, 18, Decor.storm, 'rain', WeatherKind.storm),
      'nuit': (0, false, 14, Decor.stars, 'cloud', WeatherKind.night),
    };
    cases.forEach((name, c) {
      test(name, () {
        final look = WeatherMapping.of(c.$1, isDay: c.$2, temperature: c.$3);
        expect(look.decor, c.$4);
        expect(look.clip, c.$5);
        expect(look.kind, c.$6);
      });
    });

    test('froid sec : Toboo grelotte et met son bonnet', () {
      final look = WeatherMapping.of(0, temperature: 2);
      expect(look.decor, Decor.sun);
      expect(look.clip, 'cold');
      expect(WeatherMapping.needsWinterOutfit(0, 2), isTrue);
      expect(WeatherMapping.needsWinterOutfit(0, 20), isFalse);
      expect(WeatherMapping.needsWinterOutfit(71, 3), isTrue);
    });

    test('code inconnu : pas de plantage', () {
      final look = WeatherMapping.of(1234);
      expect(look.kind, WeatherKind.cloudy);
    });

    test('nuit : icônes lune', () {
      expect(WeatherMapping.of(0, isDay: false).icon, WeatherIconType.moon);
      expect(WeatherMapping.of(2, isDay: false).icon, WeatherIconType.moonCloud);
    });
  });

  group('Phrases de Toboo', () {
    final phrases = TobooPhrases(random: Random(1));

    String say(int code, double temp, {bool isDay = true, City? city}) {
      final report = _report(code: code, temp: temp, isDay: isDay, city: city);
      final look = WeatherMapping.of(code, isDay: isDay, temperature: temp);
      return phrases.present(report, look, TempUnit.celsius, now: DateTime(2026, 12, 4, 9));
    }

    bool usesPool(String text, List<String> pool) => pool.any(text.contains);

    // Chaque temps puise dans sa réserve de répliques.
    final cases = <String, (int, double, bool, List<String>)>{
      'soleil': (0, 22, true, sunnyLines),
      'nuageux': (3, 12, true, cloudyLines),
      'pluie': (63, 11, true, rainLines),
      'neige': (73, -2, true, snowLines),
      'orage': (95, 18, true, stormLines),
      'nuit': (0, 14, false, nightLines),
      'froid sec': (0, 1, true, coldLines),
    };
    cases.forEach((name, c) {
      test('$name : bonne réserve', () {
        for (var i = 0; i < 10; i++) {
          final text = say(c.$1, c.$2, isDay: c.$3);
          expect(text, contains('Lyon'));
          expect(usesPool(text, c.$4), isTrue, reason: text);
        }
      });
    });

    test('réserves : 70 répliques au moins, uniques, sans tiret long', () {
      final pools = {
        'soleil': sunnyLines,
        'nuageux': cloudyLines,
        'pluie': rainLines,
        'neige': snowLines,
        'orage': stormLines,
        'nuit': nightLines,
        'froid': coldLines,
      };
      final timeWords = RegExp(r"\b(aujourd'hui|demain|hier|ce matin|cet après-midi)\b", caseSensitive: false);
      pools.forEach((name, lines) {
        expect(lines.length, greaterThanOrEqualTo(70), reason: name);
        expect(lines.toSet().length, lines.length, reason: '$name : doublons');
        for (final l in lines) {
          expect(l.contains('\u2014') || l.contains('\u2013'), isFalse, reason: l);
          expect(RegExp(r'\d').hasMatch(l), isFalse, reason: l);
          expect(l.length, lessThanOrEqualTo(160), reason: l);
          expect(timeWords.hasMatch(l), isFalse, reason: '$name : $l');
        }
      });
    });

    test('pays étranger : le pays est cité', () {
      const madrid = City(name: 'Madrid', latitude: 40.4, longitude: -3.7, countryCode: 'ES');
      expect(say(0, 24, city: madrid), contains('à Madrid, en Espagne'));
    });

    test('recherche d\'un pays : « au Japon », pas « à Japon »', () {
      const japon = City(name: 'Japon', latitude: 35.7, longitude: 139.7, country: 'Japon', countryCode: 'JP');
      for (var i = 0; i < 6; i++) {
        final text = say(0, 12, city: japon);
        expect(text, contains('au Japon'));
        expect(text, isNot(contains('à Japon')));
      }
    });

    test('répliques par pays : bien formées', () {
      expect(countryLines.length, greaterThanOrEqualTo(40));
      countryLines.forEach((code, c) {
        expect(c.inCountry, isNotEmpty, reason: code);
        expect(c.facts, isNotEmpty, reason: code);
        for (final l in [...c.greetings, ...c.facts]) {
          expect(l.contains('\u2014') || l.contains('\u2013'), isFalse, reason: l);
        }
      });
    });

    test('jamais deux fois la même variante d\'affilée', () {
      final p = TobooPhrases(random: Random(3));
      var previous = '';
      for (var i = 0; i < 20; i++) {
        final g = p.voiceTest();
        expect(g, isNot(previous));
        previous = g;
      }
    });

    test('bonjour selon le moment de la journée', () {
      expect(phrases.greeting(DateTime(2026, 12, 4, 8)), isNotEmpty);
      expect(phrases.greeting(DateTime(2026, 12, 4, 23)), isNotEmpty);
    });

    test('messages d\'erreur', () {
      expect(phrases.failure(const AppFailure(FailureKind.noNetwork)), isNotEmpty);
      expect(phrases.failure(const AppFailure(FailureKind.cityNotFound, 'Zzzz')), contains('Zzzz'));
      expect(phrases.failure(const AppFailure(FailureKind.permissionDenied)), contains('ville'));
    });

    test('annonce d\'un jour', () {
      final report = _report(code: 61, temp: 9);
      final look = WeatherMapping.of(61, temperature: 9);
      expect(phrases.announceDay(report, 1, look, TempUnit.celsius), contains('emain'));
    });

    test('annonce d\'une heure', () {
      final report = _report(code: 61, temp: 9);
      final h = report.hoursOf(0)[15];
      final look = WeatherMapping.of(h.weatherCode, isDay: h.isDay, temperature: h.temperature);
      expect(phrases.announceHour(report, h, look, TempUnit.celsius), contains('15 heures'));
      expect(TobooPhrases.spokenHour(0), 'à minuit');
      expect(TobooPhrases.spokenHour(12), 'à midi');
    });
  });

  group('Widgets d\'écran d\'accueil', () {
    test('bulletin des widgets', () {
      final r = _report(code: 2, temp: 15);
      final d = WidgetSnapshot.build(r, TempUnit.celsius, random: Random(1));
      expect(d['city'], 'Lyon');
      expect(d['temp'], '15°');
      expect(d['icon'], 'sun_cloud');
      expect(d['hours'], hasLength(6));
      expect((d['hours']! as List).first, containsPair('t', 'MAINT.'));
      expect(d['days'], hasLength(5));
      expect((d['days']! as List).first, containsPair('d', 'MER'));
      expect(d['lat'], 45.75);
      expect((d['phrase']! as String).length, lessThanOrEqualTo(WidgetSnapshot.maxPhraseLength));
    });

    test('répliques courtes pour chaque type de temps', () {
      final p = WidgetSnapshot.shortPhrases();
      expect(p.keys, containsAll(['sunny', 'cloudy', 'rain', 'snow', 'storm', 'night', 'cold']));
      for (final lines in p.values) {
        expect(lines, isNotEmpty);
        expect(lines.every((l) => l.length <= WidgetSnapshot.maxPhraseLength), isTrue);
      }
    });

    test('noms des icônes = fichiers wx_*.png', () {
      expect(WidgetSnapshot.iconKey(WeatherIconType.moonCloud), 'moon_cloud');
      expect(WidgetSnapshot.kindKey(WeatherMapping.of(0, temperature: 2), 2), 'cold');
      expect(WidgetSnapshot.kindKey(WeatherMapping.of(95, temperature: 20), 20), 'storm');
    });
  });

  group('Unités et cache', () {
    test('températures parlées', () {
      expect(Units.spoken(-3, TempUnit.celsius), 'moins 3 degrés');
      expect(Units.spoken(1, TempUnit.celsius), '1 degré');
      expect(Units.temp(0, TempUnit.fahrenheit), '32°');
    });

    test('aller-retour JSON du bulletin', () {
      final r = _report(code: 2, temp: 15);
      final back = WeatherReport.fromJson(r.toJson());
      expect(back.city.name, 'Lyon');
      expect(back.current.weatherCode, 2);
      expect(back.days, hasLength(7));
      expect(back.key, r.key);
      expect(back.hours, hasLength(48));
      expect(back.hoursOf(1), hasLength(24));
    });

    test('carte : météo multi-villes', () {
      const city = MapCity('Brest', 48.39, -4.49);
      final now = CityWeatherNow.fromOpenMeteo(city, {
        'current': {'temperature_2m': 11.4, 'is_day': 0, 'weather_code': 61},
        'daily': {
          'temperature_2m_max': [13.0],
          'temperature_2m_min': [7.5],
        },
      });
      expect(now.temperature, 11.4);
      expect(now.isDay, isFalse);
      expect(now.tempMin, 7.5);
    });

    test('carte : toutes les villes tombent dans le cadre', () {
      const box = Rect.fromLTWH(0, 0, 200, 200);
      for (final c in FranceGeo.cities) {
        final p = FranceGeo.project(c.latitude, c.longitude, box);
        expect(box.contains(p), isTrue, reason: c.name);
        expect(FranceGeo.contains(c.latitude, c.longitude), isTrue);
      }
      expect(FranceGeo.contains(40.71, -74.0), isFalse); // New York
      expect(FranceGeo.path(box).getBounds().width, greaterThan(150));
    });

    test('carte : annonce éclair', () {
      final p = TobooPhrases(random: Random(2));
      final look = WeatherMapping.of(0, temperature: 18);
      final text = p.cityFlash('Marseille', look, 18, TempUnit.celsius);
      expect(text, contains('Marseille'));
      expect(text, contains('18 degrés'));
    });

    test('lecture de la réponse Open-Meteo', () {
      final json = {
        'current': {
          'time': '2026-12-01T10:15',
          'temperature_2m': 8.1,
          'apparent_temperature': 5.2,
          'is_day': 1,
          'weather_code': 3,
          'wind_speed_10m': 12.3,
        },
        'daily': {
          'time': ['2026-12-01', '2026-12-02'],
          'weather_code': [3, 61],
          'temperature_2m_max': [9.0, 10.5],
          'temperature_2m_min': [2.0, null],
          'precipitation_probability_max': [20, 80],
          'wind_speed_10m_max': [15.0, 22.0],
        },
        'hourly': {
          'time': ['2026-12-01T00:00', '2026-12-01T01:00', '2026-12-02T00:00'],
          'temperature_2m': [3.0, 2.5, 4.0],
          'weather_code': [3, 3, 61],
          'precipitation_probability': [10, null, 70],
          'is_day': [0, 0, 0],
        },
      };
      final r = WeatherReport.fromOpenMeteo(const City(name: 'X', latitude: 0, longitude: 0), json, DateTime(2026));
      expect(r.current.temperature, 8.1);
      expect(r.days, hasLength(1)); // le jour incomplet est ignoré
      expect(r.rainChanceToday, 20);
      expect(r.hours, hasLength(3));
      expect(r.hoursOf(0).map((h) => h.time.hour), [0, 1]);
      expect(r.hours[1].precipitationProbability, isNull);
    });
  });
  group('Météo en détail', () {
    HourlyForecast hour({bool day = true, double? uv, int? aqi, double wind = 20, int dir = 0}) => HourlyForecast(
          time: DateTime(2026, 12, 4, day ? 14 : 23),
          weatherCode: 2,
          temperature: 12,
          precipitationProbability: 60,
          isDay: day,
          apparentTemperature: 9,
          humidity: 82,
          windSpeed: wind,
          windDirection: dir,
          windGusts: 45,
          pressure: 1024,
          visibility: 23000,
          uvIndex: uv,
          cloudCover: 80,
          precipitation: 1.2,
          airQuality: aqi,
        );
    final day = DailyForecast(
      date: DateTime(2026, 12, 4),
      weatherCode: 2,
      tempMax: 14,
      tempMin: 7,
      precipitationProbability: 60,
      windSpeedMax: 30,
      sunrise: DateTime(2026, 12, 4, 7, 53),
      sunset: DateTime(2026, 12, 4, 17, 3),
      daylightSeconds: 33000,
      uvIndexMax: 2,
    );

    test('libellés et formats', () {
      expect(WeatherDetails.direction(0), 'nord');
      expect(WeatherDetails.direction(100), 'est');
      expect(WeatherDetails.directionShort(225), 'SO');
      expect(WeatherDetails.fromDirection(90), "de l'est");
      expect(WeatherDetails.fromDirection(315), 'du nord-ouest');
      expect(WeatherDetails.windLabel(0.5), 'Pas un souffle');
      expect(WeatherDetails.windLabel(35), 'Vent fort');
      expect(WeatherDetails.uvLabel(6.5), 'Élevé');
      expect(WeatherDetails.airLabel(66), 'Médiocre');
      expect(WeatherDetails.visibilityText(23140), '23 km');
      expect(WeatherDetails.visibilityText(2500), '2,5 km');
      expect(WeatherDetails.visibilityText(320), '300 m');
      expect(WeatherDetails.duration(33000), '9 h 10');
      expect(WeatherDetails.clock(DateTime(2026, 1, 1, 7, 3)), '7:03');
    });

    test('position du soleil', () {
      expect(WeatherDetails(hour(), day, TempUnit.celsius).sunProgress, closeTo(0.72, 0.01));
      expect(WeatherDetails(hour(day: false), day, TempUnit.celsius).sunProgress, isNull);
    });

    test('Toboo explique chaque case, sans tiret long', () {
      final d = WeatherDetails(hour(uv: 3, aqi: 30), day, TempUnit.celsius, random: Random(1));
      for (final kind in DetailKind.values) {
        final text = d.explain(kind);
        expect(text, isNotEmpty, reason: kind.name);
        expect(text.contains('\u2014') || text.contains('\u2013'), isFalse, reason: text);
      }
      expect(d.explain(DetailKind.wind), contains('du nord'));
      expect(d.explain(DetailKind.wind), contains('rafales'));
      expect(d.explain(DetailKind.sun), contains('17 heures 3'));
      expect(d.explain(DetailKind.feels), contains('9 degrés'));
      final night = WeatherDetails(hour(day: false, uv: 0), day, TempUnit.celsius);
      expect(night.explain(DetailKind.uv), startsWith('La nuit'));
      expect(night.explain(DetailKind.air), contains("pas de nouvelles"));
      expect(night.has(DetailKind.air), isFalse);
    });

    test('nouvelles données lues, gardées en cache et qualité de l\'air ajoutée', () {
      final json = {
        'current': {'time': '2026-12-04T14:00', 'temperature_2m': 12.0, 'is_day': 1, 'weather_code': 2},
        'daily': {
          'time': ['2026-12-04'],
          'weather_code': [2],
          'temperature_2m_max': [14.0],
          'temperature_2m_min': [7.0],
          'sunrise': ['2026-12-04T07:53'],
          'sunset': ['2026-12-04T17:03'],
          'daylight_duration': [33000.0],
          'uv_index_max': [2.1],
        },
        'hourly': {
          'time': ['2026-12-04T13:00', '2026-12-04T14:00'],
          'temperature_2m': [11.0, 12.0],
          'weather_code': [2, 2],
          'relative_humidity_2m': [80, 82],
          'wind_direction_10m': [270, 280],
          'pressure_msl': [1023.4, 1024.1],
          'visibility': [24140.0, null],
        },
      };
      final r = WeatherReport.fromOpenMeteo(const City(name: 'Alger', latitude: 36.75, longitude: 3.06), json, DateTime(2026))
          .withAirQuality({
        'hourly': {
          'time': ['2026-12-04T13:00', '2026-12-04T14:00'],
          'european_aqi': [40, null],
        },
      });
      expect(r.today!.sunset, DateTime(2026, 12, 4, 17, 3));
      expect(r.today!.daylightSeconds, 33000);
      expect(r.hours[1].humidity, 82);
      expect(r.hours[1].visibility, isNull);
      expect(r.hours[0].airQuality, 40);
      expect(r.hours[1].airQuality, isNull);
      expect(r.hourAt(DateTime(2026, 12, 4, 14, 20))!.pressure, 1024.1);
      final back = WeatherReport.fromJson(jsonRoundTrip(r.toJson()));
      expect(back.hours[0].airQuality, 40);
      expect(back.hours[0].windDirection, 270);
      expect(back.today!.sunrise, DateTime(2026, 12, 4, 7, 53));
      // anciens bulletins sans détails : toujours lisibles
      final old = HourlyForecast.fromJson({'t': '2026-12-04T13:00:00.000', 'c': 2, 'temp': 11.0});
      expect(old.humidity, isNull);
      expect(old.airQuality, isNull);
    });
  });

  group('Carte du pays', () {
    test('titre de la carte', () {
      expect(MapPlan.ofCountry('en Algérie'), "d'Algérie");
      expect(MapPlan.ofCountry('en Chine'), 'de Chine');
      expect(MapPlan.ofCountry('au Japon'), 'du Japon');
      expect(MapPlan.ofCountry('aux États-Unis'), 'des États-Unis');
      expect(const MapPlan.france().title, 'CARTE DE FRANCE');
    });

    final world = WorldGeo.parse(File('assets/geo/world.json').readAsStringSync());

    test('le pays de chaque ville', () {
      expect(world.countryAt(36.75, 3.06)?.code, 'DZ');
      expect(world.countryAt(35.68, 139.69)?.code, 'JP');
      expect(world.countryAt(46.20, 6.14)?.code, 'CH'); // Genève, à côté de la France
      expect(world.countryAt(-20.88, 55.45)?.code, 'FR'); // La Réunion
      expect(world['dz']?.name, 'Algérie');
    });

    test('la carte garde le bon groupe d\'îles', () {
      final us = CountryView.around(world['US']!, 'New York', 40.71, -74.01);
      expect(us.bounds.left, greaterThan(-130)); // pas l'Alaska
      expect(us.cities.first.name, 'New York');
      final alaska = CountryView.around(world['US']!, 'Anchorage', 61.22, -149.9);
      expect(alaska.bounds.right, lessThan(-129));
      final fr = CountryView.around(world['FR']!, 'Saint-Denis', -20.88, 55.45);
      expect(fr.bounds.width, lessThan(2)); // La Réunion seule
      // l'Extrême-Orient russe passe la ligne de changement de date
      final ru = CountryView.around(world['RU']!, 'Moscou', 55.75, 37.62);
      expect(ru.bounds.right, greaterThan(180));
      expect(ru.project(64.7, -177.5).dx, inInclusiveRange(0.9, 1.0));
    });

    test('villes en français, espacées, la ville choisie en premier', () {
      final dz = CountryView.around(world['DZ']!, 'Alger', 36.75, 3.06);
      final names = dz.cities.map((c) => c.name).toList();
      expect(names.first, 'Alger');
      expect(names.where((n) => n == 'Alger'), hasLength(1)); // pas de doublon avec « Algiers »
      expect(names, contains('Oran'));
      expect(dz.cities.length, inInclusiveRange(3, CountryView.maxCities));
      final jp = CountryView.around(world['JP']!, 'Kyoto', 35.01, 135.77);
      expect(jp.cities.first.name, 'Kyoto');
      expect(jp.cities.map((c) => c.name), contains('Tokyo'));
      for (final v in [dz, jp]) {
        for (final c in v.cities) {
          final p = v.project(c.latitude, c.longitude);
          expect(p.dx, inInclusiveRange(-0.05, 1.05), reason: c.name);
          expect(p.dy, inInclusiveRange(-0.05, 1.05), reason: c.name);
        }
      }
    });

    test('choix de la carte', () async {
      expect((await planMap((name: 'Lyon', lat: 45.76, lon: 4.84, code: 'FR'))).isFrance, isTrue);
      expect(MapPlan.country(CountryView.around(world['FR']!, 'Saint-Denis', -20.88, 55.45), place: 'RE').title,
          'CARTE DE LA RÉUNION');
      final dz = MapPlan.country(CountryView.around(world['DZ']!, 'Alger', 36.75, 3.06), place: 'DZ');
      expect(dz.title, "CARTE D'ALGÉRIE");
      expect(dz.cities.first.name, 'Alger');
    });

    test('Toboo présente le bon pays', () {
      final p = TobooPhrases(random: Random(3));
      expect(p.mapIntro(), contains('carte'));
      expect(p.mapIntro(france: false, inCountry: 'en Algérie'), contains('en Algérie'));
      expect(p.mapIntro(france: false), isNot(contains('France')));
    });
  });
}

Map<String, dynamic> jsonRoundTrip(Map<String, dynamic> j) => jsonDecode(jsonEncode(j)) as Map<String, dynamic>;

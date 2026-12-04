import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:meteo_toboo/core/france_geo.dart';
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
import 'package:meteo_toboo/domain/toboo_phrases.dart';
import 'package:meteo_toboo/domain/units.dart';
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
}

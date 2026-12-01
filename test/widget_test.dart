import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:meteo_toboo/core/france_geo.dart';
import 'package:meteo_toboo/data/failures.dart';
import 'package:meteo_toboo/data/models/city.dart';
import 'package:meteo_toboo/data/models/map_weather.dart';
import 'package:meteo_toboo/data/models/settings.dart';
import 'package:meteo_toboo/data/models/weather.dart';
import 'package:meteo_toboo/domain/toboo_phrases.dart';
import 'package:meteo_toboo/domain/units.dart';
import 'package:meteo_toboo/domain/weather_mapping.dart';

WeatherReport _report({required int code, required double temp, bool isDay = true, int rain = 10, double wind = 10}) {
  final now = DateTime(2026, 12, 1, 10);
  return WeatherReport(
    city: const City(name: 'Lyon', latitude: 45.75, longitude: 4.85, country: 'France'),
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

    String say(int code, double temp, {bool isDay = true}) {
      final report = _report(code: code, temp: temp, isDay: isDay);
      final look = WeatherMapping.of(code, isDay: isDay, temperature: temp);
      return phrases.present(report, look, TempUnit.celsius);
    }

    test('soleil : lunettes ou crème', () {
      final text = say(0, 22);
      expect(text, contains('Lyon'));
      expect(text, anyOf(contains('crème'), contains('lunettes')));
    });

    test('pluie : parapluie', () => expect(say(63, 11), contains('parapluie')));
    test('neige : bonnet', () => expect(say(73, -2), contains('onnet')));
    test('orage : rester au chaud ou à l\'abri', () => expect(say(95, 18), anyOf(contains('chaud'), contains('abri'))));
    test('nuit : étoiles ou lune', () => expect(say(0, 14, isDay: false), anyOf(contains('étoile'), contains('lune'))));
    test('froid : bonnet et écharpe', () => expect(say(0, 1), contains('écharpe')));

    test('jamais deux fois la même variante d\'affilée', () {
      final p = TobooPhrases(random: Random(3));
      var previous = '';
      for (var i = 0; i < 20; i++) {
        final g = p.greeting();
        expect(g, isNot(previous));
        previous = g;
      }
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
      };
      final r = WeatherReport.fromOpenMeteo(const City(name: 'X', latitude: 0, longitude: 0), json, DateTime(2026));
      expect(r.current.temperature, 8.1);
      expect(r.days, hasLength(1)); // le jour incomplet est ignoré
      expect(r.rainChanceToday, 20);
    });
  });
}

import 'dart:math';

import '../data/models/settings.dart';
import '../data/models/weather.dart';
import 'units.dart';

/// Cases de la fiche « La météo en détail ».
enum DetailKind { feels, humidity, wind, pressure, sun, uv, visibility, air, rain, clouds }

/// Les détails d'une heure (et de sa journée), mis en mots pour les enfants :
/// valeurs affichées, petits commentaires, et l'explication que Toboo dit
/// quand on touche une case.
class WeatherDetails {
  WeatherDetails(this.hour, this.day, this.unit, {Random? random}) : _random = random ?? Random();

  final HourlyForecast hour;
  final DailyForecast? day;
  final TempUnit unit;
  final Random _random;

  // ------------------------------------------------------------- Valeurs
  double get feels => hour.apparentTemperature ?? hour.temperature;

  /// Position du soleil entre son lever (0) et son coucher (1), null la nuit.
  double? get sunProgress {
    final rise = day?.sunrise, set = day?.sunset;
    if (rise == null || set == null || !set.isAfter(rise)) return null;
    final t = hour.time.add(const Duration(minutes: 30)); // milieu de l'heure
    if (t.isBefore(rise) || t.isAfter(set)) return null;
    return t.difference(rise).inSeconds / set.difference(rise).inSeconds;
  }

  bool has(DetailKind kind) => switch (kind) {
        DetailKind.feels => true,
        DetailKind.humidity => hour.humidity != null,
        DetailKind.wind => hour.windSpeed != null,
        DetailKind.pressure => hour.pressure != null,
        DetailKind.sun => day?.sunrise != null && day?.sunset != null,
        DetailKind.uv => hour.uvIndex != null,
        DetailKind.visibility => hour.visibility != null,
        DetailKind.air => hour.airQuality != null,
        DetailKind.rain => true,
        DetailKind.clouds => hour.cloudCover != null,
      };

  // --------------------------------------------------------- Commentaires
  static String windLabel(double kmh) => kmh < 2
      ? 'Pas un souffle'
      : kmh < 12
          ? 'Petite brise'
          : kmh < 29
              ? 'Brise'
              : kmh < 50
                  ? 'Vent fort'
                  : kmh < 75
                      ? 'Grand vent'
                      : 'Tempête';

  static const _dirs = ['nord', 'nord-est', 'est', 'sud-est', 'sud', 'sud-ouest', 'ouest', 'nord-ouest'];
  static const _dirShort = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  static int _sector(int deg) => ((deg % 360 + 22.5) ~/ 45) % 8;

  /// D'où vient le vent : « nord-est ».
  static String direction(int deg) => _dirs[_sector(deg)];
  static String directionShort(int deg) => _dirShort[_sector(deg)];

  /// « du nord », « de l'est », « du sud-ouest ».
  static String fromDirection(int deg) {
    final d = direction(deg);
    return d == 'est' || d == 'ouest' ? "de l'$d" : 'du $d';
  }

  static String humidityLabel(int h) => h < 30
      ? 'Air sec'
      : h < 60
          ? 'Confortable'
          : h < 85
              ? 'Humide'
              : 'Très humide';

  static String pressureLabel(double hpa) => hpa < 1000
      ? 'Basse'
      : hpa < 1010
          ? 'Plutôt basse'
          : hpa < 1020
              ? 'Normale'
              : 'Haute';

  static String uvLabel(double uv) => uv < 3
      ? 'Faible'
      : uv < 6
          ? 'Modéré'
          : uv < 8
              ? 'Élevé'
              : uv < 11
                  ? 'Très élevé'
                  : 'Extrême';

  static String visibilityLabel(double m) => m < 1000
      ? 'Brouillard'
      : m < 4000
          ? 'Brume'
          : m < 10000
              ? 'Moyenne'
              : m < 20000
                  ? 'Bonne'
                  : 'Excellente';

  /// Indice européen : 0 à 20 très bon, puis par paliers de 20.
  static String airLabel(int aqi) => aqi < 20
      ? 'Très bon'
      : aqi < 40
          ? 'Bon'
          : aqi < 60
              ? 'Moyen'
              : aqi < 80
                  ? 'Médiocre'
                  : aqi < 100
                      ? 'Mauvais'
                      : 'Très mauvais';

  static String cloudLabel(int cc) => cc < 15
      ? 'Ciel bleu'
      : cc < 40
          ? 'Quelques nuages'
          : cc < 75
              ? 'Nuageux'
              : 'Tout gris';

  String get feelsLabel {
    final d = feels - hour.temperature;
    if (d.abs() < 1.5) return 'Comme le thermomètre';
    return d < 0 ? 'Plus frais' : 'Plus chaud';
  }

  // ------------------------------------------------------------ Formats
  static String visibilityText(double m) {
    if (m >= 10000) return '${(m / 1000).round()} km';
    if (m >= 1000) return '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
    return '${(m / 50).round() * 50} m';
  }

  static String clock(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  /// « 9 h 10 » de jour.
  static String duration(double seconds) {
    final m = (seconds / 60).round();
    return '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')}';
  }

  static String mm(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')} mm';

  // ------------------------------------------------- Explications de Toboo
  String _one(List<String> options) => options[_random.nextInt(options.length)];

  static String _spokenClock(DateTime t) => t.minute == 0 ? '${t.hour} heures' : '${t.hour} heures ${t.minute}';

  static String _spokenDuration(double seconds) {
    final m = (seconds / 60).round();
    final h = m ~/ 60, min = m % 60;
    return min == 0 ? '$h heures' : '$h heures et $min minutes';
  }

  String explain(DetailKind kind) {
    switch (kind) {
      case DetailKind.feels:
        final t = Units.spoken(hour.temperature, unit), f = Units.spoken(feels, unit);
        final d = feels - hour.temperature;
        if (d.abs() < 1.5) {
          return "Le ressenti, c'est la température que sent ton corps. Là, c'est pareil que le thermomètre : $t !";
        }
        return d < 0
            ? 'Le thermomètre dit $t, mais avec le vent, ton corps aura l\'impression qu\'il fait $f. Couvre-toi bien !'
            : 'Le thermomètre dit $t, mais avec l\'air humide, on aura l\'impression qu\'il fait $f. Ça colle un peu !';
      case DetailKind.humidity:
        final h = hour.humidity ?? 0;
        final comment = h < 30
            ? "l'air est tout sec, pense à boire de l'eau"
            : h < 60
                ? "c'est parfait, ni trop sec ni trop mouillé"
                : h < 85
                    ? "l'air est un peu mouillé"
                    : "l'air est trempé, comme dans la salle de bain après la douche";
        return _one([
          "L'humidité, c'est l'eau invisible cachée dans l'air. Là, il y en a $h pour cent : $comment !",
          'Humidité : $h pour cent. Autrement dit, $comment !',
        ]);
      case DetailKind.wind:
        final s = (hour.windSpeed ?? 0).round();
        final dir = hour.windDirection;
        final from = dir == null || s < 2 ? '' : ' et il vient $_wordFrom';
        final comment = switch (windLabel(hour.windSpeed ?? 0)) {
          'Pas un souffle' => 'Les feuilles ne bougent même pas !',
          'Petite brise' => 'Juste de quoi faire danser les feuilles.',
          'Brise' => 'Parfait pour faire voler un cerf-volant !',
          'Vent fort' => 'Tiens bien ta casquette !',
          'Grand vent' => "Ça souffle très fort, reste bien à l'abri !",
          _ => "C'est la tempête, on reste à la maison !",
        };
        final gust = hour.windGusts;
        final gusts = gust != null && gust > (hour.windSpeed ?? 0) + 15
            ? ' Avec des rafales jusqu\'à ${gust.round()} kilomètres heure !'
            : '';
        return 'Le vent souffle à $s kilomètres heure$from. $comment$gusts';
      case DetailKind.pressure:
        final p = (hour.pressure ?? 1013).round();
        final comment = p >= 1020
            ? 'Quand elle est haute comme ça, le beau temps aime rester !'
            : p >= 1010
                ? "C'est une pression normale, rien de spécial."
                : 'Quand elle baisse, les nuages et la pluie arrivent souvent.';
        return "La pression, c'est le poids de l'air au-dessus de nous. Là, elle est de $p hectopascals. $comment";
      case DetailKind.sun:
        final rise = day?.sunrise, set = day?.sunset;
        if (rise == null || set == null) return "Je n'ai pas les horaires du soleil pour ce jour-là.";
        final light = day?.daylightSeconds ?? set.difference(rise).inSeconds.toDouble();
        return _one([
          'Le soleil se lève à ${_spokenClock(rise)} et se couche à ${_spokenClock(set)}. '
              'Ça fait ${_spokenDuration(light)} de jour pour jouer dehors !',
          'Debout, soleil ! Il se lève à ${_spokenClock(rise)}, et il va se coucher à ${_spokenClock(set)}.',
        ]);
      case DetailKind.uv:
        final uv = hour.uvIndex ?? 0;
        if (uv < 0.5 && !hour.isDay) {
          return "La nuit, le soleil dort, donc il n'y a pas de rayons UV du tout !";
        }
        final advice = uv < 3
            ? 'Pas besoin de crème solaire.'
            : uv < 6
                ? 'Mets de la crème solaire et une casquette !'
                : uv < 8
                    ? 'Crème solaire, casquette et lunettes de soleil !'
                    : "Le soleil tape très fort, reste à l'ombre !";
        return "L'indice UV mesure la force des rayons du soleil. Là, il est à ${uv.round()}, "
            "c'est ${uvLabel(uv).toLowerCase()}. $advice";
      case DetailKind.visibility:
        final m = hour.visibility ?? 0;
        final far = visibilityText(m).replaceAll(' km', ' kilomètres').replaceAll(' m', ' mètres');
        final comment = switch (visibilityLabel(m)) {
          'Excellente' => 'On peut voir les montagnes au loin !',
          'Bonne' => "On voit loin, c'est bien clair.",
          'Moyenne' => 'Un peu de brume au loin.',
          'Brume' => "Il y a de la brume, on ne voit pas très loin.",
          _ => 'Brouillard ! On ne voit presque rien, reste bien près des grands.',
        };
        return 'On voit jusqu\'à $far. $comment';
      case DetailKind.air:
        final aqi = hour.airQuality;
        if (aqi == null) return "Je n'ai pas de nouvelles de l'air pour cette heure-là.";
        final comment = aqi < 40
            ? "Respire à fond, l'air est tout propre !"
            : aqi < 60
                ? 'Ça va, tu peux jouer dehors.'
                : aqi < 80
                    ? "Évite de trop courir dehors aujourd'hui."
                    : "L'air est pollué, mieux vaut jouer à l'intérieur.";
        return "La qualité de l'air est ${airLabel(aqi).toLowerCase()}. $comment";
      case DetailKind.rain:
        final p = hour.precipitationProbability ?? 0;
        final comment = p < 20
            ? 'Pas besoin de parapluie !'
            : p < 50
                ? 'Garde un parapluie pas loin.'
                : 'Prends ton parapluie et tes bottes !';
        final amount = hour.precipitation ?? 0;
        final drops = amount >= 0.1
            ? ' Il devrait tomber ${amount.toStringAsFixed(1).replaceAll('.', ',')} millimètre${amount >= 2 ? 's' : ''} d\'eau.'
            : '';
        return 'Il y a $p pour cent de risque de pluie. $comment$drops';
      case DetailKind.clouds:
        final c = hour.cloudCover ?? 0;
        final comment = switch (cloudLabel(c)) {
          'Ciel bleu' => 'Le ciel est tout bleu !',
          'Quelques nuages' => 'Quelques nuages se promènent.',
          'Nuageux' => 'Les nuages cachent souvent le soleil.',
          _ => 'Le ciel est tout gris, comme une grosse couverture.',
        };
        return 'Les nuages couvrent $c pour cent du ciel. $comment';
    }
  }

  String get _wordFrom => fromDirection(hour.windDirection ?? 0);
}

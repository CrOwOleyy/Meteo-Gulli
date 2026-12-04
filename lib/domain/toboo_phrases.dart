import 'dart:math';

import '../core/constants.dart';
import '../core/french_dates.dart';
import '../data/failures.dart';
import '../data/models/settings.dart';
import '../data/models/weather.dart';
import 'phrases/cloudy_lines.dart';
import 'phrases/cold_lines.dart';
import 'phrases/country_lines.dart';
import 'phrases/night_lines.dart';
import 'phrases/rain_lines.dart';
import 'phrases/snow_lines.dart';
import 'phrases/storm_lines.dart';
import 'phrases/sunny_lines.dart';
import 'units.dart';
import 'weather_mapping.dart';

/// Tirage au sort sans remise : une réplique ne revient qu'une fois toutes
/// les autres utilisées, et jamais deux fois de suite.
class _Bag {
  _Bag(this._random);

  final Random _random;
  final List<int> _queue = [];
  int _length = -1;
  int? _last;

  int next(int length) {
    if (length != _length) {
      _queue.clear();
      _length = length;
    }
    if (_queue.isEmpty) {
      _queue.addAll(List.generate(length, (i) => i)..shuffle(_random));
      if (length > 1 && _queue.last == _last) {
        final first = _queue.first;
        _queue[0] = _queue.last;
        _queue[_queue.length - 1] = first;
      }
    }
    return _last = _queue.removeLast();
  }
}

/// Les répliques de Toboo : courtes, rigolotes, au tutoiement.
/// Réserves de 70 répliques par type de temps (dossier phrases/), répliques
/// propres à chaque pays, bonjour selon le moment de la journée.
class TobooPhrases {
  TobooPhrases({Random? random}) : _random = random ?? Random();

  final Random _random;
  final Map<String, _Bag> _bags = {};

  String _pick(String key, List<String> options) =>
      options[(_bags[key] ??= _Bag(_random)).next(options.length)];

  bool _chance(double p) => _random.nextDouble() < p;

  /// Chaque morceau commence par une majuscule (« Moins 2 degrés… »).
  String _sentences(List<String> parts) => parts.map(FrenchDates.capitalize).join(' ');

  // ------------------------------------------------------------ Réserves
  /// La réserve de répliques qui colle au temps et à la température.
  (String, List<String>) _pool(WeatherLook look, double celsius) {
    final cold = celsius <= AppConstants.shiverThreshold;
    return switch (look.kind) {
      WeatherKind.sunny || WeatherKind.cloudy when cold => ('cold', coldLines),
      WeatherKind.sunny => ('sunny', sunnyLines),
      WeatherKind.cloudy => ('cloudy', cloudyLines),
      WeatherKind.rain => ('rain', rainLines),
      WeatherKind.snow => ('snow', snowLines),
      WeatherKind.storm => ('storm', stormLines),
      WeatherKind.night => ('night', nightLines),
    };
  }

  String _weatherLine(WeatherLook look, double celsius) {
    if (look.isFog && celsius > AppConstants.shiverThreshold) return _pick('fog', _fogLines);
    final (key, lines) = _pool(look, celsius);
    return _pick('pool-$key', lines);
  }

  static const _fogLines = [
    'Quel brouillard ! On dirait que le ciel a mangé de la barbe à papa.',
    'Brouillard partout ! Même moi, je ne vois plus le bout de ma queue.',
    "Le ciel a posé un grand voile blanc, ouvre bien les yeux en traversant la rue avec un grand !",
    "C'est tout flou dehors, comme quand on a de la buée sur les lunettes !",
    'Les nuages sont descendus se promener par terre, ça s\'appelle le brouillard !',
  ];

  // -------------------------------------------------------------- Bonjour
  /// Bonjour du début, selon l'heure qu'il est chez l'enfant.
  String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    final (key, lines) = switch (h) {
      >= 5 && < 11 => ('g-morning', _morning),
      >= 11 && < 14 => ('g-noon', _noon),
      >= 14 && < 18 => ('g-afternoon', _afternoon),
      >= 18 && < 22 => ('g-evening', _evening),
      _ => ('g-night', _lateNight),
    };
    return _chance(0.3) ? _pick('g-any', _anytime) : _pick(key, lines);
  }

  static const _anytime = [
    "Coucou les amis ! C'est moi, Toboo, ton singe météo !",
    'Bonjour bonjour ! Toboo est dans la place !',
    'Hé, coucou ! Ici Toboo, le singe qui a toujours la tête dans les nuages !',
    "Youhou ! C'est Toboo ! J'ai mangé ma banane, je suis prêt pour la météo !",
    "Salut l'équipe ! Toboo descend de son arbre pour la météo !",
  ];
  static const _morning = [
    "Bonjour les petits singes ! Bien dormi ? C'est Toboo !",
    'Debout là-dedans ! Toboo est déjà réveillé et il a regardé le ciel pour toi !',
    'Bonjour ! Un petit déjeuner, un grand sourire, et voici la météo de Toboo !',
    "Coucou ! Les oiseaux chantent, c'est l'heure de la météo du matin !",
    'Bonjour la compagnie ! Toboo a ouvert les volets pour regarder le ciel !',
  ];
  static const _noon = [
    "Coucou ! C'est presque l'heure du déjeuner, mais d'abord, la météo !",
    "Bonjour ! Toboo fait une pause banane pour te donner la météo !",
    "Salut ! Le soleil est tout en haut du ciel, c'est l'heure de la météo !",
  ];
  static const _afternoon = [
    "Coucou ! C'est l'heure du goûter et de la météo de Toboo !",
    'Bonjour ! Toboo a fini sa sieste dans son hamac, place à la météo !',
    "Salut les copains ! Un petit tour dans le ciel de l'après-midi ?",
  ];
  static const _evening = [
    "Bonsoir les petits singes ! C'est Toboo pour la météo du soir !",
    'Bonsoir ! Avant le pyjama, un petit coup d\'œil au ciel avec Toboo !',
    'Coucou ! Le soleil se prépare à aller dormir, voici la météo !',
  ];
  static const _lateNight = [
    "Chut, c'est Toboo, tout doucement ! Voici la météo de la nuit.",
    'Bonsoir ! Les étoiles sont réveillées, et Toboo aussi !',
  ];

  // ------------------------------------------------------- Météo du jour
  String present(
    WeatherReport report,
    WeatherLook look,
    TempUnit unit, {
    bool offline = false,
    bool greet = false,
    DateTime? now,
  }) {
    final c = report.current;
    final code = report.city.countryCode;
    final country = code == null ? null : countryLines[code];
    final foreign = code != null && code != 'FR';
    final parts = <String>[
      if (greet) greeting(now),
      if (offline)
        _pick('offline', [
          "Pas d'Internet ! Je te montre la météo que j'ai gardée dans ma poche, celle de ${FrenchDates.time(report.fetchedAt)}.",
          'Oups, plus de réseau ! Voici la dernière météo que j\'ai attrapée, à ${FrenchDates.time(report.fetchedAt)}.',
        ]),
      if (foreign && country != null && country.greetings.isNotEmpty && _chance(0.5))
        _pick('hello-$code', country.greetings),
      _intro(report, foreign ? country : null),
      _weatherLine(look, c.temperature),
      _temperature(c.temperature, unit),
      if (c.windSpeed >= 40)
        _pick('wind', const [
          'Et attention, le vent souffle fort, tiens bien ta casquette !',
          'Ça souffle tellement que mes oreilles font des hélices !',
          'Le vent fait la course avec les nuages, accroche-toi bien !',
        ]),
      if ((report.rainChanceToday ?? 0) >= 60 &&
          (look.kind == WeatherKind.sunny || look.kind == WeatherKind.cloudy))
        'Garde quand même un parapluie pas loin, la pluie pourrait passer par là !',
      ?_extra(report, country, foreign, now ?? DateTime.now()),
      if (_chance(0.35))
        look.kind == WeatherKind.night
            ? _pick('byeNight', const ['Bonne nuit les amis !', 'À demain les copains !', 'Fais de beaux rêves !'])
            : _pick('bye', const [
                'Bonne journée les amis !',
                "C'était Toboo, à plus tard !",
                'Allez, salut les copains !',
                'Toboo retourne dans son arbre, à bientôt !',
              ]),
    ];
    return _sentences(parts);
  }

  String _intro(WeatherReport report, CountryLines? country) {
    final city = report.city;
    // La recherche peut renvoyer le pays lui-même (« Japon ») : on dit « au Japon ».
    final isCountry = city.country != null && city.name.toLowerCase() == city.country!.toLowerCase();
    final String place;
    if (city.isCurrentLocation && city.name == 'Ma position') {
      place = 'chez toi';
    } else if (isCountry) {
      place = country?.inCountry ?? 'en ${city.name}';
    } else if (country != null) {
      place = 'à ${city.name}, ${country.inCountry}';
    } else {
      place = 'à ${city.name}';
    }
    return _pick('intro', [
      'Voici la météo $place !',
      'Allez hop, on regarde le ciel $place !',
      'Et maintenant, la météo $place !',
      'Toboo en direct $place !',
      'On file voir le temps $place !',
    ]);
  }

  /// Un petit plus : anecdote du pays, saisons inversées, tropiques.
  String? _extra(WeatherReport report, CountryLines? country, bool foreign, DateTime now) {
    final code = report.city.countryCode;
    if (country != null && country.facts.isNotEmpty && _chance(foreign ? 0.6 : 0.15)) {
      return _pick('fact-$code', country.facts);
    }
    final lat = report.city.latitude;
    if (lat < -15 && foreign) {
      if (const [12, 1, 2].contains(now.month)) {
        return _pick('south-summer', const [
          "Là-bas, c'est l'été en ce moment ! Les saisons sont à l'envers de l'autre côté de la Terre.",
          "Tu le savais ? Là-bas, Noël se fête souvent en été, au soleil !",
        ]);
      }
      if (const [6, 7, 8].contains(now.month)) {
        return _pick('south-winter', const [
          "Là-bas, c'est l'hiver en ce moment, alors que chez nous c'est l'été. Rigolo, non ?",
          "De l'autre côté de la Terre, les saisons sont à l'envers : là-bas, c'est l'hiver !",
        ]);
      }
    }
    if (lat.abs() < 15 && foreign && _chance(0.4)) {
      return _pick('tropics', const [
        "Là-bas, près de l'équateur, il fait doux presque toute l'année !",
        "Près de l'équateur, il n'y a pas vraiment d'hiver, mais une saison des pluies !",
      ]);
    }
    return null;
  }

  String _temperature(double celsius, TempUnit unit) {
    final t = Units.spoken(celsius, unit);
    if (celsius <= 0) {
      return _pick('t0', [
        'Il fait $t. Brrr, même mes poils grelottent !',
        '$t seulement ! Mes doigts de pied sont des glaçons !',
        'Il fait $t, le froid pique le bout du nez !',
        "Ouh là, $t ! C'est le moment de sortir le gros manteau !",
        '$t au thermomètre, même les pingouins mettraient une écharpe !',
        'Il fait $t, pense à tes gants pour garder tes doigts au chaud !',
      ]);
    }
    if (celsius <= 5) {
      return _pick('t5', [
        "Il fait $t, c'est frisquet !",
        'Seulement $t, on se croirait au pôle Nord !',
        'Il fait $t, bonnet et écharpe obligatoires !',
        '$t au thermomètre, mets un manteau bien chaud !',
        'Il fait $t, ton souffle va faire des petits nuages !',
        "$t seulement, c'est le temps idéal pour un chocolat chaud !",
      ]);
    }
    if (celsius <= 14) {
      return _pick('t14', [
        'Il fait $t, un peu frais.',
        'Le thermomètre affiche $t.',
        'Il fait $t, pense à ta petite veste !',
        '$t, un pull et tu seras parfait !',
        'Il fait $t, ni chaud ni glacé, juste un peu frais.',
        '$t au thermomètre, garde un gilet pas loin.',
      ]);
    }
    if (celsius <= 24) {
      return _pick('t24', [
        'Il fait $t, tout doux !',
        '$t : ni trop chaud, ni trop froid, parfait !',
        'Il fait $t, une température de rêve pour jouer dehors !',
        '$t au thermomètre, la douceur est au rendez-vous !',
        'Il fait $t, idéal pour une balade !',
        '$t, une petite veste légère suffira.',
      ]);
    }
    if (celsius <= 30) {
      return _pick('t30', [
        'Il fait $t, ça chauffe !',
        '$t au thermomètre, ça commence à chauffer !',
        'Il fait $t, pense à bien boire de l\'eau !',
        '$t, le temps parfait pour un short et une casquette !',
        'Il fait $t, reste un peu à l\'ombre de temps en temps.',
        "$t, c'est presque l'été dans la jungle !",
      ]);
    }
    return _pick('t99', [
      "Ouh là là, $t ! C'est la canicule !",
      '$t ! Même le soleil a besoin d\'un ventilateur !',
      'Il fait $t, bois beaucoup d\'eau et reste au frais !',
      '$t, ça brûle ! Évite de courir aux heures les plus chaudes.',
      "Il fait $t, c'est le moment des jeux d'eau et de l'ombre !",
    ]);
  }

  // --------------------------------------------------- Prévision d'un jour
  String announceDay(WeatherReport report, int index, WeatherLook look, TempUnit unit) {
    final day = report.days[index];
    final when = FrenchDates.relativeDay(day.date, report.current.time);
    final label = look.label.toLowerCase();
    final min = Units.spoken(day.tempMin, unit);
    final max = Units.spoken(day.tempMax, unit);
    final head = _pick('day', [
      '${FrenchDates.capitalize(when)}, $label, avec $min le matin et $max l\'après-midi.',
      'Pour $when, Toboo annonce : $label ! Entre $min et $max.',
      '${FrenchDates.capitalize(when)} ? ${FrenchDates.capitalize(label)}, et jusqu\'à $max.',
      'Regardons $when : $label, de $min à $max !',
    ]);
    final rain = day.precipitationProbability;
    return _sentences([
      head,
      if (rain != null && rain >= 50 && look.kind != WeatherKind.rain && look.kind != WeatherKind.storm)
        'Risque de pluie : $rain pour cent.',
      _weatherLine(look, day.tempMean),
    ]);
  }

  // -------------------------------------------------------- Heure par heure
  /// « à midi », « à minuit », « à 1 heure », « à 15 heures »
  static String spokenHour(int h) => switch (h) {
        0 => 'à minuit',
        12 => 'à midi',
        1 => 'à 1 heure',
        _ => 'à $h heures',
      };

  String announceHour(WeatherReport report, HourlyForecast hour, WeatherLook look, TempUnit unit) {
    final today = report.current.time;
    final sameDay = hour.time.year == today.year && hour.time.month == today.month && hour.time.day == today.day;
    final at = spokenHour(hour.time.hour);
    final when = sameDay ? at : '${FrenchDates.relativeDay(hour.time, today)} $at';
    final label = look.label.toLowerCase();
    final t = Units.spoken(hour.temperature, unit);
    final head = _pick('hour', [
      '${FrenchDates.capitalize(when)}, $label et $t !',
      '${FrenchDates.capitalize(when)}, Toboo prévoit $label avec $t.',
      'Et ${when.replaceFirst('à ', 'vers ')} ? ${FrenchDates.capitalize(label)}, $t !',
      '${FrenchDates.capitalize(when)}, le ciel sera comme ça : $label, $t.',
    ]);
    final rain = hour.precipitationProbability ?? 0;
    return _sentences([
      head,
      if (rain >= 50 && look.kind != WeatherKind.rain && look.kind != WeatherKind.storm)
        'Risque de pluie : $rain pour cent.',
      // Les répliques de nuit parlent de « ce soir » : seulement pour aujourd'hui.
      if (_chance(0.5) && (look.kind != WeatherKind.night || sameDay)) _weatherLine(look, hour.temperature),
    ]);
  }

  // ------------------------------------------------------ Carte de France
  /// Annonce éclair quand on touche une ville sur la carte.
  String cityFlash(String city, WeatherLook look, double celsius, TempUnit unit) {
    final label = look.label.toLowerCase();
    final t = Units.spoken(celsius, unit);
    final head = _pick('flash', [
      'À $city, $label et $t !',
      'Direction $city : $label, $t au thermomètre !',
      'Zoom sur $city : $label avec $t !',
      'Et à $city ? ${FrenchDates.capitalize(label)}, $t !',
    ]);
    return _sentences([head, if (_chance(0.5)) _weatherLine(look, celsius)]);
  }

  /// Quand on ouvre la carte : celle de France, ou celle du pays de la ville
  /// choisie ([inCountry] : « en Algérie », « au Japon », null si inconnu).
  String mapIntro({bool france = true, String? inCountry}) {
    if (france) {
      return _pick('map', const [
        'Et maintenant, la carte de France ! Touche une ville pour que je te dise le temps.',
        'Voici la carte ! Choisis une ville, je te raconte la météo là-bas.',
        'Hop, la carte de France ! Quelle ville veux-tu visiter ?',
      ]);
    }
    if (inCountry == null) {
      return _pick('map-x', const [
        'Voici la carte du pays ! Touche une ville pour que je te dise le temps.',
        'Hop, la carte ! Choisis une ville, je te raconte la météo là-bas.',
      ]);
    }
    return _pick('map-c', [
      "Et maintenant, la carte ! On s'envole $inCountry : touche une ville pour que je te dise le temps.",
      'Hop, direction $inCountry ! Choisis une ville sur la carte, je te raconte la météo là-bas.',
      'Voici la carte ! Quelle ville veux-tu visiter $inCountry ?',
    ]);
  }

  // ------------------------------------------------------------- Erreurs
  String failure(AppFailure f, {bool hasCache = false}) => switch (f.kind) {
        FailureKind.noNetwork => hasCache
            ? "Pas d'Internet ! Je te montre la dernière météo que j'ai gardée dans ma poche."
            : _pick('e-net', const [
                "Oh oh ! Je n'arrive pas à attraper Internet avec ma queue. Vérifie ta connexion !",
                'Pas de réseau ! Mes antennes à bananes ne captent rien. Réessaie tout à l\'heure !',
              ]),
        FailureKind.permissionDenied =>
          'Je ne sais pas où tu es ! Autorise la position, ou cherche ta ville avec la loupe.',
        FailureKind.permissionDeniedForever =>
          'La position est bloquée. Tu peux l\'ouvrir dans les réglages du téléphone, ou chercher ta ville avec la loupe !',
        FailureKind.locationDisabled =>
          'Ton GPS fait la sieste ! Allume la localisation, ou cherche ta ville avec la loupe.',
        FailureKind.cityNotFound => searchNotFound(f.detail ?? ''),
        FailureKind.needCity => 'Dis-moi où tu habites ! Touche la loupe pour chercher ta ville.',
        FailureKind.server => 'Le serveur météo fait une pause banane. Réessaie dans un petit moment !',
        FailureKind.unknown => "Oups, j'ai glissé sur une peau de banane ! Réessaie.",
      };

  String searchNotFound(String query) => _pick('e-city', [
        'Hmm, « $query » ? Je ne connais pas cette ville. Essaie une autre orthographe !',
        'J\'ai cherché « $query » partout, même sous les bananiers ! Essaie un autre nom.',
      ]);

  String voiceTest() => _pick('voice', const [
        "Coucou, c'est moi Toboo ! Tu m'entends bien ?",
        "Youhou ! C'est Toboo ! Elle te plaît, ma voix ?",
        'Un, deux, un, deux, ici Toboo, le singe météo !',
      ]);
}

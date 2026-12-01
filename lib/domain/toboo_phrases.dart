import 'dart:math';

import '../core/french_dates.dart';
import '../data/failures.dart';
import '../data/models/settings.dart';
import '../data/models/weather.dart';
import 'units.dart';
import 'weather_mapping.dart';

/// Les répliques de Toboo : courtes, rigolotes, au tutoiement.
/// Plusieurs variantes par cas, jamais deux fois la même d'affilée.
class TobooPhrases {
  TobooPhrases({Random? random}) : _random = random ?? Random();

  final Random _random;
  final Map<String, int> _last = {};

  String _pick(String key, List<String> options) {
    if (options.length == 1) return options.first;
    var i = _random.nextInt(options.length);
    if (i == _last[key]) i = (i + 1 + _random.nextInt(options.length - 1)) % options.length;
    _last[key] = i;
    return options[i];
  }

  // ---------------------------------------------------------------- Accueil
  String greeting() => _pick('greet', const [
        "Coucou les amis ! C'est moi, Toboo, ton singe météo ! On regarde le temps qu'il fait ?",
        "Bonjour bonjour ! Toboo est dans la place ! Attache ta ceinture, voici la météo !",
        "Hé, coucou ! Ici Toboo, le singe qui a toujours la tête dans les nuages !",
        "Youhou ! C'est Toboo ! J'ai mangé ma banane, je suis prêt pour la météo !",
      ]);

  // ------------------------------------------------------- Météo du jour
  String present(WeatherReport report, WeatherLook look, TempUnit unit, {bool offline = false}) {
    final c = report.current;
    final place = _place(report);
    final parts = <String>[
      if (offline)
        _pick('offline', [
          "Pas d'Internet ! Je te montre la météo que j'ai gardée dans ma poche, celle de ${FrenchDates.time(report.fetchedAt)}.",
          "Oups, plus de réseau ! Voici la dernière météo que j'ai attrapée, à ${FrenchDates.time(report.fetchedAt)}.",
        ]),
      _pick('intro', [
        'Voici la météo $place !',
        'Allez hop, on regarde le ciel $place !',
        'Et maintenant, la météo $place !',
        'Toboo en direct $place !',
      ]),
      _condition(look),
      _temperature(c.temperature, unit),
      _advice(look, c.temperature),
      if (c.windSpeed >= 40)
        _pick('wind', const [
          'Et attention, le vent souffle fort, tiens bien ta casquette !',
          'Ça souffle tellement que mes oreilles font des hélices !',
        ]),
      if ((report.rainChanceToday ?? 0) >= 60 &&
          (look.kind == WeatherKind.sunny || look.kind == WeatherKind.cloudy))
        'Garde quand même un parapluie pas loin, la pluie pourrait passer par là !',
      if (_random.nextBool())
        look.kind == WeatherKind.night
            ? _pick('byeNight', const ['Bonne nuit les amis !', 'À demain les copains !'])
            : _pick('bye', const ['Bonne journée les amis !', 'C\'était Toboo, à plus tard !', 'Allez, salut les copains !']),
    ];
    return _sentences(parts);
  }

  /// Chaque morceau commence par une majuscule (« Moins 2 degrés… »).
  String _sentences(List<String> parts) => parts.map(FrenchDates.capitalize).join(' ');

  String _place(WeatherReport report) {
    final city = report.city;
    if (city.isCurrentLocation && city.name == 'Ma position') return 'chez toi';
    return 'à ${city.name}';
  }

  String _condition(WeatherLook look) {
    if (look.isFog) {
      return _pick('fog', const [
        'Quel brouillard ! On dirait que le ciel a mangé de la barbe à papa.',
        'Brouillard partout ! Même moi, je ne vois plus le bout de ma queue.',
      ]);
    }
    return switch (look.kind) {
      WeatherKind.sunny => _pick('c-sun', const [
          "Grand soleil aujourd'hui !",
          'Le soleil brille de tout son cœur !',
          "Ciel bleu et soleil : c'est la fête !",
        ]),
      WeatherKind.cloudy => _pick('c-cloud', const [
          'Le ciel a mis sa grosse couette de nuages.',
          'Des nuages, des nuages, encore des nuages !',
          'Le soleil joue à cache-cache derrière les nuages.',
        ]),
      WeatherKind.rain => _pick('c-rain', const [
          'Ça mouille, ça mouille !',
          'Il pleut des gouttes grosses comme des bananes !',
          'Les nuages ont ouvert le robinet !',
        ]),
      WeatherKind.snow => _pick('c-snow', const [
          'Il neige ! Tout devient blanc comme de la crème chantilly !',
          "Des flocons partout, c'est magique !",
          'Youpi, la neige est arrivée !',
        ]),
      WeatherKind.storm => _pick('c-storm', const [
          "Boum badaboum, c'est l'orage !",
          "Attention, l'orage gronde très fort !",
          'Les nuages font du tambour, il y a de l\'orage !',
        ]),
      WeatherKind.night => _pick('c-night', const [
          'Il fait nuit, les étoiles sont de sortie !',
          'La lune est levée, elle brille comme une grosse banane !',
        ]),
    };
  }

  String _temperature(double celsius, TempUnit unit) {
    final t = Units.spoken(celsius, unit);
    if (celsius <= 0) {
      return _pick('t0', ['Il fait $t. Brrr, même mes poils grelottent !', '$t seulement ! Mes doigts de pied sont des glaçons !']);
    }
    if (celsius <= 5) {
      return _pick('t5', ["Il fait $t, c'est frisquet !", 'Seulement $t, on se croirait au pôle Nord !']);
    }
    if (celsius <= 14) {
      return _pick('t14', ['Il fait $t, un peu frais.', 'Le thermomètre affiche $t.']);
    }
    if (celsius <= 24) {
      return _pick('t24', ['Il fait $t, tout doux !', '$t : ni trop chaud, ni trop froid, parfait !']);
    }
    if (celsius <= 30) {
      return _pick('t30', ['Il fait $t, ça chauffe !', '$t au thermomètre, ça commence à chauffer !']);
    }
    return _pick('t99', ["Ouh là là, $t ! C'est la canicule !", '$t ! Même le soleil a besoin d\'un ventilateur !']);
  }

  String _advice(WeatherLook look, double celsius) {
    final cold = celsius <= 5;
    switch (look.kind) {
      case WeatherKind.rain:
        return _pick('a-rain', const [
          "N'oublie surtout pas ton parapluie !",
          'Bottes de pluie et parapluie, et on saute dans les flaques !',
          'Prends ton parapluie, sinon tu vas être trempé comme une soupe !',
        ]);
      case WeatherKind.storm:
        return _pick('a-storm', const [
          "Aujourd'hui, on reste bien au chaud à la maison !",
          'Reste à l\'abri avec un bon livre et un chocolat chaud !',
        ]);
      case WeatherKind.snow:
        return _pick('a-snow', const [
          'Mets ton bonnet, ton écharpe et tes gants, et fais un beau bonhomme de neige !',
          'Bonnet et écharpe obligatoires, sinon tu vas te transformer en glaçon !',
        ]);
      case WeatherKind.night:
        return cold
            ? 'Il fait froid cette nuit, garde ton pyjama tout chaud et ta couverture !'
            : _pick('a-night', const [
                'Regarde par la fenêtre, tu verras peut-être une étoile filante !',
                "C'est bientôt l'heure du dodo, fais de beaux rêves !",
              ]);
      case WeatherKind.sunny:
        if (cold) return _coldAdvice();
        if (celsius > 30) return 'Bois beaucoup d\'eau et reste à l\'ombre aux heures chaudes !';
        return _pick('a-sun', const [
          'Sors tes lunettes de soleil et mets de la crème, même les singes prennent des coups de soleil !',
          'Casquette, lunettes et crème solaire, et hop, à l\'aventure !',
          "N'oublie pas ta crème solaire, sinon tu vas devenir rouge comme une tomate !",
        ]);
      case WeatherKind.cloudy:
        if (cold) return _coldAdvice();
        return _pick('a-cloud', const [
          'Prends un petit pull, on ne sait jamais !',
          'Pas de soleil, mais plein de jeux à inventer !',
        ]);
    }
  }

  String _coldAdvice() => _pick('a-cold', const [
        'Mets ton bonnet et ton écharpe, et cours vite au chaud !',
        'Bonnet, écharpe et gants : tu seras tout chaud comme moi !',
      ]);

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
      '${FrenchDates.capitalize(when)} ? $label, et jusqu\'à $max.',
    ]);
    final rain = day.precipitationProbability;
    return _sentences([
      head,
      if (rain != null && rain >= 50 && look.kind != WeatherKind.rain && look.kind != WeatherKind.storm)
        'Risque de pluie : $rain pour cent.',
      _advice(look, day.tempMean),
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
    return _sentences([head, if (_random.nextBool()) _advice(look, celsius)]);
  }

  /// Quand on ouvre la carte.
  String mapIntro() => _pick('map', const [
        'Et maintenant, la carte de France ! Touche une ville pour que je te dise le temps.',
        'Voici la carte ! Choisis une ville, je te raconte la météo là-bas.',
      ]);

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

  String voiceTest() => "Coucou, c'est moi Toboo ! Tu m'entends bien ?";
}

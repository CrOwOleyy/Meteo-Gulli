import '../core/constants.dart';

/// Les six ambiances que l'appli sait mettre en scène.
enum WeatherKind { sunny, cloudy, rain, snow, storm, night }

/// Icônes dessinées (voir ui/widgets/weather_icon.dart).
enum WeatherIconType { sun, sunCloud, cloud, fog, drizzle, rain, snow, storm, moon, moonCloud }

/// Décors animés en fond d'écran (voir ui/widgets/weather_backdrop.dart).
enum Decor { sun, clouds, rain, snow, storm, stars }

/// Tout ce qu'il faut pour afficher et jouer une météo.
class WeatherLook {
  const WeatherLook({
    required this.kind,
    required this.label,
    required this.icon,
    required this.decor,
    required this.clip,
    required this.isNight,
    required this.isFog,
  });

  final WeatherKind kind;

  /// Libellé court affiché sous la température (« Petite pluie »).
  final String label;
  final WeatherIconType icon;
  final Decor decor;

  /// Nom du clip d'animation du GLB joué après la parole.
  final String clip;
  final bool isNight;
  final bool isFog;
}

/// Correspondance unique : code météo WMO → type, libellé, icône, décor,
/// animation. Les phrases de Toboo se basent sur [WeatherLook.kind].
///
/// Vérification des six cas :
///   soleil  : code 0    → décor sun,    clip sun   (lunettes), phrase crème solaire
///   nuageux : code 3    → décor clouds, clip cloud (pensif),    phrase petit pull
///   pluie   : code 63   → décor rain,   clip rain  (parapluie), phrase parapluie
///   neige   : code 73   → décor snow,   clip cold  (grelotte),  phrase bonnet + bonnet 3D
///   orage   : code 95   → décor storm,  clip rain  (parapluie), phrase rester au chaud
///   nuit    : code 0 de nuit → décor stars, clip cloud (il regarde le ciel), phrase étoiles
///   froid sec (≤ 5 °C, ciel clair ou gris) → clip cold, bonnet 3D, phrase bonnet/écharpe
abstract final class WeatherMapping {
  static const Map<int, (WeatherKind, String, WeatherIconType)> _codes = {
    0: (WeatherKind.sunny, 'Grand soleil', WeatherIconType.sun),
    1: (WeatherKind.sunny, 'Plutôt ensoleillé', WeatherIconType.sunCloud),
    2: (WeatherKind.cloudy, 'Quelques nuages', WeatherIconType.sunCloud),
    3: (WeatherKind.cloudy, 'Ciel tout gris', WeatherIconType.cloud),
    45: (WeatherKind.cloudy, 'Brouillard', WeatherIconType.fog),
    48: (WeatherKind.cloudy, 'Brouillard givrant', WeatherIconType.fog),
    51: (WeatherKind.rain, 'Petite bruine', WeatherIconType.drizzle),
    53: (WeatherKind.rain, 'Bruine', WeatherIconType.drizzle),
    55: (WeatherKind.rain, 'Grosse bruine', WeatherIconType.drizzle),
    56: (WeatherKind.rain, 'Bruine verglaçante', WeatherIconType.drizzle),
    57: (WeatherKind.rain, 'Bruine verglaçante', WeatherIconType.drizzle),
    61: (WeatherKind.rain, 'Petite pluie', WeatherIconType.rain),
    63: (WeatherKind.rain, 'Pluie', WeatherIconType.rain),
    65: (WeatherKind.rain, 'Grosse pluie', WeatherIconType.rain),
    66: (WeatherKind.rain, 'Pluie verglaçante', WeatherIconType.rain),
    67: (WeatherKind.rain, 'Forte pluie verglaçante', WeatherIconType.rain),
    71: (WeatherKind.snow, 'Petite neige', WeatherIconType.snow),
    73: (WeatherKind.snow, 'Neige', WeatherIconType.snow),
    75: (WeatherKind.snow, 'Grosse neige', WeatherIconType.snow),
    77: (WeatherKind.snow, 'Grains de neige', WeatherIconType.snow),
    80: (WeatherKind.rain, 'Petites averses', WeatherIconType.rain),
    81: (WeatherKind.rain, 'Averses', WeatherIconType.rain),
    82: (WeatherKind.rain, 'Grosses averses', WeatherIconType.rain),
    85: (WeatherKind.snow, 'Averses de neige', WeatherIconType.snow),
    86: (WeatherKind.snow, 'Fortes averses de neige', WeatherIconType.snow),
    95: (WeatherKind.storm, 'Orage', WeatherIconType.storm),
    96: (WeatherKind.storm, 'Orage et grêle', WeatherIconType.storm),
    99: (WeatherKind.storm, 'Gros orage et grêle', WeatherIconType.storm),
  };

  static const Map<WeatherKind, (Decor, String)> _scene = {
    WeatherKind.sunny: (Decor.sun, 'sun'),
    WeatherKind.cloudy: (Decor.clouds, 'cloud'),
    WeatherKind.rain: (Decor.rain, 'rain'),
    WeatherKind.snow: (Decor.snow, 'cold'),
    WeatherKind.storm: (Decor.storm, 'rain'),
    WeatherKind.night: (Decor.stars, 'cloud'),
  };

  /// [isDay] faux transforme le ciel clair en nuit étoilée.
  /// [temperature] en °C : sous le seuil, Toboo grelotte.
  static WeatherLook of(int code, {bool isDay = true, double? temperature}) {
    var (kind, label, icon) = _codes[code] ?? (WeatherKind.cloudy, 'Temps variable', WeatherIconType.cloud);
    if (!isDay) {
      if (kind == WeatherKind.sunny) {
        kind = WeatherKind.night;
        label = code == 0 ? 'Nuit étoilée' : 'Nuit plutôt claire';
      }
      if (icon == WeatherIconType.sun) icon = WeatherIconType.moon;
      if (icon == WeatherIconType.sunCloud) icon = WeatherIconType.moonCloud;
    }
    var (decor, clip) = _scene[kind]!;
    final calm = kind == WeatherKind.sunny || kind == WeatherKind.cloudy || kind == WeatherKind.night;
    if (calm && temperature != null && temperature <= AppConstants.shiverThreshold) {
      clip = 'cold';
    }
    return WeatherLook(
      kind: kind,
      label: label,
      icon: icon,
      decor: decor,
      clip: clip,
      isNight: !isDay,
      isFog: code == 45 || code == 48,
    );
  }

  /// Bonnet et écharpe : froid ou neige.
  static bool needsWinterOutfit(int code, double temperature) =>
      temperature <= AppConstants.coldThreshold || _codes[code]?.$1 == WeatherKind.snow;
}

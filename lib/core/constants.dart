/// Constantes globales de Météo Toboo.
abstract final class AppConstants {
  static const appName = 'Météo Toboo';
  static const monkeyName = 'Toboo';

  // Open-Meteo : API gratuite, sans clé.
  static const forecastUrl = 'https://api.open-meteo.com/v1/forecast';
  static const geocodingUrl = 'https://geocoding-api.open-meteo.com/v1/search';
  static const airQualityUrl = 'https://air-quality-api.open-meteo.com/v1/air-quality';
  static const httpTimeout = Duration(seconds: 12);
  static const forecastDays = 7;

  // Modèles 3D (même squelette et mêmes clips, tenue différente).
  static const modelSummer = 'assets/models/singe.glb';
  static const modelWinter = 'assets/models/singe_froid.glb';

  /// En dessous de cette température (°C), Toboo met bonnet et écharpe.
  static const coldThreshold = 6.0;

  /// En dessous de cette température (°C), Toboo grelotte (clip « cold »).
  static const shiverThreshold = 5.0;

  /// Nombre de villes gardées dans l'historique de recherche.
  static const historySize = 6;

  // Voix d'enfant : très aiguë, débit posé (réglable dans les réglages).
  static const ttsLanguage = 'fr-FR';
  static const ttsPitch = 1.9;
  static const ttsRate = 0.5;

  // Durée des clips joués une seule fois (voir tools/blender/build_toboo.py).
  static const jumpDuration = Duration(milliseconds: 1500);
  static const waveDuration = Duration(milliseconds: 1800);

  /// Temps pendant lequel Toboo mime la météo après avoir parlé.
  static const moodDuration = Duration(milliseconds: 4800);
}

enum TempUnit { celsius, fahrenheit }

/// Réglages de l'utilisateur.
class AppSettings {
  const AppSettings({
    this.voiceEnabled = true,
    this.volume = 1.0,
    this.unit = TempUnit.celsius,
    this.useLocation = true,
    this.voicePitch = defaultPitch,
    this.voiceRate = defaultRate,
    this.voiceName,
  });

  /// Voix d'enfant : très aiguë (le maximum d'Android est 2), débit posé.
  static const defaultPitch = 1.9;
  static const defaultRate = 0.5;

  final bool voiceEnabled;
  final double volume;
  final TempUnit unit;

  /// Vrai : la météo suit la position du téléphone. Faux : la dernière ville choisie.
  final bool useLocation;

  /// Hauteur (0.5 à 2) et vitesse (0.3 à 0.8) de la voix.
  final double voicePitch;
  final double voiceRate;

  /// Voix française choisie dans les réglages (null : choix automatique).
  final String? voiceName;

  AppSettings copyWith({
    bool? voiceEnabled,
    double? volume,
    TempUnit? unit,
    bool? useLocation,
    double? voicePitch,
    double? voiceRate,
    String? voiceName,
    bool autoVoice = false,
  }) =>
      AppSettings(
        voiceEnabled: voiceEnabled ?? this.voiceEnabled,
        volume: volume ?? this.volume,
        unit: unit ?? this.unit,
        useLocation: useLocation ?? this.useLocation,
        voicePitch: voicePitch ?? this.voicePitch,
        voiceRate: voiceRate ?? this.voiceRate,
        voiceName: autoVoice ? null : voiceName ?? this.voiceName,
      );

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        voiceEnabled: j['voice'] as bool? ?? true,
        volume: (j['volume'] as num?)?.toDouble() ?? 1.0,
        unit: TempUnit.values.asNameMap()[j['unit']] ?? TempUnit.celsius,
        useLocation: j['location'] as bool? ?? true,
        voicePitch: (j['pitch'] as num?)?.toDouble() ?? defaultPitch,
        voiceRate: (j['rate'] as num?)?.toDouble() ?? defaultRate,
        voiceName: j['voiceName'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'voice': voiceEnabled,
        'volume': volume,
        'unit': unit.name,
        'location': useLocation,
        'pitch': voicePitch,
        'rate': voiceRate,
        'voiceName': voiceName,
      };
}

enum TempUnit { celsius, fahrenheit }

/// Réglages de l'utilisateur.
class AppSettings {
  const AppSettings({
    this.voiceEnabled = true,
    this.volume = 1.0,
    this.unit = TempUnit.celsius,
    this.useLocation = true,
  });

  final bool voiceEnabled;
  final double volume;
  final TempUnit unit;

  /// Vrai : la météo suit la position du téléphone. Faux : la dernière ville choisie.
  final bool useLocation;

  AppSettings copyWith({bool? voiceEnabled, double? volume, TempUnit? unit, bool? useLocation}) => AppSettings(
        voiceEnabled: voiceEnabled ?? this.voiceEnabled,
        volume: volume ?? this.volume,
        unit: unit ?? this.unit,
        useLocation: useLocation ?? this.useLocation,
      );

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        voiceEnabled: j['voice'] as bool? ?? true,
        volume: (j['volume'] as num?)?.toDouble() ?? 1.0,
        unit: TempUnit.values.asNameMap()[j['unit']] ?? TempUnit.celsius,
        useLocation: j['location'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'voice': voiceEnabled,
        'volume': volume,
        'unit': unit.name,
        'location': useLocation,
      };
}

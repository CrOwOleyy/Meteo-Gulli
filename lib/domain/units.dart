import '../data/models/settings.dart';

/// Conversions et formats de température (les données restent en °C).
abstract final class Units {
  static double convert(double celsius, TempUnit unit) =>
      unit == TempUnit.celsius ? celsius : celsius * 9 / 5 + 32;

  /// « 12° »
  static String temp(double celsius, TempUnit unit) => '${convert(celsius, unit).round()}°';

  /// « °C » ou « °F »
  static String symbol(TempUnit unit) => unit == TempUnit.celsius ? '°C' : '°F';

  /// « moins 3 degrés », « 1 degré », « 12 degrés » (pour la voix).
  static String spoken(double celsius, TempUnit unit) {
    final v = convert(celsius, unit).round();
    final number = v < 0 ? 'moins ${-v}' : '$v';
    return v.abs() <= 1 ? '$number degré' : '$number degrés';
  }

  static String wind(double kmh) => '${kmh.round()} km/h';
}

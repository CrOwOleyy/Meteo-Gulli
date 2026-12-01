/// Dates en français, sans dépendance à intl.
abstract final class FrenchDates {
  static const _days = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  static const _months = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ];

  static String dayName(DateTime d) => _days[d.weekday - 1];

  /// « Mardi 1er décembre »
  static String longDate(DateTime d) {
    final day = d.day == 1 ? '1er' : '${d.day}';
    return '${capitalize(dayName(d))} $day ${_months[d.month - 1]}';
  }

  /// « Lun », « Mar »…
  static String shortDay(DateTime d) => capitalize(dayName(d).substring(0, 3));

  /// « aujourd'hui », « demain » ou le nom du jour.
  static String relativeDay(DateTime d, DateTime today) {
    final diff = DateTime(d.year, d.month, d.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    if (diff == 0) return "aujourd'hui";
    if (diff == 1) return 'demain';
    return dayName(d);
  }

  /// « 14 h 05 »
  static String time(DateTime d) => '${d.hour} h ${d.minute.toString().padLeft(2, '0')}';

  static String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

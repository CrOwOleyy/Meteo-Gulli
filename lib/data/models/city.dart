/// Une ville (issue du géocodage Open-Meteo ou de la position GPS).
class City {
  const City({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.region,
    this.country,
    this.countryCode,
    this.isCurrentLocation = false,
  });

  final String name;
  final double latitude;
  final double longitude;
  final String? region;
  final String? country;

  /// Code ISO 3166-1 alpha-2 (« FR », « ES »…), pour les répliques par pays.
  final String? countryCode;
  final bool isCurrentLocation;

  /// « Auvergne-Rhône-Alpes, France »
  String get subtitle => [region, country].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  bool sameAs(City other) =>
      (latitude - other.latitude).abs() < 0.02 && (longitude - other.longitude).abs() < 0.02;

  factory City.fromGeocoding(Map<String, dynamic> json) => City(
        name: json['name'] as String? ?? '?',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        region: json['admin1'] as String?,
        country: json['country'] as String?,
        countryCode: (json['country_code'] as String?)?.toUpperCase(),
      );

  factory City.fromJson(Map<String, dynamic> json) => City(
        name: json['name'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        region: json['region'] as String?,
        country: json['country'] as String?,
        countryCode: json['cc'] as String?,
        isCurrentLocation: json['current'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'region': region,
        'country': country,
        'cc': countryCode,
        'current': isCurrentLocation,
      };
}

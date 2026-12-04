import 'dart:async';
import 'dart:ui' show Locale;

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'failures.dart';
import 'models/city.dart';

/// Position du téléphone + nom de la ville (géocodeur natif d'Android).
class LocationService {
  // Créé à la première utilisation, dans un bloc protégé : sans géocodeur
  // natif, on garde simplement « Ma position ».
  late final Geocoding _geocoding = Geocoding(locale: const Locale('fr', 'FR'));

  Future<LocationPermission> permission() => Geolocator.checkPermission();

  /// Demande la permission si besoin. Lève [AppFailure] en cas de refus.
  Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AppFailure(FailureKind.locationDisabled);
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    switch (perm) {
      case LocationPermission.denied:
        throw const AppFailure(FailureKind.permissionDenied);
      case LocationPermission.deniedForever:
        throw const AppFailure(FailureKind.permissionDeniedForever);
      default:
        return;
    }
  }

  Future<City> currentCity() async {
    Position? pos;
    try {
      await ensurePermission();
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } on AppFailure {
      rethrow;
    } on TimeoutException {
      pos = await Geolocator.getLastKnownPosition();
    } on LocationServiceDisabledException {
      throw const AppFailure(FailureKind.locationDisabled);
    } on PermissionDeniedException {
      throw const AppFailure(FailureKind.permissionDenied);
    } catch (e) {
      // PositionUpdateException, PlatformException… : position indisponible.
      throw AppFailure(FailureKind.locationDisabled, '$e');
    }
    if (pos == null) throw const AppFailure(FailureKind.locationDisabled, 'position introuvable');
    final (name, code) = await _place(pos.latitude, pos.longitude);
    return City(
      name: name ?? 'Ma position',
      latitude: pos.latitude,
      longitude: pos.longitude,
      countryCode: code,
      isCurrentLocation: true,
    );
  }

  /// Nom de la ville et code pays de la position.
  Future<(String?, String?)> _place(double lat, double lon) async {
    try {
      final marks = await _geocoding.placemarkFromCoordinates(lat, lon).timeout(const Duration(seconds: 8));
      for (final m in marks) {
        final code = m.isoCountryCode?.toUpperCase();
        for (final n in [m.locality, m.subAdministrativeArea, m.administrativeArea]) {
          if (n != null && n.trim().isNotEmpty) return (n.trim(), code);
        }
        if (code != null) return (null, code);
      }
    } catch (_) {
      // pas de géocodeur ou pas de réseau : on garde « Ma position »
    }
    return (null, null);
  }

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

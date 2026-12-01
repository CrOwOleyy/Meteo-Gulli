import 'dart:math';
import 'dart:ui';

/// Ville affichée sur la carte de France.
class MapCity {
  const MapCity(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;
}

/// Géographie simplifiée de la France métropolitaine pour la carte stylisée.
abstract final class FranceGeo {
  /// Grandes villes de la carte météo, assez espacées pour que les icônes
  /// ne se chevauchent pas sur un petit écran.
  static const cities = [
    MapCity('Lille', 50.63, 3.06),
    MapCity('Paris', 48.86, 2.35),
    MapCity('Strasbourg', 48.57, 7.75),
    MapCity('Brest', 48.39, -4.49),
    MapCity('Nantes', 47.22, -1.55),
    MapCity('Lyon', 45.76, 4.84),
    MapCity('Bordeaux', 44.84, -0.58),
    MapCity('Toulouse', 43.60, 1.44),
    MapCity('Marseille', 43.30, 5.37),
    MapCity('Ajaccio', 41.93, 8.74),
  ];

  /// Contour (longitude, latitude), sens horaire depuis Dunkerque.
  static const mainland = <(double, double)>[
    (2.37, 51.05), (1.85, 50.96), (1.58, 50.72), (1.62, 50.36), (1.38, 50.07), (1.08, 49.93),
    (0.55, 49.85), (0.10, 49.50), (-0.25, 49.30), (-0.90, 49.38), (-1.25, 49.65), (-1.90, 49.70),
    (-1.85, 49.40), (-1.60, 48.84), (-1.50, 48.62), (-2.00, 48.62), (-2.60, 48.55), (-3.00, 48.80),
    (-3.60, 48.72), (-4.20, 48.65), (-4.75, 48.45), (-4.55, 48.20), (-4.70, 48.00), (-4.25, 47.80),
    (-3.50, 47.70), (-2.90, 47.53), (-2.45, 47.28), (-2.15, 47.10), (-1.95, 46.75), (-1.75, 46.45),
    (-1.20, 46.17), (-1.05, 45.85), (-1.20, 45.55), (-1.20, 45.10), (-1.25, 44.60), (-1.30, 44.10),
    (-1.45, 43.60), (-1.78, 43.37), (-1.40, 43.15), (-0.75, 42.95), (0.00, 42.70), (0.70, 42.85),
    (1.45, 42.60), (2.10, 42.42), (3.17, 42.43), (3.05, 42.80), (3.10, 43.10), (3.50, 43.28),
    (4.10, 43.55), (4.65, 43.38), (5.00, 43.40), (5.35, 43.22), (5.95, 43.10), (6.65, 43.20),
    (6.95, 43.55), (7.50, 43.80), (7.65, 44.15), (7.00, 44.25), (6.85, 44.65), (7.05, 45.20),
    (6.80, 45.80), (6.80, 46.15), (6.30, 46.40), (6.10, 46.25), (5.95, 46.45), (6.15, 46.75),
    (6.45, 47.00), (6.85, 47.20), (7.00, 47.45), (7.55, 47.58), (7.60, 48.10), (7.80, 48.55),
    (8.20, 48.97), (7.45, 49.17), (6.75, 49.17), (6.45, 49.47), (5.80, 49.55), (5.45, 49.50),
    (4.85, 49.80), (4.85, 50.15), (4.20, 49.98), (3.65, 50.35), (3.25, 50.62), (2.60, 50.82),
  ];

  static const corsica = <(double, double)>[
    (9.45, 43.00), (9.55, 42.60), (9.55, 42.10), (9.25, 41.38), (8.80, 41.55),
    (8.60, 42.00), (8.65, 42.35), (9.00, 42.65), (9.35, 42.70),
  ];

  static const _west = -5.3, _east = 9.8, _north = 51.3, _south = 41.2;
  static final double _kx = cos(46.5 * pi / 180);

  static double get aspect => ((_east - _west) * _kx) / (_north - _south);

  static bool contains(double lat, double lon) =>
      lat > _south && lat < _north && lon > _west && lon < _east;

  /// Projette (lat, lon) dans un rectangle en gardant les proportions.
  static Offset project(double lat, double lon, Rect box) {
    final w = (_east - _west) * _kx, h = _north - _south;
    final scale = min(box.width / w, box.height / h);
    final ox = box.left + (box.width - w * scale) / 2;
    final oy = box.top + (box.height - h * scale) / 2;
    return Offset(ox + (lon - _west) * _kx * scale, oy + (_north - lat) * scale);
  }

  /// Contour lissé (coins arrondis façon dessin animé).
  static Path path(Rect box) => _smooth(mainland, box)..addPath(_smooth(corsica, box), Offset.zero);

  static Path _smooth(List<(double, double)> pts, Rect box) {
    final p = [for (final (lon, lat) in pts) project(lat, lon, box)];
    final path = Path();
    Offset mid(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    path.moveTo(mid(p.last, p.first).dx, mid(p.last, p.first).dy);
    for (var i = 0; i < p.length; i++) {
      final next = p[(i + 1) % p.length];
      final m = mid(p[i], next);
      path.quadraticBezierTo(p[i].dx, p[i].dy, m.dx, m.dy);
    }
    return path..close();
  }
}

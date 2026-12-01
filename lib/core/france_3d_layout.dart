// Généré par tools/blender/render_ui_assets.py : ne pas modifier à la main.

/// Projection de la carte en relief (assets/ui/france.png).
abstract final class France3dLayout {
  static const double aspect = 1.184211;

  /// Homographie (lon, lat) → (u, v) normalisés, origine en haut à gauche.
  static const List<double> h = [
    0.0981978917,
    -0.0000000006,
    -0.0230160663,
    -0.0000000005,
    -0.0916353737,
    0.9387774068,
    -0.0000000010,
    -0.0000000012,
    1.0000000000,
  ];
  static const double west = -5.3;
  static const double south = 41.2;
  static const double kx = 0.6883545757;

  static (double, double) project(double lat, double lon) {
    final x = (lon - west) * kx, y = lat - south;
    final w = h[6] * x + h[7] * y + h[8];
    return ((h[0] * x + h[1] * y + h[2]) / w, (h[3] * x + h[4] * y + h[5]) / w);
  }
}

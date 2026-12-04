import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import 'france_geo.dart';

/// Un pays de assets/geo/world.json (Natural Earth, domaine public), produit
/// par tools/geo/build_world.py. Les points sont en (longitude, latitude),
/// longitudes « dépliées » autour du pays (l'Extrême-Orient russe dépasse 180).
class CountryShape {
  CountryShape(this.code, this.name, this.parts, this.groups, this.cities);

  final String code;

  /// Nom français (« Algérie »).
  final String name;

  /// Contours (îles comprises), chacun en Offset(longitude, latitude).
  final List<List<Offset>> parts;

  /// Groupe de chaque contour : la carte montre un seul groupe à la fois
  /// (la France et la Corse, mais pas la Guyane ; les États-Unis sans l'Alaska).
  final List<int> groups;

  /// Grandes villes, la capitale d'abord puis par population.
  final List<MapCity> cities;

  late final Rect bounds = _boundsOf(parts);

  /// Longitude ramenée dans le repère du pays (lon, lon + 360 ou lon - 360).
  double unwrap(double lon) {
    var best = lon;
    for (final l in [lon - 360, lon + 360]) {
      if ((l - bounds.center.dx).abs() < (best - bounds.center.dx).abs()) best = l;
    }
    return best;
  }

  bool contains(double lat, double lon) {
    final p = Offset(unwrap(lon), lat);
    if (!bounds.inflate(0.01).contains(p)) return false;
    return parts.any((part) => _inside(part, p));
  }
}

/// Ce que la carte affiche pour une ville : le groupe de contours du pays qui
/// la contient, et les grandes villes de ce groupe.
class CountryView {
  CountryView._(this.country, this.parts, this.bounds, this.cities);

  final CountryShape country;
  final List<List<Offset>> parts;

  /// Cadre (longitude, latitude) des contours affichés.
  final Rect bounds;

  /// Villes à montrer (la ville choisie en premier), assez espacées.
  final List<MapCity> cities;

  /// Facteur est-ouest (les degrés de longitude rétrécissent vers les pôles).
  double get kx => cos(bounds.center.dy * pi / 180).clamp(0.2, 1.0);

  /// Les cartes sont vues un peu de biais, comme un plateau télé.
  static const tilt = 0.8;

  /// Largeur sur hauteur de la carte projetée.
  double get aspect => max(bounds.width * kx, 0.01) / max(bounds.height * tilt, 0.01);

  /// (lat, lon) → position normalisée (0..1) dans le cadre de la carte.
  Offset project(double lat, double lon) {
    final x = (country.unwrap(lon) - bounds.left) / bounds.width;
    final y = (bounds.bottom - lat) / bounds.height; // le nord en haut
    return Offset(x, y);
  }

  static const maxCities = 9;

  /// Vue centrée sur la ville [name] du pays [country].
  static CountryView around(CountryShape country, String name, double lat, double lon) {
    final ulon = country.unwrap(lon);
    final p = Offset(ulon, lat);
    final groupIds = country.groups.toSet();
    int? chosen;
    var best = double.infinity;
    for (final g in groupIds) {
      for (var i = 0; i < country.parts.length; i++) {
        if (country.groups[i] != g) continue;
        final part = country.parts[i];
        if (_inside(part, p)) {
          chosen = g;
          best = 0;
          break;
        }
        final d = _distance(part, p);
        if (d < best) {
          best = d;
          chosen = g;
        }
      }
      if (best == 0) break;
    }
    // Ville très loin de tout contour (code pays douteux) : groupe principal.
    if (best > 8) chosen = country.groups.isEmpty ? null : country.groups.first;
    final parts = [
      for (var i = 0; i < country.parts.length; i++)
        if (country.groups[i] == chosen) country.parts[i],
    ];
    final bounds = _boundsOf(parts.isEmpty ? country.parts : parts);
    final view = CountryView._(country, parts, bounds, const []);
    return CountryView._(country, parts, bounds, _pickCities(view, MapCity(name, lat, lon)));
  }

  /// La ville choisie, puis les plus grandes villes du groupe, en gardant de
  /// l'espace entre elles pour que les icônes ne se chevauchent pas.
  static List<MapCity> _pickCities(CountryView view, MapCity home) {
    final kx = view.kx;
    final span = max(view.bounds.width * kx, view.bounds.height * tilt);
    final minGap = span * 0.18;
    final area = view.bounds.inflate(max(0.15, span * 0.03));
    double gap(MapCity a, MapCity b) {
      final dx = (view.country.unwrap(a.longitude) - view.country.unwrap(b.longitude)) * kx;
      final dy = (a.latitude - b.latitude) * tilt;
      return sqrt(dx * dx + dy * dy);
    }

    final picked = <MapCity>[home];
    for (final c in view.country.cities) {
      if (picked.length >= maxCities) break;
      if (!area.contains(Offset(view.country.unwrap(c.longitude), c.latitude))) continue;
      // la même ville que celle choisie (nom différent : « Algiers », « Alger »)
      if (gap(c, home) < max(0.2, minGap * 0.5)) continue;
      if (picked.any((p) => gap(p, c) < minGap)) continue;
      picked.add(c);
    }
    return picked;
  }
}

/// Tous les pays, chargés une fois depuis les assets.
class WorldGeo {
  WorldGeo._(this.countries);

  final Map<String, CountryShape> countries;

  static const asset = 'assets/geo/world.json';
  static Future<WorldGeo>? _loading;

  static Future<WorldGeo> load() =>
      _loading ??= rootBundle.loadString(asset).then(parse).catchError((Object e) {
        _loading = null;
        throw e;
      });

  static WorldGeo parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final all = json['c'] as Map<String, dynamic>;
    return WorldGeo._({
      for (final MapEntry(:key, :value) in all.entries) key: _country(key, value as Map<String, dynamic>),
    });
  }

  static CountryShape _country(String code, Map<String, dynamic> j) {
    final parts = <List<Offset>>[
      for (final flat in (j['p'] as List).cast<List>())
        [for (var i = 0; i + 1 < flat.length; i += 2) Offset((flat[i] as num) / 100, (flat[i + 1] as num) / 100)],
    ];
    final groups = [for (final g in (j['g'] as List)) (g as num).toInt()];
    final cities = [
      for (final c in (j['t'] as List? ?? const []).cast<List>())
        MapCity(c[0] as String, (c[2] as num) / 100, (c[1] as num) / 100),
    ];
    return CountryShape(code, j['n'] as String? ?? code, parts, groups, cities);
  }

  CountryShape? operator [](String? code) => code == null ? null : countries[code.toUpperCase()];

  /// Le pays qui contient ce point, sinon le plus proche à moins de 2 degrés.
  CountryShape? countryAt(double lat, double lon) {
    CountryShape? near;
    var best = 2.0;
    for (final c in countries.values) {
      if (c.contains(lat, lon)) return c;
      final p = Offset(c.unwrap(lon), lat);
      if (!c.bounds.inflate(best).contains(p)) continue;
      for (final part in c.parts) {
        final d = _distance(part, p);
        if (d < best) {
          best = d;
          near = c;
        }
      }
    }
    return near;
  }
}

Rect _boundsOf(List<List<Offset>> parts) {
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final part in parts) {
    for (final p in part) {
      l = min(l, p.dx);
      r = max(r, p.dx);
      t = min(t, p.dy);
      b = max(b, p.dy);
    }
  }
  if (l > r) return Rect.zero;
  return Rect.fromLTRB(l, t, r, b);
}

/// Point dans un polygone (règle pair-impair).
bool _inside(List<Offset> poly, Offset p) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) && p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}

/// Distance (en degrés) du point au sommet le plus proche du contour.
double _distance(List<Offset> poly, Offset p) {
  var best = double.infinity;
  for (final q in poly) {
    best = min(best, (q - p).distanceSquared);
  }
  return sqrt(best);
}

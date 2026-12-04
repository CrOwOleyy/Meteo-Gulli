import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:math';

import '../../core/france_3d_layout.dart';
import '../../core/france_geo.dart';
import '../../core/theme.dart';
import '../../core/world_geo.dart';
import '../../data/models/city.dart';
import '../../data/models/map_weather.dart';
import '../../data/models/settings.dart';
import '../../domain/map_controller.dart';
import '../../domain/settings_controller.dart';
import '../../domain/units.dart';
import '../../domain/weather_mapping.dart';
import 'common.dart';
import 'tv_style.dart';
import 'weather_icon.dart';

/// Panneau bleu en mode carte : la France orange (ou le pays de la ville
/// choisie) avec la météo des grandes villes, comme sur les bulletins télé.
/// Toucher une ville la fait annoncer.
class MapPanel extends ConsumerWidget {
  const MapPanel({super.key, required this.selected, required this.onCity, this.city});

  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;

  /// Ville du bulletin : la carte montre son pays, et une épingle la situe.
  final City? city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = mapKeyOf(city);
    final plan = ref.watch(mapPlanProvider(key)).value;
    final data = ref.watch(mapWeatherProvider(key));
    final unit = ref.watch(settingsProvider.select((s) => s.unit));
    final home = city;
    final showHome = plan != null && (!plan.isFrance || (home != null && FranceGeo.contains(home.latitude, home.longitude)));
    return GlossyPanel(
      colors: [AppColors.panelBlue.withValues(alpha: 0.9), AppColors.panelBlueDark.withValues(alpha: 0.94)],
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      child: Column(
        children: [
          GlossyPill(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TvText(plan?.title ?? 'CARTE', size: 14, outlineWidth: 3.5),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: switch ((data, plan)) {
              (AsyncData(:final value), final MapPlan plan) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: plan.isFrance
                      ? FranceMapView(
                          key: const ValueKey('FR'),
                          cities: value,
                          selected: selected,
                          onCity: onCity,
                          unit: unit,
                          home: showHome ? home : null,
                        )
                      : CountryMapView(
                          key: ValueKey('${plan.code}-${key.lat}-${key.lon}'),
                          view: plan.view!,
                          cities: value,
                          selected: selected,
                          onCity: onCity,
                          unit: unit,
                        ),
                ),
              (AsyncError(), _) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 44),
                    const SizedBox(height: 8),
                    Text('Carte indisponible', style: AppText.body(14, color: Colors.white)),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Réessayer',
                      icon: Icons.refresh_rounded,
                      onTap: () => ref.invalidate(mapWeatherProvider(key)),
                    ),
                  ],
                ),
              _ => const Center(child: CircularProgressIndicator(color: Colors.white)),
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.touch_app_rounded, color: AppColors.sunYellow, size: 18),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'Touche une ville !',
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(14, color: Colors.white, weight: 600),
                ),
              ),
              if (showHome) ...[
                const SizedBox(width: 10),
                const Icon(Icons.circle, color: AppColors.danger, size: 11),
                const SizedBox(width: 3),
                Text('Toi', style: AppText.title(14, color: Colors.white, weight: 600)),
              ],
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class FranceMapView extends StatelessWidget {
  const FranceMapView({
    super.key,
    required this.cities,
    required this.selected,
    required this.onCity,
    required this.unit,
    this.home,
  });

  final List<CityWeatherNow> cities;
  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;
  final TempUnit unit;
  final City? home;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Carte en relief rendue dans Blender, ajustée sans déformation.
      var w = c.maxWidth, h = w / France3dLayout.aspect;
      if (h > c.maxHeight) {
        h = c.maxHeight;
        w = h * France3dLayout.aspect;
      }
      final rect = Rect.fromLTWH((c.maxWidth - w) / 2, (c.maxHeight - h) / 2, w, h);
      Offset at(double lat, double lon) {
        final (u, v) = France3dLayout.project(lat, lon);
        return Offset(rect.left + u * w, rect.top + v * h);
      }

      final icon = (w * 0.15).clamp(22.0, 46.0);
      final homeCity = home;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: rect,
            child: Image.asset('assets/ui/france.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
          ),
          if (homeCity != null && FranceGeo.contains(homeCity.latitude, homeCity.longitude))
            _HomePin(at: at(homeCity.latitude, homeCity.longitude), size: icon),
          for (final city in cities)
            _CityMarker(
              at: at(city.city.latitude, city.city.longitude),
              data: city,
              size: icon,
              unit: unit,
              selected: city.city.name == selected,
              onTap: () => onCity(city),
            ),
        ],
      );
    });
  }
}

/// Un autre pays que la France : ses contours en relief orange (même style
/// que le rendu 3D de la France), ses grandes villes et la ville choisie.
class CountryMapView extends StatelessWidget {
  const CountryMapView({
    super.key,
    required this.view,
    required this.cities,
    required this.selected,
    required this.onCity,
    required this.unit,
  });

  final CountryView view;

  /// La première est la ville du bulletin (épingle « Toi »).
  final List<CityWeatherNow> cities;
  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;
  final TempUnit unit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final icon = (min(c.maxWidth, c.maxHeight) * 0.13).clamp(22.0, 38.0);
      // place pour les icônes au-dessus des villes et pour l'épaisseur en bas
      final box = Rect.fromLTRB(icon * 0.5, icon * 0.8, c.maxWidth - icon * 0.5, c.maxHeight - icon * 0.95);
      var w = box.width, h = w / view.aspect;
      if (h > box.height) {
        h = box.height;
        w = h * view.aspect;
      }
      final rect = Rect.fromLTWH(box.left + (box.width - w) / 2, box.top + (box.height - h) / 2, w, h);
      Offset at(double lat, double lon) {
        final p = view.project(lat, lon);
        return Offset(rect.left + p.dx * w, rect.top + p.dy * h);
      }

      final homeCity = cities.isEmpty ? null : cities.first;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _CountryPainter(view, rect)),
            ),
          ),
          if (homeCity != null) _HomePin(at: at(homeCity.city.latitude, homeCity.city.longitude), size: icon),
          for (final city in cities)
            _CityMarker(
              at: at(city.city.latitude, city.city.longitude),
              data: city,
              size: icon,
              unit: unit,
              selected: city.city.name == selected,
              onTap: () => onCity(city),
            ),
        ],
      );
    });
  }
}

/// Le pays en relief : ombre douce, tranche blanche bleutée, dessus orange
/// dégradé (plus clair au nord) avec un liseré clair, comme france.png.
class _CountryPainter extends CustomPainter {
  _CountryPainter(this.view, this.rect);

  final CountryView view;
  final Rect rect;

  Path _shape() {
    final path = Path();
    for (final part in view.parts) {
      final pts = [
        for (final p in part)
          Offset(
            rect.left + (p.dx - view.bounds.left) / view.bounds.width * rect.width,
            rect.top + (view.bounds.bottom - p.dy) / view.bounds.height * rect.height,
          ),
      ];
      if (pts.length < 3) continue;
      // contour lissé par les milieux, coins arrondis façon dessin animé
      Offset mid(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final start = mid(pts.last, pts.first);
      path.moveTo(start.dx, start.dy);
      for (var i = 0; i < pts.length; i++) {
        final m = mid(pts[i], pts[(i + 1) % pts.length]);
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
      }
      path.close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape();
    final depth = (rect.height * 0.045).clamp(4.0, 12.0);
    canvas.drawPath(
      shape.shift(Offset(0, depth + 5)),
      Paint()
        ..color = AppColors.navyShadow.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    // tranche : le contour empilé, du bas (bleuté) vers le haut (blanc)
    final steps = depth.ceil();
    for (var i = steps; i >= 1; i--) {
      canvas.drawPath(
        shape.shift(Offset(0, i * depth / steps)),
        Paint()..color = Color.lerp(Colors.white, const Color(0xFF9FC2EE), i / steps)!,
      );
    }
    final bounds = shape.getBounds();
    canvas.drawPath(
      shape,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE3B8), Color(0xFFFFC488), Color(0xFFFF9A55)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.5, -0.7),
          radius: 1.1,
          colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0)],
        ).createShader(bounds),
    );
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_CountryPainter old) => old.view != view || old.rect != rect;
}

class _CityMarker extends StatelessWidget {
  const _CityMarker({
    required this.at,
    required this.data,
    required this.size,
    required this.unit,
    required this.selected,
    required this.onTap,
  });

  final Offset at;
  final CityWeatherNow data;
  final double size;
  final TempUnit unit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = WeatherMapping.of(data.weatherCode, isDay: data.isDay, temperature: data.temperature);
    final width = size * 1.5;
    return Positioned(
      left: at.dx - width / 2,
      top: at.dy - size * 0.7,
      width: width,
      child: Semantics(
        button: true,
        label: '${data.city.name}, ${look.label}, ${Units.temp(data.temperature, unit)}',
        child: Bouncy(
          onTap: onTap,
          child: AnimatedScale(
            scale: selected ? 1.3 : 1.0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: selected
                      ? const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Color(0xAAFFF3A0), blurRadius: 12, spreadRadius: 2)],
                        )
                      : null,
                  child: WeatherIcon(look.icon, size: size, animated: selected),
                ),
                TvText(Units.temp(data.temperature, unit), size: size * 0.42, outlineWidth: 3, shadow: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Épingle « chez toi » qui pulse doucement.
class _HomePin extends StatefulWidget {
  const _HomePin({required this.at, required this.size});

  final Offset at;
  final double size;

  @override
  State<_HomePin> createState() => _HomePinState();
}

class _HomePinState extends State<_HomePin> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Positioned(
      left: widget.at.dx - s,
      top: widget.at.dy - s,
      width: s * 2,
      height: s * 2,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _PinPainter(_c.value)),
        ),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.12;
    canvas.drawCircle(
      c,
      r + size.width * 0.35 * t,
      Paint()
        ..color = AppColors.danger.withValues(alpha: 0.6 * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(c, r + 2.5, Paint()..color = Colors.white);
    canvas.drawCircle(c, r, Paint()..color = AppColors.danger);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.t != t;
}

/// Bandeau du bas en mode carte : toutes les villes, faciles à toucher.
class MapCityStrip extends ConsumerWidget {
  const MapCityStrip({super.key, required this.selected, required this.onCity, this.city});

  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;
  final City? city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(mapWeatherProvider(mapKeyOf(city)));
    final unit = ref.watch(settingsProvider.select((s) => s.unit));
    final cities = data.value ?? const <CityWeatherNow>[];
    if (cities.isEmpty) {
      return Center(child: Text('Touche une ville sur la carte !', style: AppText.body(14, color: Colors.white)));
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 6),
      itemCount: cities.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final c = cities[i];
        final look = WeatherMapping.of(c.weatherCode, isDay: c.isDay, temperature: c.temperature);
        final isSelected = c.city.name == selected;
        return Bouncy(
          onTap: () => onCity(c),
          child: WhiteCard(
            color: isSelected ? const Color(0xFFFFF1A8) : Colors.white,
            border: isSelected ? AppColors.sunOrange : null,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: SizedBox(
              width: 74,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(c.city.name.toUpperCase(), style: AppText.title(13, color: AppColors.navy)),
                  ),
                  WeatherIcon(look.icon, size: 38, animated: isSelected),
                  TvText(Units.temp(c.temperature, unit), size: 18, outlineWidth: 3.5, shadow: false),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

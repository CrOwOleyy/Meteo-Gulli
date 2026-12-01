import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/france_3d_layout.dart';
import '../../core/france_geo.dart';
import '../../core/theme.dart';
import '../../data/models/city.dart';
import '../../data/models/map_weather.dart';
import '../../data/models/settings.dart';
import '../../domain/france_map_controller.dart';
import '../../domain/settings_controller.dart';
import '../../domain/units.dart';
import '../../domain/weather_mapping.dart';
import 'common.dart';
import 'tv_style.dart';
import 'weather_icon.dart';

/// Panneau bleu en mode carte : la France orange avec la météo des grandes
/// villes, comme sur les bulletins télé. Toucher une ville la fait annoncer.
class FranceMapPanel extends ConsumerWidget {
  const FranceMapPanel({super.key, required this.selected, required this.onCity, this.home});

  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;

  /// Ville de l'utilisateur : une épingle la montre si elle est en France.
  final City? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(franceMapProvider);
    final unit = ref.watch(settingsProvider.select((s) => s.unit));
    return GlossyPanel(
      colors: [AppColors.panelBlue.withValues(alpha: 0.9), AppColors.panelBlueDark.withValues(alpha: 0.94)],
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      child: Column(
        children: [
          const GlossyPill(child: TvText('CARTE DE FRANCE', size: 14, outlineWidth: 3.5)),
          const SizedBox(height: 4),
          Expanded(
            child: switch (data) {
              AsyncData(:final value) =>
                FranceMapView(cities: value, selected: selected, onCity: onCity, unit: unit, home: home),
              AsyncError() => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 44),
                    const SizedBox(height: 8),
                    Text('Carte indisponible', style: AppText.body(14, color: Colors.white)),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Réessayer',
                      icon: Icons.refresh_rounded,
                      onTap: () => ref.invalidate(franceMapProvider),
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
              if (home != null && FranceGeo.contains(home!.latitude, home!.longitude)) ...[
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
  const MapCityStrip({super.key, required this.selected, required this.onCity});

  final String? selected;
  final ValueChanged<CityWeatherNow> onCity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(franceMapProvider);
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

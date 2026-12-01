import 'package:material_ui/material_ui.dart';

import '../../core/french_dates.dart';
import '../../core/theme.dart';
import '../../data/models/settings.dart';
import '../../data/models/weather.dart';
import '../../domain/units.dart';
import '../../domain/weather_mapping.dart';
import 'common.dart';
import 'tv_style.dart';
import 'weather_icon.dart';

/// Onglets « Aujourd'hui » / « 7 jours » / « Carte » : pastilles dorées.
class HomeTabs extends StatelessWidget {
  const HomeTabs({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const _tabs = [
    (Icons.wb_sunny_rounded, "AUJOURD'HUI"),
    (Icons.date_range_rounded, '7 JOURS'),
    (Icons.map_rounded, 'CARTE'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: _tabs[i].$2,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: i == index
                          ? const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [AppColors.goldTop, AppColors.goldBottom],
                            )
                          : null,
                      borderRadius: BorderRadius.circular(20),
                      border: i == index ? Border.all(color: Colors.white, width: 2) : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          children: [
                            Icon(_tabs[i].$1, size: 17, color: i == index ? AppColors.navy : Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              _tabs[i].$2,
                              style: AppText.title(14, color: i == index ? AppColors.navy : Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Détails du jour : vent, pluie, min/max, en pastilles « sticker ».
class TodayDetails extends StatelessWidget {
  const TodayDetails({super.key, required this.report, required this.unit});

  final WeatherReport report;
  final TempUnit unit;

  @override
  Widget build(BuildContext context) {
    final c = report.current;
    final today = report.today;
    final rain = report.rainChanceToday;
    return Row(
      children: [
        Expanded(child: _Detail(icon: Icons.air_rounded, color: AppColors.panelBlue, label: 'VENT', value: Units.wind(c.windSpeed))),
        const SizedBox(width: 8),
        Expanded(child: _Detail(icon: Icons.umbrella_rounded, color: AppColors.danger, label: 'PLUIE', value: rain == null ? '–' : '$rain %')),
        const SizedBox(width: 8),
        Expanded(
          child: _Detail(
            icon: Icons.thermostat_rounded,
            color: AppColors.sunOrange,
            label: today == null ? 'RESSENTI' : 'MIN / MAX',
            value: today == null
                ? Units.temp(c.apparentTemperature, unit)
                : '${Units.temp(today.tempMin, unit)} / ${Units.temp(today.tempMax, unit)}',
          ),
        ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.color, required this.label, required this.value});

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 24),
          ),
          FittedBox(fit: BoxFit.scaleDown, child: TvText(value, size: 20, outlineWidth: 4, shadow: false)),
          Text(label, style: AppText.title(11, color: AppColors.inkSoft, weight: 600)),
        ],
      ),
    );
  }
}

/// Carrousel des 7 jours. Toucher un jour le fait annoncer par Toboo.
class ForecastStrip extends StatelessWidget {
  const ForecastStrip({super.key, required this.report, required this.selected, required this.unit, required this.onTap});

  final WeatherReport report;
  final int selected;
  final TempUnit unit;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 6),
      itemCount: report.days.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final d = report.days[i];
        final look = WeatherMapping.of(d.weatherCode);
        final label = i == 0 ? 'AUJ.' : i == 1 ? 'DEM.' : FrenchDates.shortDay(d.date).toUpperCase();
        final isSelected = i == selected;
        return Semantics(
          button: true,
          selected: isSelected,
          label: '${FrenchDates.relativeDay(d.date, report.current.time)}, ${look.label}',
          child: Bouncy(
            onTap: () => onTap(i),
            child: AnimatedScale(
              scale: isSelected ? 1.0 : 0.94,
              duration: const Duration(milliseconds: 200),
              child: WhiteCard(
                color: isSelected ? const Color(0xFFFFF1A8) : Colors.white,
                border: isSelected ? AppColors.sunOrange : null,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: SizedBox(
                  width: 62,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(label, style: AppText.title(14, color: AppColors.navy)),
                      WeatherIcon(look.icon, size: 40, animated: isSelected),
                      TvText(Units.temp(d.tempMax, unit), size: 18, outlineWidth: 3.5, shadow: false),
                      Text(Units.temp(d.tempMin, unit), style: AppText.title(12, color: AppColors.inkSoft, weight: 600)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

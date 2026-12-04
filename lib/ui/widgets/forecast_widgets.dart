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

/// Onglets « Heures » / « 7 jours » / « Carte » : pastilles dorées.
class HomeTabs extends StatelessWidget {
  const HomeTabs({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const _tabs = [
    (Icons.schedule_rounded, 'HEURES'),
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

/// Toute la journée heure par heure. Pour aujourd'hui, le carrousel s'ouvre
/// sur l'heure actuelle et les heures passées sont estompées. Toucher une
/// heure la choisit et la fait annoncer par Toboo ; le bouton « + d'infos »
/// (ou un appui long sur une heure) ouvre la fiche détaillée.
class HourlyStrip extends StatefulWidget {
  const HourlyStrip({
    super.key,
    required this.report,
    required this.dayIndex,
    required this.unit,
    required this.onTap,
    required this.onDetails,
  });

  final WeatherReport report;
  final int dayIndex;
  final TempUnit unit;
  final ValueChanged<HourlyForecast> onTap;
  final ValueChanged<HourlyForecast> onDetails;

  @override
  State<HourlyStrip> createState() => _HourlyStripState();
}

class _HourlyStripState extends State<HourlyStrip> {
  static const _extent = 84.0; // carte (76) + espace (8)
  late final List<HourlyForecast> _hours = widget.report.hoursOf(widget.dayIndex);
  late final int _nowIndex = _currentIndex();

  /// Heure choisie : maintenant pour aujourd'hui, midi pour les autres jours.
  late int _selected = _nowIndex >= 0 ? _nowIndex : _hours.indexWhere((h) => h.time.hour == 12);
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _extent * (widget.dayIndex == 0 ? (_nowIndex - 1).clamp(0, 23) : 6),
  );

  /// Heure actuelle de la ville (l'heure du bulletin, pas celle du téléphone).
  int _currentIndex() {
    if (widget.dayIndex != 0) return -1;
    final now = widget.report.current.time;
    return _hours.indexWhere((h) => h.time.hour == now.hour);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hours.isEmpty) {
      return Center(
        child: Text("Pas encore d'heures pour ce jour.", style: AppText.body(14, color: Colors.white)),
      );
    }
    final list = ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 6),
      itemExtent: _extent,
      itemCount: _hours.length,
      itemBuilder: (context, i) {
        final h = _hours[i];
        final look = WeatherMapping.of(h.weatherCode, isDay: h.isDay, temperature: h.temperature);
        final isNow = i == _nowIndex;
        final isSelected = i == _selected;
        final past = _nowIndex >= 0 && i < _nowIndex;
        final rain = h.precipitationProbability ?? 0;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            button: true,
            selected: isSelected,
            label: '${h.time.hour} heures, ${look.label}, ${Units.temp(h.temperature, widget.unit)}',
            child: Opacity(
              opacity: past && !isSelected ? 0.55 : 1,
              child: GestureDetector(
                onLongPress: () => widget.onDetails(h),
                child: Bouncy(
                  onTap: () {
                    setState(() => _selected = i);
                    widget.onTap(h);
                  },
                  child: WhiteCard(
                    color: isSelected ? const Color(0xFFFFF1A8) : Colors.white,
                    border: isSelected ? AppColors.sunOrange : null,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(isNow ? 'MAINT.' : '${h.time.hour}H', style: AppText.title(14, color: AppColors.navy)),
                        WeatherIcon(look.icon, size: 36, animated: isSelected),
                        TvText(Units.temp(h.temperature, widget.unit), size: 17, outlineWidth: 3.5, shadow: false),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.water_drop_rounded, size: 11, color: rain >= 20 ? AppColors.panelBlue : AppColors.inkSoft),
                            Text(
                              '$rain %',
                              style: AppText.title(11, color: rain >= 20 ? AppColors.panelBlue : AppColors.inkSoft, weight: 600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _DetailsButton(onTap: () => widget.onDetails(_hours[_selected < 0 ? 0 : _selected])),
        ),
        const SizedBox(width: 8),
        Expanded(child: list),
      ],
    );
  }
}

/// Bouton doré « + d'infos » toujours visible à gauche des heures.
class _DetailsButton extends StatelessWidget {
  const _DetailsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: "Plus d'infos sur la météo",
      child: Bouncy(
        onTap: onTap,
        child: GlossyPanel(
          colors: const [AppColors.goldTop, AppColors.goldBottom],
          radius: 20,
          borderWidth: 3,
          shadowDepth: 4,
          gloss: 0.4,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: SizedBox(
            width: 54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_circle_rounded, color: AppColors.navy, size: 28),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text("D'INFOS", style: AppText.title(14, color: AppColors.navy)),
                ),
              ],
            ),
          ),
        ),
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

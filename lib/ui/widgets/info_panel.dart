import 'package:material_ui/material_ui.dart';

import '../../core/french_dates.dart';
import '../../core/theme.dart';
import '../../data/failures.dart';
import '../../data/models/settings.dart';
import '../../domain/units.dart';
import '../../domain/weather_controller.dart';
import '../../domain/weather_details.dart';
import '../../domain/weather_mapping.dart';
import 'common.dart';
import 'tv_style.dart';
import 'weather_icon.dart';

/// Panneau bleu de gauche, façon carton de bulletin télé : date en pastille
/// dorée, ville en grosses capitales contourées, grosse icône animée sur un
/// halo, température qui défile.
class InfoPanel extends StatelessWidget {
  const InfoPanel({
    super.key,
    required this.state,
    required this.unit,
    required this.onRetry,
    required this.onSearch,
    required this.onFixLocation,
  });

  final WeatherState state;
  final TempUnit unit;
  final VoidCallback onRetry;
  final VoidCallback onSearch;
  final ValueChanged<FailureKind> onFixLocation;

  @override
  Widget build(BuildContext context) {
    return GlossyPanel(
      // Légèrement translucide : le décor animé se devine au travers.
      colors: [AppColors.panelBlue.withValues(alpha: 0.86), AppColors.panelBlueDark.withValues(alpha: 0.92)],
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: state.report == null ? _empty() : _content(),
    );
  }

  Widget _content() {
    final report = state.report!;
    final index = state.selectedDay.clamp(0, report.days.isEmpty ? 0 : report.days.length - 1);
    final day = report.days.isEmpty ? null : report.days[index];
    final now = report.current;
    final isToday = index == 0 || day == null;
    final look = isToday
        ? WeatherMapping.of(now.weatherCode, isDay: now.isDay, temperature: now.temperature)
        : WeatherMapping.of(day.weatherCode, temperature: day.tempMean);
    final date = isToday ? now.time : day.date;
    final name = report.city.name.toUpperCase();
    final tempValue = Units.convert(isToday ? now.temperature : day.tempMax, unit);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: Column(
        key: ValueKey('${report.key}-$index'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlossyPill(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                FrenchDates.longDate(date).toUpperCase(),
                style: AppText.title(12, color: AppColors.navy, weight: 600),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TvText(name, size: name.length > 13 ? 21 : 29, maxLines: 2),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final size = c.biggest.shortestSide.clamp(40.0, 150.0);
                return Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: size * 1.1,
                        height: size * 1.1,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)]),
                        ),
                      ),
                      Floating(child: WeatherIcon(look.icon, size: size, shadow: true)),
                    ],
                  ),
                );
              },
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: tempValue),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => TvText('${v.round()}°', size: 68, gradient: TvText.frost),
                  ),
                ),
              ),
              if (!isToday) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TvText(Units.temp(day.tempMin, unit), size: 24, fill: const Color(0xFFBFE3FF)),
                ),
              ] else if (day != null) ...[
                const SizedBox(width: 6),
                // max et min du jour, en petit à côté de la température
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _minMax(Icons.arrow_upward_rounded, Units.temp(day.tempMax, unit), const Color(0xFFFFE08A)),
                      _minMax(Icons.arrow_downward_rounded, Units.temp(day.tempMin, unit), const Color(0xFFBFE3FF)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          GlossyPill(
            colors: const [Colors.white, AppColors.cardBottom],
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text(
              look.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.title(14, color: AppColors.navy, weight: 600),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _mini(Icons.air_rounded, Units.wind(isToday ? now.windSpeed : day.windSpeedMax)),
              _mini(Icons.umbrella_rounded, '${(isToday ? report.rainChanceToday : day.precipitationProbability) ?? 0} %'),
              if (isToday && report.hourAt(now.time)?.humidity != null)
                _mini(Icons.water_drop_rounded, '${report.hourAt(now.time)!.humidity} %'),
              if (day?.sunset != null) _mini(Icons.wb_twilight_rounded, WeatherDetails.clock(day!.sunset!)),
            ],
          ),
          const SizedBox(height: 4),
          _statusLine(),
        ],
      ),
    );
  }

  /// Max ou min du jour : flèche (icône, pas un caractère de la police) + valeur.
  Widget _minMax(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        TvText(text, size: 17, outlineWidth: 3.5, fill: color),
      ],
    );
  }

  /// Petite pastille translucide (vent, risque de pluie).
  Widget _mini(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(text, style: AppText.title(12, color: Colors.white, weight: 600)),
        ],
      ),
    );
  }

  Widget _statusLine() {
    final failure = state.failure;
    String? text;
    IconData? icon;
    if (state.loading) {
      text = 'Mise à jour…';
    } else if (state.offline) {
      text = 'Hors ligne · ${FrenchDates.time(state.report!.fetchedAt)}';
      icon = Icons.cloud_off_rounded;
    } else if (failure != null && failure.isLocationProblem) {
      text = 'Position indisponible';
      icon = Icons.location_off_rounded;
    }
    if (text == null) return const SizedBox(height: 16);
    return Row(
      children: [
        if (state.loading)
          const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        else
          Icon(icon, size: 16, color: AppColors.sunYellow),
        const SizedBox(width: 6),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: AppText.body(12, color: Colors.white))),
      ],
    );
  }

  Widget _empty() {
    if (state.loading || state.failure == null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const WeatherIcon(WeatherIconType.sunCloud, size: 90),
          const SizedBox(height: 12),
          const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 12),
          Text('Toboo cherche la météo…', textAlign: TextAlign.center, style: AppText.body(15, color: Colors.white)),
        ],
      );
    }
    final kind = state.failure!.kind;
    final (icon, text) = switch (kind) {
      FailureKind.noNetwork => (Icons.wifi_off_rounded, 'Pas de connexion Internet.'),
      FailureKind.permissionDenied || FailureKind.permissionDeniedForever => (Icons.location_off_rounded, 'Position non autorisée.'),
      FailureKind.locationDisabled => (Icons.gps_off_rounded, 'La localisation est éteinte.'),
      FailureKind.needCity || FailureKind.cityNotFound => (Icons.travel_explore_rounded, 'Choisis ta ville !'),
      FailureKind.server || FailureKind.unknown => (Icons.cloud_off_rounded, 'La météo ne répond pas.'),
    };
    final fixLabel = switch (kind) {
      FailureKind.permissionDenied => 'Autoriser',
      FailureKind.permissionDeniedForever => 'Réglages',
      FailureKind.locationDisabled => 'Activer',
      _ => null,
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: Colors.white, size: 56),
        const SizedBox(height: 8),
        const TvText('OUPS !', size: 34, gradient: TvText.gold),
        const SizedBox(height: 6),
        Text(text, textAlign: TextAlign.center, style: AppText.body(14, color: Colors.white)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (fixLabel != null) PillButton(label: fixLabel, icon: Icons.my_location_rounded, onTap: () => onFixLocation(kind)),
            if (kind == FailureKind.noNetwork || kind == FailureKind.server || kind == FailureKind.unknown)
              PillButton(label: 'Réessayer', icon: Icons.refresh_rounded, onTap: onRetry),
            PillButton(label: 'Chercher', icon: Icons.search_rounded, onTap: onSearch),
          ],
        ),
      ],
    );
  }
}

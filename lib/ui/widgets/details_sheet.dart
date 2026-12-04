import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/french_dates.dart';
import '../../core/theme.dart';
import '../../data/models/settings.dart';
import '../../data/models/weather.dart';
import '../../domain/units.dart';
import '../../domain/weather_details.dart';
import '../../domain/weather_mapping.dart';
import '../sprites.dart';
import 'common.dart';
import 'tv_style.dart';
import 'weather_icon.dart';

/// Ouvre la fiche « La météo en détail » sur [hour] (une heure du jour
/// [dayIndex]). Toucher une case la fait expliquer par Toboo ([onExplain]).
Future<void> showDetailsSheet(
  BuildContext context, {
  required WeatherReport report,
  required int dayIndex,
  required HourlyForecast hour,
  required TempUnit unit,
  required ValueChanged<String> onExplain,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.navyShadow.withValues(alpha: 0.45),
    builder: (_) => DetailsSheet(
      report: report,
      dayIndex: dayIndex,
      initialHour: hour,
      unit: unit,
      onExplain: onExplain,
    ),
  );
}

class DetailsSheet extends StatefulWidget {
  const DetailsSheet({
    super.key,
    required this.report,
    required this.dayIndex,
    required this.initialHour,
    required this.unit,
    required this.onExplain,
    this.scrollable = true,
  });

  final WeatherReport report;
  final int dayIndex;
  final HourlyForecast initialHour;
  final TempUnit unit;
  final ValueChanged<String> onExplain;

  /// Faux dans les tests de rendu (fiche affichée en entier, sans tiroir).
  final bool scrollable;

  @override
  State<DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends State<DetailsSheet> {
  late final List<HourlyForecast> _hours = widget.report.hoursOf(widget.dayIndex);
  late int _index = max(0, _hours.indexWhere((h) => h.time == widget.initialHour.time));
  late final ScrollController _chips = ScrollController(initialScrollOffset: max(0, _index - 2) * 62.0);

  @override
  void dispose() {
    _chips.dispose();
    super.dispose();
  }

  HourlyForecast get _hour => _hours.isEmpty ? widget.initialHour : _hours[_index];

  DailyForecast? get _day {
    final days = widget.report.days;
    return widget.dayIndex < days.length ? days[widget.dayIndex] : null;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.scrollable) return _panel(null);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      minChildSize: 0.45,
      maxChildSize: 0.96,
      builder: (context, scroll) => _panel(scroll),
    );
  }

  Widget _panel(ScrollController? scroll) {
    final details = WeatherDetails(_hour, _day, widget.unit);
    final report = widget.report;
    final when = FrenchDates.capitalize(FrenchDates.relativeDay(_hour.time, report.current.time));
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.panelBlue, AppColors.seaBottom],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: Colors.white, width: 4),
      ),
      child: CustomScrollView(
        controller: scroll,
        shrinkWrap: !widget.scrollable,
        physics: widget.scrollable ? null : const NeverScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 46,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const GlossyPill(child: TvText('LA MÉTÉO EN DÉTAIL', size: 15, outlineWidth: 3.5)),
                      const Spacer(),
                      RoundButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Fermer',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TvText(report.city.name.toUpperCase(), size: 26, maxLines: 2),
                  const SizedBox(height: 2),
                  Text(
                    '$when, ${_hour.time.hour} h  ·  touche une case, Toboo t\'explique !',
                    style: AppText.body(13, color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          if (_hours.length > 1) SliverToBoxAdapter(child: _hourChips()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
              children: [
                for (final kind in DetailKind.values)
                  _DetailCard(
                    kind: kind,
                    details: details,
                    unit: widget.unit,
                    onTap: () => widget.onExplain(details.explain(kind)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hourChips() {
    return SizedBox(
      height: 70,
      child: ListView.builder(
        controller: _chips,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemExtent: 62,
        itemCount: _hours.length,
        itemBuilder: (context, i) {
          final h = _hours[i];
          final look = WeatherMapping.of(h.weatherCode, isDay: h.isDay, temperature: h.temperature);
          final selected = i == _index;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
            child: Semantics(
              button: true,
              selected: selected,
              label: '${h.time.hour} heures',
              child: Bouncy(
                onTap: () => setState(() => _index = i),
                child: GlossyPanel(
                  colors: selected ? const [AppColors.goldTop, AppColors.goldBottom] : const [Colors.white, AppColors.cardBottom],
                  radius: 16,
                  borderWidth: 2.5,
                  shadowDepth: 3,
                  gloss: 0,
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text('${h.time.hour}H', style: AppText.title(12, color: AppColors.navy)),
                      WeatherIcon(look.icon, size: 22, animated: false),
                      Text(Units.temp(h.temperature, widget.unit), style: AppText.title(13, color: AppColors.navy)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Une case : titre, valeur, commentaire et un petit dessin.
class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.kind, required this.details, required this.unit, required this.onTap});

  final DetailKind kind;
  final WeatherDetails details;
  final TempUnit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = details.hour;
    final known = details.has(kind);
    final (IconData icon, String title, String value, String label, Widget art) = switch (kind) {
      DetailKind.feels => (
          Icons.thermostat_rounded,
          'RESSENTI',
          Units.temp(details.feels, unit),
          '${details.feelsLabel} (${Units.temp(h.temperature, unit)})',
          CustomPaint(painter: _ThermoPainter(details.feels)),
        ),
      DetailKind.humidity => (
          Icons.water_drop_rounded,
          'HUMIDITÉ',
          '${h.humidity ?? 0} %',
          WeatherDetails.humidityLabel(h.humidity ?? 0),
          _WavingDrop(level: (h.humidity ?? 0) / 100),
        ),
      DetailKind.wind => (
          Icons.air_rounded,
          'VENT',
          Units.wind(h.windSpeed ?? 0),
          '${WeatherDetails.windLabel(h.windSpeed ?? 0)}'
              '${h.windDirection == null || (h.windSpeed ?? 0) < 2 ? '' : ', ${WeatherDetails.directionShort(h.windDirection!)}'}',
          CustomPaint(painter: _CompassPainter(h.windDirection, h.windSpeed ?? 0)),
        ),
      DetailKind.pressure => (
          Icons.speed_rounded,
          'PRESSION',
          '${(h.pressure ?? 0).round()} hPa',
          WeatherDetails.pressureLabel(h.pressure ?? 1013),
          CustomPaint(painter: _GaugePainter(h.pressure ?? 1013)),
        ),
      DetailKind.sun => (
          Icons.wb_twilight_rounded,
          'SOLEIL',
          details.day?.daylightSeconds == null ? '' : WeatherDetails.duration(details.day!.daylightSeconds!),
          'de jour',
          CustomPaint(painter: _SunArcPainter(details.day?.sunrise, details.day?.sunset, details.sunProgress)),
        ),
      DetailKind.uv => (
          Icons.wb_sunny_rounded,
          'INDICE UV',
          '${(h.uvIndex ?? 0).round()}',
          WeatherDetails.uvLabel(h.uvIndex ?? 0),
          CustomPaint(painter: _UvPainter(h.uvIndex ?? 0)),
        ),
      DetailKind.visibility => (
          Icons.visibility_rounded,
          'VISIBILITÉ',
          WeatherDetails.visibilityText(h.visibility ?? 0),
          WeatherDetails.visibilityLabel(h.visibility ?? 0),
          CustomPaint(painter: _HillsPainter(h.visibility ?? 0)),
        ),
      DetailKind.air => (
          Icons.eco_rounded,
          "QUALITÉ DE L'AIR",
          '${h.airQuality ?? 0}',
          WeatherDetails.airLabel(h.airQuality ?? 0),
          CustomPaint(painter: _SmileyPainter(h.airQuality ?? 0)),
        ),
      DetailKind.rain => (
          Icons.umbrella_rounded,
          'PLUIE',
          '${h.precipitationProbability ?? 0} %',
          (h.precipitation ?? 0) >= 0.1
              ? WeatherDetails.mm(h.precipitation!)
              : (h.precipitationProbability ?? 0) >= 30
                  ? "Risque d'averse"
                  : 'Pas une goutte',
          CustomPaint(painter: _RainPainter(h.precipitationProbability ?? 0)),
        ),
      DetailKind.clouds => (
          Icons.cloud_rounded,
          'NUAGES',
          '${h.cloudCover ?? 0} %',
          WeatherDetails.cloudLabel(h.cloudCover ?? 0),
          CustomPaint(painter: _CloudsPainter(h.cloudCover ?? 0, h.isDay)),
        ),
    };
    return Semantics(
      button: true,
      label: known ? '$title, $value, $label' : '$title, pas encore connu',
      child: Bouncy(
        onTap: onTap,
        child: WhiteCard(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: AppColors.panelBlue),
                  const SizedBox(width: 4),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(title, style: AppText.title(14, color: AppColors.navy)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (known) ...[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: TvText(value, size: 26, outlineWidth: 4, shadow: false),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(12.5, color: AppColors.inkSoft, weight: 600),
                ),
                const SizedBox(height: 4),
                Expanded(child: SizedBox(width: double.infinity, child: art)),
              ] else
                Expanded(
                  child: Center(
                    child: Text(
                      'Pas encore connu',
                      textAlign: TextAlign.center,
                      style: AppText.title(13, color: AppColors.inkSoft, weight: 600),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Dessins
const _outline = AppColors.navy;

Paint _stroke(double w, [Color c = _outline]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

void _label(Canvas canvas, String text, Offset at, {double size = 11, Color color = AppColors.inkSoft, bool center = true}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: AppText.title(size, color: color, weight: 650)),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center ? at - Offset(tp.width / 2, tp.height / 2) : at);
}

/// Thermomètre rempli selon le ressenti (bleu quand il fait froid, rouge
/// quand il fait chaud).
class _ThermoPainter extends CustomPainter {
  _ThermoPainter(this.celsius);

  final double celsius;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cx = size.width / 2;
    final tube = (h * 0.16).clamp(8.0, 16.0);
    final bulb = tube * 0.95;
    final top = h * 0.06, bottom = h - bulb * 2 - 4;
    final level = ((celsius + 15) / 55).clamp(0.06, 1.0);
    final color = celsius < 15
        ? Color.lerp(const Color(0xFF4FB8FF), AppColors.goldBottom, ((celsius + 5) / 20).clamp(0.0, 1.0))!
        : Color.lerp(AppColors.goldBottom, const Color(0xFFFF5A36), ((celsius - 15) / 15).clamp(0.0, 1.0))!;
    final body = RRect.fromLTRBR(cx - tube / 2, top, cx + tube / 2, bottom + bulb, Radius.circular(tube / 2));
    final bulbCenter = Offset(cx, bottom + bulb);
    final shape = Path()
      ..addRRect(body)
      ..addOval(Rect.fromCircle(center: bulbCenter, radius: bulb));
    canvas.drawPath(shape, _stroke(5));
    canvas.drawPath(shape, Paint()..color = Colors.white);
    final fillTop = bottom - (bottom - top) * level;
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(Rect.fromLTRB(cx - bulb, fillTop, cx + bulb, h), Paint()..color = color);
    canvas.restore();
    canvas.drawCircle(bulbCenter - Offset(bulb * 0.35, bulb * 0.35), bulb * 0.25, Paint()..color = Colors.white70);
    for (var i = 0; i <= 4; i++) {
      final y = top + tube / 2 + (bottom - top - tube / 2) * i / 4;
      canvas.drawLine(Offset(cx + tube / 2 + 4, y), Offset(cx + tube / 2 + (i.isEven ? 12 : 8), y), _stroke(2, AppColors.inkSoft));
    }
  }

  @override
  bool shouldRepaint(_ThermoPainter old) => old.celsius != celsius;
}

/// Goutte qui se remplit selon l'humidité, avec une vaguelette qui bouge.
class _WavingDrop extends StatefulWidget {
  const _WavingDrop({required this.level});

  final double level;

  @override
  State<_WavingDrop> createState() => _WavingDropState();
}

class _WavingDropState extends State<_WavingDrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _DropPainter(widget.level, _c.value)),
      );
}

class _DropPainter extends CustomPainter {
  _DropPainter(this.level, this.t);

  final double level;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 6;
    final r = min(size.width * 0.3, h * 0.36);
    final cx = size.width / 2, cy = 3 + h - r, top = 3.0;
    final drop = Path()
      ..moveTo(cx, top)
      ..quadraticBezierTo(cx + r * 0.25, cy - r * 1.1, cx + r, cy)
      ..arcToPoint(Offset(cx - r, cy), radius: Radius.circular(r))
      ..quadraticBezierTo(cx - r * 0.25, cy - r * 1.1, cx, top)
      ..close();
    canvas.drawPath(drop, _stroke(5));
    canvas.drawPath(drop, Paint()..color = const Color(0xFFEAF6FF));
    final waterTop = cy + r - (cy + r - top) * level.clamp(0.0, 1.0);
    final water = Path()..moveTo(cx - r * 1.2, waterTop);
    for (var x = -1.2; x <= 1.2; x += 0.1) {
      water.lineTo(cx + x * r, waterTop + sin((x * 3 + t * 2 * pi)) * r * 0.07);
    }
    water
      ..lineTo(cx + r * 1.2, cy + r + 2)
      ..lineTo(cx - r * 1.2, cy + r + 2)
      ..close();
    canvas.save();
    canvas.clipPath(drop);
    canvas.drawPath(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.rainBlue, AppColors.panelBlue],
        ).createShader(Rect.fromLTRB(0, waterTop, size.width, cy + r)),
    );
    canvas.restore();
    canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.4, cy - r * 0.25), width: r * 0.3, height: r * 0.5), Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.level != level || old.t != t;
}

/// Boussole : la flèche montre où le vent pousse les nuages.
class _CompassPainter extends CustomPainter {
  _CompassPainter(this.direction, this.speed);

  final int? direction;
  final double speed;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 - 3;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFEAF6FF));
    canvas.drawCircle(c, r, _stroke(3.5));
    canvas.drawCircle(c, r * 0.6, _stroke(1.5, AppColors.rainBlue));
    for (var i = 1; i < 8; i += 2) {
      final a = i * pi / 4;
      final d = Offset(sin(a), -cos(a));
      canvas.drawLine(c + d * r * 0.88, c + d * r * 0.72, _stroke(2, AppColors.inkSoft));
    }
    const letters = ['N', 'E', 'S', 'O'];
    for (var i = 0; i < 4; i++) {
      final a = i * pi / 2;
      _label(canvas, letters[i], c + Offset(sin(a), -cos(a)) * r * 0.8,
          size: (r * 0.26).clamp(9.0, 14.0), color: i == 0 ? AppColors.danger : AppColors.inkSoft);
    }
    if (direction == null || speed < 2) {
      canvas.drawCircle(c, 5, Paint()..color = AppColors.sunOrange);
      canvas.drawCircle(c, 5, _stroke(2));
      return;
    }
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate((direction! + 180) * pi / 180);
    final len = r * 0.58, w = r * 0.17;
    final arrow = Path()
      ..moveTo(0, -len)
      ..lineTo(w * 1.3, -len + w * 2.2)
      ..lineTo(w * 0.45, -len + w * 2.0)
      ..lineTo(w * 0.45, len * 0.75)
      ..lineTo(-w * 0.45, len * 0.75)
      ..lineTo(-w * 0.45, -len + w * 2.0)
      ..lineTo(-w * 1.3, -len + w * 2.2)
      ..close();
    canvas.drawPath(arrow, _stroke(4));
    canvas.drawPath(
      arrow,
      Paint()
        ..shader = const LinearGradient(colors: [AppColors.goldTop, AppColors.goldBottom])
            .createShader(Rect.fromLTRB(-w, -len, w, len)),
    );
    canvas.restore();
    canvas.drawCircle(c, 4, Paint()..color = Colors.white);
    canvas.drawCircle(c, 4, _stroke(2));
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.direction != direction || old.speed != speed;
}

/// Cadran de pression : aiguille de « basse » à « haute ».
class _GaugePainter extends CustomPainter {
  _GaugePainter(this.hpa);

  final double hpa;

  @override
  void paint(Canvas canvas, Size size) {
    final r = min(size.width / 2 - 22, size.height - 22);
    final c = Offset(size.width / 2, size.height - 14);
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, pi, pi, false, _stroke(15));
    canvas.drawArc(
      rect,
      pi,
      pi,
      false,
      _stroke(10, Colors.white)
        ..shader = const SweepGradient(
          startAngle: pi,
          endAngle: 2 * pi,
          colors: [Color(0xFF4FB8FF), Color(0xFF6CD34B), AppColors.sunYellow, AppColors.sunOrange],
        ).createShader(rect),
    );
    final v = ((hpa - 970) / 80).clamp(0.0, 1.0);
    final a = pi + v * pi;
    final tip = c + Offset(cos(a), sin(a)) * (r - 4);
    canvas.drawLine(c, tip, _stroke(5));
    canvas.drawLine(c, tip, _stroke(2.5, AppColors.danger));
    canvas.drawCircle(c, 6, Paint()..color = AppColors.sunYellow);
    canvas.drawCircle(c, 6, _stroke(2.5));
    _label(canvas, 'BASSE', Offset(c.dx - r, c.dy + 15), size: 9);
    _label(canvas, 'HAUTE', Offset(c.dx + r, c.dy + 15), size: 9);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.hpa != hpa;
}

/// Course du soleil : lever à gauche, coucher à droite, soleil à l'heure
/// choisie (la lune quand il fait nuit).
class _SunArcPainter extends CustomPainter {
  _SunArcPainter(this.sunrise, this.sunset, this.progress);

  final DateTime? sunrise;
  final DateTime? sunset;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final horizon = size.height * 0.68;
    final x0 = 10.0, x1 = size.width - 10;
    final peak = size.height * 0.1;
    Offset at(double p) => Offset(x0 + (x1 - x0) * p, horizon - sin(p * pi) * (horizon - peak));
    final arc = Path()..moveTo(x0, horizon);
    for (var p = 0.02; p <= 1.0001; p += 0.02) {
      arc.lineTo(at(p).dx, at(p).dy);
    }
    final p = progress;
    if (p != null) {
      final done = Path()..moveTo(x0, horizon);
      for (var q = 0.0; q <= p; q += 0.02) {
        done.lineTo(at(q).dx, at(q).dy);
      }
      done
        ..lineTo(at(p).dx, at(p).dy)
        ..lineTo(at(p).dx, horizon)
        ..close();
      canvas.drawPath(
        done,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.sunYellow.withValues(alpha: 0.55), AppColors.sunYellow.withValues(alpha: 0.05)],
          ).createShader(Rect.fromLTRB(0, peak, size.width, horizon)),
      );
    }
    canvas.drawPath(arc, _stroke(3, AppColors.sunOrange));
    for (var x = 2.0; x < size.width - 2; x += 8) {
      canvas.drawLine(Offset(x, horizon), Offset(x + 4, horizon), _stroke(2, AppColors.inkSoft));
    }
    if (p != null) {
      final s = at(p);
      final w = size.height * 0.42;
      Sprites.draw(canvas, 'sun_rays', s, w * 1.5);
      if (!Sprites.draw(canvas, 'sun_core', s, w)) {
        canvas.drawCircle(s, w / 3, Paint()..color = AppColors.sunYellow);
      }
    } else {
      final m = Offset(size.width / 2, horizon - size.height * 0.2);
      if (!Sprites.draw(canvas, 'moon', m, size.height * 0.36)) {
        canvas.drawCircle(m, 8, Paint()..color = AppColors.goldTop);
      }
    }
    if (sunrise != null && sunset != null) {
      _label(canvas, WeatherDetails.clock(sunrise!), Offset(x0 + 2, horizon + 6), center: false, size: 11);
      final tp = TextPainter(
        text: TextSpan(text: WeatherDetails.clock(sunset!), style: AppText.title(11, color: AppColors.inkSoft, weight: 650)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x1 - tp.width - 2, horizon + 6));
    }
  }

  @override
  bool shouldRepaint(_SunArcPainter old) => old.progress != progress || old.sunrise != sunrise || old.sunset != sunset;
}

/// Barre UV arc-en-ciel avec un soleil qui grossit avec l'indice.
class _UvPainter extends CustomPainter {
  _UvPainter(this.uv);

  final double uv;

  static const _colors = [Color(0xFF6CD34B), AppColors.sunYellow, AppColors.sunOrange, AppColors.danger, Color(0xFF9B4DCA)];

  @override
  void paint(Canvas canvas, Size size) {
    final barH = 12.0;
    final bar = RRect.fromLTRBR(6, size.height - barH - 4, size.width - 6, size.height - 4, const Radius.circular(6));
    canvas.drawRRect(bar.inflate(2), Paint()..color = _outline);
    canvas.drawRRect(
      bar,
      Paint()..shader = const LinearGradient(colors: _colors).createShader(bar.outerRect),
    );
    final v = (uv / 11).clamp(0.0, 1.0);
    final mx = bar.left + bar.width * v;
    canvas.drawCircle(Offset(mx, bar.center.dy), 8, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(mx, bar.center.dy), 8, _stroke(3));
    final space = size.height - barH - 12;
    final w = space * (0.55 + 0.45 * v);
    final c = Offset(size.width / 2, space / 2 + 2);
    if (uv >= 0.5) Sprites.draw(canvas, 'sun_rays', c, w * 1.4, rotation: v);
    if (!Sprites.draw(canvas, 'sun_core', c, w, opacity: uv < 0.5 ? 0.35 : 1)) {
      canvas.drawCircle(c, w / 3, Paint()..color = AppColors.sunYellow);
    }
  }

  @override
  bool shouldRepaint(_UvPainter old) => old.uv != uv;
}

/// Collines qui disparaissent dans la brume quand on voit mal.
class _HillsPainter extends CustomPainter {
  _HillsPainter(this.meters);

  final double meters;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final clip = RRect.fromLTRBR(0, 0, w, h, const Radius.circular(12));
    canvas.save();
    canvas.clipRRect(clip);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8FD4FF), Color(0xFFDDF2FF)],
        ).createShader(Offset.zero & size),
    );
    void hill(double y, double amp, double phase, Color color, double alpha) {
      final p = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 4) {
        p.lineTo(x, y - sin(x / w * pi * 1.6 + phase) * amp);
      }
      p
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(p, Paint()..color = color.withValues(alpha: alpha));
    }

    final far = (meters / 20000).clamp(0.0, 1.0), mid = (meters / 6000).clamp(0.0, 1.0);
    hill(h * 0.45, h * 0.14, 0.4, const Color(0xFF7C9CC8), far);
    hill(h * 0.62, h * 0.12, 2.2, const Color(0xFF5FB860), mid);
    hill(h * 0.82, h * 0.08, 4.0, const Color(0xFF3E9B45), 1);
    final fog = (1 - meters / 15000).clamp(0.0, 0.8);
    if (fog > 0) canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: fog));
    canvas.restore();
    canvas.drawRRect(clip, _stroke(3));
  }

  @override
  bool shouldRepaint(_HillsPainter old) => old.meters != meters;
}

/// Frimousse : grand sourire quand l'air est propre, grimace sinon.
class _SmileyPainter extends CustomPainter {
  _SmileyPainter(this.aqi);

  final int aqi;

  static Color colorOf(int aqi) => aqi < 20
      ? const Color(0xFF4FD8C4)
      : aqi < 40
          ? const Color(0xFF6CD34B)
          : aqi < 60
              ? AppColors.sunYellow
              : aqi < 80
                  ? AppColors.sunOrange
                  : AppColors.danger;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 - 3;
    canvas.drawCircle(c, r, Paint()..color = colorOf(aqi));
    canvas.drawCircle(c - Offset(r * 0.25, r * 0.3), r * 0.35, Paint()..color = Colors.white24);
    canvas.drawCircle(c, r, _stroke(3.5));
    for (final dx in [-0.33, 0.33]) {
      canvas.drawOval(Rect.fromCenter(center: c + Offset(dx * r, -r * 0.2), width: r * 0.16, height: r * 0.26), Paint()..color = _outline);
    }
    // courbure de la bouche : +1 grand sourire, -1 grimace
    final mood = (1 - aqi / 50).clamp(-1.0, 1.0);
    final y = c.dy + r * 0.32;
    final mouth = Path()
      ..moveTo(c.dx - r * 0.4, y)
      ..quadraticBezierTo(c.dx, y + mood * r * 0.38, c.dx + r * 0.4, y);
    canvas.drawPath(mouth, _stroke(3.5));
  }

  @override
  bool shouldRepaint(_SmileyPainter old) => old.aqi != aqi;
}

/// Nuage et gouttes : plus le risque est grand, plus il y a de gouttes.
class _RainPainter extends CustomPainter {
  _RainPainter(this.chance);

  final int chance;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cloudW = min(w * 0.7, size.height * 1.1);
    final cloud = Offset(w / 2, size.height * 0.3);
    final drops = (chance / 20).ceil().clamp(0, 5);
    const xs = [-0.3, 0.15, -0.05, 0.32, -0.42];
    const ys = [0.62, 0.7, 0.88, 0.86, 0.9];
    for (var i = 0; i < drops; i++) {
      Sprites.draw(canvas, 'drop', Offset(w / 2 + xs[i] * cloudW, size.height * ys[i]), cloudW * 0.14);
    }
    if (!Sprites.draw(canvas, chance >= 50 ? 'cloud_grey' : 'cloud', cloud, cloudW)) {
      canvas.drawCircle(cloud, cloudW / 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_RainPainter old) => old.chance != chance;
}

/// Soleil (ou lune) plus ou moins caché par les nuages.
class _CloudsPainter extends CustomPainter {
  _CloudsPainter(this.cover, this.isDay);

  final int cover;
  final bool isDay;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final star = Offset(w * 0.62, h * 0.38);
    final s = min(w * 0.5, h * 0.8);
    if (isDay) {
      Sprites.draw(canvas, 'sun_rays', star, s * 1.3);
      Sprites.draw(canvas, 'sun_core', star, s * 0.8);
    } else {
      Sprites.draw(canvas, 'moon', star, s * 0.8);
    }
    final grey = cover >= 75;
    final n = (cover / 25).ceil().clamp(0, 4);
    const spots = [(0.38, 0.62, 0.62), (0.7, 0.68, 0.55), (0.55, 0.42, 0.6), (0.3, 0.35, 0.5)];
    for (var i = 0; i < n; i++) {
      final (x, y, k) = spots[i];
      Sprites.draw(canvas, grey ? 'cloud_grey' : (i.isEven ? 'cloud' : 'cloud_b'), Offset(w * x, h * y), s * k * 1.5);
    }
  }

  @override
  bool shouldRepaint(_CloudsPainter old) => old.cover != cover || old.isDay != isDay;
}

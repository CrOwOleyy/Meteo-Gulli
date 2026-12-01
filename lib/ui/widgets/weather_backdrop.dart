import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/france_geo.dart';
import '../../core/theme.dart';
import '../../domain/weather_mapping.dart';
import '../sprites.dart';
import 'sparkles.dart';

/// Fond d'écran façon plateau météo télé : dégradé bleu mer, grande carte
/// de France orange doux, paillettes, et décor animé selon la météo
/// (soleil, nuages, pluie, neige, orage, étoiles).
class WeatherBackdrop extends StatefulWidget {
  const WeatherBackdrop({super.key, required this.decor, this.night = false, required this.child});

  final Decor decor;
  final bool night;
  final Widget child;

  @override
  State<WeatherBackdrop> createState() => _WeatherBackdropState();
}

class _WeatherBackdropState extends State<WeatherBackdrop> with SingleTickerProviderStateMixin {
  // Le contrôleur ne sert qu'à redessiner ; le temps vient d'un chronomètre
  // continu pour éviter tout saut quand l'animation reboucle.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 10))
    ..repeat();
  final _watch = Stopwatch()..start();
  final _particles = _Particles(Random(7));

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.night || widget.decor == Decor.stars;
    final storm = widget.decor == Decor.storm;
    final colors = dark
        ? const [AppColors.nightTop, AppColors.nightBottom]
        : storm
            ? const [AppColors.stormTop, AppColors.stormBottom]
            : const [AppColors.seaTop, AppColors.seaBottom];
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 900),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
          ),
        ),
        // halo clair en haut, comme un éclairage de plateau
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -1.1),
              radius: 1.1,
              colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
            ),
          ),
        ),
        RepaintBoundary(child: CustomPaint(painter: _MapPainter(dark: dark))),
        SparkleLayer(intensity: dark ? 1.3 : 0.75),
        RepaintBoundary(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 900),
            child: CustomPaint(
              key: ValueKey(widget.decor),
              painter: _DecorPainter(widget.decor, _clock, _watch, _particles),
              size: Size.infinite,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Grande carte de France stylisée, orange doux, liseré blanc.
class _MapPainter extends CustomPainter {
  const _MapPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final box = Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 1.15, height: w * 1.15);
    final france = FranceGeo.path(box);
    canvas.drawPath(france.shift(const Offset(0, 8)), Paint()..color = AppColors.navyShadow.withValues(alpha: 0.18));
    canvas.drawPath(
      france,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.mapOrange.withValues(alpha: dark ? 0.25 : 0.5),
            const Color(0xFFFF9452).withValues(alpha: dark ? 0.2 : 0.42),
          ],
        ).createShader(box),
    );
    canvas.drawPath(
      france,
      Paint()
        ..color = Colors.white.withValues(alpha: dark ? 0.25 : 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
    // parallèles et méridiens très discrets
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var i = 1; i < 6; i++) {
      canvas.drawLine(Offset(0, h * i / 6), Offset(w, h * i / 6), grid);
    }
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(w * i / 4, 0), Offset(w * i / 4, h), grid);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.dark != dark;
}

class _Particles {
  _Particles(Random r)
      : drops = List.generate(90, (_) => [r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 0.5]),
        flakes = List.generate(70, (_) => [r.nextDouble(), r.nextDouble(), 0.3 + r.nextDouble() * 0.5, r.nextDouble() * 6]),
        stars = List.generate(80, (_) => [r.nextDouble(), r.nextDouble() * 0.75, 0.8 + r.nextDouble() * 1.8, r.nextDouble() * 6]),
        clouds = List.generate(6, (i) => [r.nextDouble(), 0.05 + i * 0.14 + r.nextDouble() * 0.05, 0.6 + r.nextDouble() * 0.6]);

  final List<List<double>> drops; // x, y, vitesse
  final List<List<double>> flakes; // x, y, vitesse, phase
  final List<List<double>> stars; // x, y, rayon, phase
  final List<List<double>> clouds; // x, y, échelle
}

class _DecorPainter extends CustomPainter {
  _DecorPainter(this.decor, Animation<double> clock, this.watch, this.p) : super(repaint: clock);

  final Decor decor;
  final Stopwatch watch;
  final _Particles p;

  double get _sec => watch.elapsedMilliseconds / 1000;

  @override
  void paint(Canvas canvas, Size size) {
    switch (decor) {
      case Decor.sun:
        _sun(canvas, size);
        _clouds(canvas, size, count: 2, opacity: 0.8);
      case Decor.clouds:
        _clouds(canvas, size, count: 6, opacity: 0.85);
      case Decor.rain:
        _clouds(canvas, size, count: 4, opacity: 0.8, grey: true);
        _rain(canvas, size, 90);
      case Decor.snow:
        _clouds(canvas, size, count: 3, opacity: 0.75);
        _snow(canvas, size);
      case Decor.storm:
        _clouds(canvas, size, count: 5, opacity: 0.85, sprite: 'cloud_dark');
        _rain(canvas, size, 60);
        _lightning(canvas, size);
      case Decor.stars:
        _stars(canvas, size);
    }
  }

  void _sun(Canvas c, Size s) {
    // En haut à gauche : ses rayons dépassent autour du titre et se devinent
    // à travers le panneau bleu translucide.
    final center = Offset(s.width * 0.14, s.height * 0.09);
    final r = s.shortestSide * 0.22;
    final pulse = 1 + 0.07 * sin(_sec * 2 * pi / 2.6);
    c.drawCircle(center, r * 2.4 * pulse, Paint()..color = AppColors.sunYellow.withValues(alpha: 0.14));
    // Soleil 3D : rayons qui tournent, cœur qui pulse.
    if (Sprites.get('sun_core') != null) {
      final corner = Offset(s.width * 0.04, s.height * 0.03);
      Sprites.draw(c, 'sun_rays', corner, r * 2.9, rotation: _sec * 0.12, opacity: 0.75);
      Sprites.draw(c, 'sun_core', corner, r * 2.9 * pulse, opacity: 0.9);
      return;
    }
    final rays = Paint()..color = AppColors.sunYellow.withValues(alpha: 0.45);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + _sec * 0.12;
      final path = Path()
        ..moveTo(center.dx + cos(a - 0.12) * r * 1.1, center.dy + sin(a - 0.12) * r * 1.1)
        ..lineTo(center.dx + cos(a) * r * 1.95 * pulse, center.dy + sin(a) * r * 1.95 * pulse)
        ..lineTo(center.dx + cos(a + 0.12) * r * 1.1, center.dy + sin(a + 0.12) * r * 1.1)
        ..close();
      c.drawPath(path, rays);
    }
    c.drawCircle(
      center,
      r * pulse,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFF6B0).withValues(alpha: 0.85),
          AppColors.sunYellow.withValues(alpha: 0.7),
          AppColors.sunOrange.withValues(alpha: 0.55),
        ]).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  void _clouds(Canvas c, Size s, {required int count, required double opacity, bool grey = false, String? sprite}) {
    for (var i = 0; i < count; i++) {
      final cl = p.clouds[i];
      final width = cl[2] * s.width * 0.42;
      final span = s.width + width * 2;
      final x = (cl[0] * span + _sec * (6 + 9 * cl[2])) % span - width;
      final name = sprite ?? (grey ? 'cloud_grey' : (i.isEven ? 'cloud' : 'cloud_b'));
      paintFluffyCloud(c, Offset(x, cl[1] * s.height), width, opacity: opacity, sprite: name);
    }
  }

  void _rain(Canvas c, Size s, int count) {
    final paint = Paint()
      ..color = AppColors.rainBlue.withValues(alpha: 0.6)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final d = p.drops[i];
      final speed = d[2] * s.height * 0.9;
      final y = (d[1] * (s.height + 40) + _sec * speed) % (s.height + 40) - 20;
      final x = d[0] * s.width;
      final len = 12 + d[2] * 10;
      c.drawLine(Offset(x, y), Offset(x - len * 0.18, y + len), paint);
    }
  }

  void _snow(Canvas c, Size s) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.9);
    for (final f in p.flakes) {
      final speed = f[2] * s.height * 0.12;
      final y = (f[1] * (s.height + 20) + _sec * speed) % (s.height + 20) - 10;
      final x = f[0] * s.width + sin(_sec * 0.9 + f[3]) * 18;
      c.drawCircle(Offset(x, y), 2 + f[2] * 3.5, paint);
    }
  }

  void _lightning(Canvas c, Size s) {
    final phase = _sec % 6;
    final flash = phase < 0.12 || (phase > 0.25 && phase < 0.33);
    if (!flash) return;
    c.drawRect(Offset.zero & s, Paint()..color = Colors.white.withValues(alpha: 0.14));
    final x = s.width * (0.2 + 0.6 * ((_sec ~/ 6) * 0.37 % 1));
    final bolt = Path()
      ..moveTo(x, s.height * 0.05)
      ..lineTo(x - 18, s.height * 0.16)
      ..lineTo(x + 6, s.height * 0.16)
      ..lineTo(x - 14, s.height * 0.28);
    c.drawPath(
      bolt,
      Paint()
        ..color = const Color(0xCCFFF6B0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _stars(Canvas c, Size s) {
    for (final st in p.stars) {
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(_sec * 1.6 + st[3]));
      c.drawCircle(
        Offset(st[0] * s.width, st[1] * s.height),
        st[2],
        Paint()..color = Colors.white.withValues(alpha: twinkle),
      );
    }
    final center = Offset(s.width * 0.82, s.height * 0.1);
    final r = s.shortestSide * 0.09;
    c.drawCircle(center, r * 2, Paint()..color = const Color(0x22FFF1A8));
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
      Path()..addOval(Rect.fromCircle(center: center.translate(r * 0.45, -r * 0.3), radius: r * 0.85)),
    );
    c.drawPath(moon, Paint()..color = const Color(0xFFFFF1A8));
  }

  @override
  bool shouldRepaint(_DecorPainter old) => old.decor != decor;
}

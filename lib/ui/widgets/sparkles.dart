import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../sprites.dart';

/// Paillettes façon plateau télé : halos lumineux flous (bokeh) qui montent
/// doucement et étoiles à 4 branches qui scintillent.
class SparkleLayer extends StatefulWidget {
  const SparkleLayer({super.key, this.bokeh = 26, this.stars = 18, this.intensity = 1.0, this.seed = 11});

  final int bokeh;
  final int stars;

  /// 0 = invisible, 1 = normal, plus = plus brillant (intro, nuit).
  final double intensity;
  final int seed;

  @override
  State<SparkleLayer> createState() => _SparkleLayerState();
}

class _SparkleLayerState extends State<SparkleLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 10))
    ..repeat();
  final _watch = Stopwatch()..start();
  late final Random _r = Random(widget.seed);
  late final _bokeh = List.generate(widget.bokeh, (_) => [_r.nextDouble(), _r.nextDouble(), 4 + _r.nextDouble() * 16, _r.nextDouble() * 6, 0.3 + _r.nextDouble()]);
  late final _stars = List.generate(widget.stars, (_) => [_r.nextDouble(), _r.nextDouble(), 4 + _r.nextDouble() * 8, _r.nextDouble() * 6]);

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _SparklePainter(_clock, _watch, _bokeh, _stars, widget.intensity),
          ),
        ),
      );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(Animation<double> clock, this.watch, this.bokeh, this.stars, this.intensity) : super(repaint: clock);

  final Stopwatch watch;
  final List<List<double>> bokeh;
  final List<List<double>> stars;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (intensity <= 0) return;
    final t = watch.elapsedMilliseconds / 1000;
    for (final b in bokeh) {
      final r = b[2];
      final y = ((b[1] - t * 0.012 * b[4]) % 1.0) * (size.height + 2 * r) - r;
      final x = b[0] * size.width + sin(t * 0.4 + b[3]) * 10;
      final a = (0.12 + 0.25 * (0.5 + 0.5 * sin(t * 1.3 + b[3]))) * intensity;
      final c = Offset(x, y);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Colors.white.withValues(alpha: a.clamp(0, 1)),
            Colors.white.withValues(alpha: (a * 0.4).clamp(0, 1)),
            Colors.white.withValues(alpha: 0),
          ], stops: const [0, 0.45, 1]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    for (final s in stars) {
      final tw = 0.5 + 0.5 * sin(t * 2.4 + s[3]);
      final r = s[2] * (0.4 + 0.6 * tw);
      final c = Offset(s[0] * size.width, s[1] * size.height);
      final path = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: ((0.25 + 0.75 * tw) * intensity).clamp(0, 1)));
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.intensity != intensity;
}

/// Dessine un nuage moelleux centré sur [c] : le rendu 3D si disponible
/// ([sprite] : cloud, cloud_b, cloud_grey, cloud_dark), sinon une version
/// dessinée.
void paintFluffyCloud(Canvas canvas, Offset c, double width, {double opacity = 1, bool grey = false, String? sprite}) {
  final name = sprite ?? (grey ? 'cloud_grey' : 'cloud');
  if (Sprites.draw(canvas, name, Offset(c.dx, c.dy - width * 0.06), width * 1.05, opacity: opacity)) return;
  final w = width;
  final balls = [
    (Offset(c.dx - w * 0.32, c.dy + w * 0.02), w * 0.2),
    (Offset(c.dx - w * 0.12, c.dy - w * 0.1), w * 0.26),
    (Offset(c.dx + w * 0.14, c.dy - w * 0.06), w * 0.24),
    (Offset(c.dx + w * 0.34, c.dy + w * 0.04), w * 0.17),
  ];
  final path = Path();
  for (final (o, r) in balls) {
    path.addOval(Rect.fromCircle(center: o, radius: r));
  }
  path.addRRect(RRect.fromLTRBR(c.dx - w * 0.48, c.dy, c.dx + w * 0.48, c.dy + w * 0.2, Radius.circular(w * 0.1)));
  final top = grey ? const Color(0xFFD7DFEA) : Colors.white;
  final bottom = grey ? const Color(0xFF8E9DB4) : const Color(0xFFC9E2F7);
  canvas.drawPath(
    path.shift(Offset(0, w * 0.04)),
    Paint()..color = const Color(0xFF0B2F6B).withValues(alpha: 0.12 * opacity),
  );
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top.withValues(alpha: opacity), bottom.withValues(alpha: opacity)],
      ).createShader(Rect.fromLTRB(c.dx - w / 2, c.dy - w * 0.36, c.dx + w / 2, c.dy + w * 0.2)),
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(c.dx - w * 0.14, c.dy - w * 0.22), width: w * 0.2, height: w * 0.09),
    Paint()..color = Colors.white.withValues(alpha: 0.7 * opacity),
  );
}

/// Tapis de nuages qui ondule doucement (sol de l'intro et du panneau de Toboo).
class CloudFloor extends StatefulWidget {
  const CloudFloor({super.key, this.height = 90});

  final double height;

  @override
  State<CloudFloor> createState() => _CloudFloorState();
}

class _CloudFloorState extends State<CloudFloor> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 10))
    ..repeat();
  final _watch = Stopwatch()..start();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: RepaintBoundary(child: CustomPaint(painter: _FloorPainter(_clock, _watch))),
        ),
      );
}

class _FloorPainter extends CustomPainter {
  _FloorPainter(Animation<double> clock, this.watch) : super(repaint: clock);

  final Stopwatch watch;

  @override
  void paint(Canvas canvas, Size size) {
    final t = watch.elapsedMilliseconds / 1000;
    final h = size.height;
    // rangée arrière, plus bleutée
    for (var i = 0; i < 5; i++) {
      final x = size.width * (i / 4) + sin(t * 0.5 + i) * 6;
      paintFluffyCloud(canvas, Offset(x, h * 0.45 + cos(t * 0.6 + i) * 3), size.width * 0.42,
          opacity: 0.85, sprite: i.isEven ? 'cloud_b' : 'cloud_grey');
    }
    // rangée avant
    for (var i = 0; i < 4; i++) {
      final x = size.width * ((i + 0.5) / 4) + sin(t * 0.7 + i * 2) * 5;
      paintFluffyCloud(canvas, Offset(x, h * 0.72 + sin(t * 0.5 + i) * 2), size.width * 0.5,
          sprite: i.isEven ? 'cloud' : 'cloud_b');
    }
    canvas.drawRect(Rect.fromLTRB(0, h * 0.85, size.width, h), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_FloorPainter old) => false;
}

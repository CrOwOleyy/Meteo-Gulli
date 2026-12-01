import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/weather_mapping.dart';
import '../sprites.dart';

/// Icône météo en 3D (rendus Blender) animée : les rayons du soleil
/// tournent, les nuages flottent, la pluie et la neige tombent, l'éclair
/// clignote, la lune scintille.
class WeatherIcon extends StatefulWidget {
  const WeatherIcon(this.type, {super.key, this.size = 96, this.animated = true, this.shadow = false});

  final WeatherIconType type;
  final double size;
  final bool animated;

  /// Ombre douce sous l'icône (grosse icône du panneau).
  final bool shadow;

  @override
  State<WeatherIcon> createState() => _WeatherIconState();
}

class _WeatherIconState extends State<WeatherIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void initState() {
    super.initState();
    if (widget.animated) _c.repeat();
  }

  @override
  void didUpdateWidget(WeatherIcon old) {
    super.didUpdateWidget(old);
    if (widget.animated && !_c.isAnimating) _c.repeat();
    if (!widget.animated && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(child: CustomPaint(painter: _IconPainter(widget.type, _c, widget.shadow))),
      );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.type, this.anim, this.shadow) : super(repaint: anim);

  final WeatherIconType type;
  final Animation<double> anim;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    canvas.save();
    canvas.scale(size.width);
    if (shadow) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0.5, 0.95), width: 0.6, height: 0.07),
        Paint()..color = const Color(0x1F000000),
      );
    }
    final bob = sin(t * 2 * pi) * 0.015;
    switch (type) {
      case WeatherIconType.sun:
        _sun(canvas, const Offset(0.5, 0.5), 0.98, t);
      case WeatherIconType.sunCloud:
        _sun(canvas, const Offset(0.36, 0.36), 0.62, t);
        Sprites.draw(canvas, 'cloud', Offset(0.58, 0.66 + bob), 0.8);
      case WeatherIconType.moon:
        _moon(canvas, const Offset(0.5, 0.5), 0.78, t);
      case WeatherIconType.moonCloud:
        _moon(canvas, const Offset(0.38, 0.36), 0.52, t);
        Sprites.draw(canvas, 'cloud', Offset(0.58, 0.66 + bob), 0.8);
      case WeatherIconType.cloud:
        Sprites.draw(canvas, 'cloud_grey', Offset(0.37, 0.42 - bob), 0.66);
        Sprites.draw(canvas, 'cloud', Offset(0.56, 0.6 + bob), 0.94);
      case WeatherIconType.fog:
        Sprites.draw(canvas, 'cloud', Offset(0.5, 0.42 + bob), 0.94);
        final dx = sin(t * 2 * pi) * 0.04;
        _bar(canvas, Offset(0.45 + dx, 0.75), 0.56);
        _bar(canvas, Offset(0.57 - dx, 0.87), 0.56);
      case WeatherIconType.drizzle:
        _falling(canvas, t, 'drop', 0.06, 0.16);
        Sprites.draw(canvas, 'cloud', Offset(0.5, 0.42 + bob), 0.94);
      case WeatherIconType.rain:
        _falling(canvas, t, 'drop', 0.1, 0.2);
        Sprites.draw(canvas, 'cloud_grey', Offset(0.5, 0.4 + bob), 0.94);
      case WeatherIconType.snow:
        _falling(canvas, t, 'flake', 0.15, 0.2, spin: true, sway: 0.03);
        Sprites.draw(canvas, 'cloud', Offset(0.5, 0.4 + bob), 0.94);
      case WeatherIconType.storm:
        _falling(canvas, t, 'drop', 0.08, 0.18);
        final flash = (t * 3) % 1 < 0.15;
        if (flash) _glow(canvas, const Offset(0.5, 0.65), 0.3, const Color(0xFFFFF6B0), 0.55);
        Sprites.draw(canvas, 'bolt', const Offset(0.52, 0.68), 0.24, opacity: flash ? 1 : 0.9);
        Sprites.draw(canvas, 'cloud_dark', Offset(0.5, 0.38 + bob), 0.96);
    }
    canvas.restore();
  }

  void _sun(Canvas c, Offset center, double width, double t) {
    final pulse = 1 + 0.035 * sin(t * 4 * pi);
    _glow(c, center, width * 0.62 * pulse, const Color(0xFFFFE66B), 0.5);
    Sprites.draw(c, 'sun_rays', center, width, rotation: t * 2 * pi / 6);
    Sprites.draw(c, 'sun_core', center, width * pulse);
  }

  void _moon(Canvas c, Offset center, double width, double t) {
    _glow(c, center, width * 0.75, const Color(0xFFFFF3A0), 0.35 + 0.12 * sin(t * 2 * pi));
    Sprites.draw(c, 'moon', center, width);
    for (var i = 0; i < 3; i++) {
      final a = 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + i * 2));
      _twinkle(c, center + Offset(width * (0.38 + i * 0.1), -width * (0.32 - i * 0.28)), 0.035 * a);
    }
  }

  /// Trois éléments (gouttes, flocons) qui tombent en boucle sous le nuage.
  void _falling(Canvas c, double t, String sprite, double width, double fall, {bool spin = false, double sway = 0}) {
    const xs = [0.32, 0.52, 0.7];
    for (var i = 0; i < 3; i++) {
      final p = (t * 2 + i / 3) % 1;
      final pos = Offset(xs[i] - p * 0.03 + sin((t + i) * 2 * pi) * sway, 0.66 + p * fall);
      Sprites.draw(c, sprite, pos, width, opacity: (1 - p) * 0.9 + 0.1, rotation: spin ? t * 2 * pi + i : 0);
    }
  }

  /// Halo lumineux qui s'estompe vers l'extérieur.
  void _glow(Canvas c, Offset center, double radius, Color color, double alpha) {
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.35),
          color.withValues(alpha: 0),
        ], stops: const [0.35, 0.65, 1.0]).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  void _twinkle(Canvas c, Offset o, double r) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
      ..close();
    c.drawPath(path, Paint()..color = Colors.white);
  }

  /// Bande de brouillard arrondie, bombée.
  void _bar(Canvas c, Offset center, double width) {
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: width, height: 0.07), const Radius.circular(0.035));
    c.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFB9CDE6)],
        ).createShader(r.outerRect),
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.type != type || old.shadow != shadow;
}

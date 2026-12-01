import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'sparkles.dart';

/// Ciel de l'intro : bleu profond qui s'éclaircit en turquoise, rayons de
/// lumière, paillettes scintillantes et petits nuages qui passent.
class IntroSky extends StatefulWidget {
  const IntroSky({super.key, required this.child});

  final Widget child;

  @override
  State<IntroSky> createState() => _IntroSkyState();
}

class _IntroSkyState extends State<IntroSky> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 10))
    ..repeat();
  final _watch = Stopwatch()..start();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.introTop, AppColors.introMid, AppColors.introBottom],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        RepaintBoundary(child: CustomPaint(painter: _RaysPainter(_clock, _watch))),
        const SparkleLayer(bokeh: 34, stars: 26, intensity: 1.5, seed: 3),
        widget.child,
      ],
    );
  }
}

/// Rayons de lumière qui tournent lentement derrière le titre, et petits
/// nuages qui traversent le ciel.
class _RaysPainter extends CustomPainter {
  _RaysPainter(Animation<double> clock, this.watch) : super(repaint: clock);

  final Stopwatch watch;

  @override
  void paint(Canvas canvas, Size size) {
    final t = watch.elapsedMilliseconds / 1000;
    final center = Offset(size.width / 2, size.height * 0.16);
    final len = size.longestSide;
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (var i = 0; i < 14; i++) {
      final a = i * pi / 7 + t * 0.05;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + cos(a - 0.09) * len, center.dy + sin(a - 0.09) * len)
        ..lineTo(center.dx + cos(a + 0.09) * len, center.dy + sin(a + 0.09) * len)
        ..close();
      canvas.drawPath(path, ray);
    }
    for (var i = 0; i < 3; i++) {
      final width = size.width * (0.28 + i * 0.06);
      final span = size.width + width * 2;
      final x = (i * span / 3 + t * (10 + i * 5)) % span - width;
      paintFluffyCloud(canvas, Offset(x, size.height * (0.32 + i * 0.12)), width, opacity: 0.85);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

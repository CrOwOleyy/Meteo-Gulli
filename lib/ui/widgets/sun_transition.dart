import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Transition entre écrans : un gros soleil souriant grandit, couvre
/// l'écran, puis se rétracte pour révéler la nouvelle page.
class SunPageRoute<T> extends PageRouteBuilder<T> {
  SunPageRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 1100),
          reverseTransitionDuration: const Duration(milliseconds: 900),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (context, animation, _, child) => _SunTransition(animation: animation, child: child),
        );
}

class _SunTransition extends AnimatedWidget {
  const _SunTransition({required Animation<double> animation, required this.child}) : super(listenable: animation);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final cover = t < 0.5 ? Curves.easeInCubic.transform(t * 2) : 1 - Curves.easeOutCubic.transform((t - 0.5) * 2);
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: t >= 0.5 ? 1 : 0, child: child),
        if (cover > 0.001)
          IgnorePointer(child: CustomPaint(painter: _SunCoverPainter(cover, t))),
      ],
    );
  }
}

class _SunCoverPainter extends CustomPainter {
  _SunCoverPainter(this.cover, this.spin);

  final double cover;
  final double spin;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final full = sqrt(size.width * size.width + size.height * size.height) * 0.62;
    final r = full * cover;
    final rays = Paint()..color = AppColors.sunOrange;
    for (var i = 0; i < 16; i++) {
      final a = i * pi / 8 + spin * pi;
      final path = Path()
        ..moveTo(center.dx + cos(a - 0.1) * r * 0.95, center.dy + sin(a - 0.1) * r * 0.95)
        ..lineTo(center.dx + cos(a) * r * 1.35, center.dy + sin(a) * r * 1.35)
        ..lineTo(center.dx + cos(a + 0.1) * r * 0.95, center.dy + sin(a + 0.1) * r * 0.95)
        ..close();
      canvas.drawPath(path, rays);
    }
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFFFFF3A0), AppColors.sunYellow, AppColors.sunOrange], stops: [0, 0.6, 1])
            .createShader(Rect.fromCircle(center: center, radius: max(r, 1))),
    );
    // visage du soleil, visible quand il est assez grand
    if (r > 60) {
      final face = Paint()..color = const Color(0xFF8A4B00).withValues(alpha: min(1, (r - 60) / 60));
      final e = r * 0.12;
      canvas.drawCircle(center.translate(-r * 0.3, -r * 0.12), e * 0.5, face);
      canvas.drawCircle(center.translate(r * 0.3, -r * 0.12), e * 0.5, face);
      final smile = Path()
        ..moveTo(center.dx - r * 0.3, center.dy + r * 0.15)
        ..quadraticBezierTo(center.dx, center.dy + r * 0.45, center.dx + r * 0.3, center.dy + r * 0.15);
      canvas.drawPath(
        smile,
        Paint()
          ..color = face.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SunCoverPainter old) => old.cover != cover || old.spin != spin;
}

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'toboo_images.dart';

/// Bulle de dialogue de Toboo : blanche et brillante, liseré doré, pointe
/// tournée vers le singe, médaillon de Toboo qui bouge la bouche.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text, this.talking = false, this.height, this.tailRight = true});

  final String text;
  final bool talking;

  /// Hauteur fixe : évite que la mise en page saute quand le texte change.
  final double? height;

  /// Pointe en haut à droite (vers le panneau de Toboo) ou absente.
  final bool tailRight;

  @override
  Widget build(BuildContext context) {
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      // Texte calé en haut à gauche, même quand la phrase est courte.
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [...previous, ?current],
      ),
      child: SingleChildScrollView(
        key: ValueKey(text),
        child: SizedBox(
          width: double.infinity,
          child: Text(text, style: AppText.body(13.5, color: AppColors.navy)),
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: height,
          padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0xFFEFF7FF)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.sunYellow, width: 3.5),
            boxShadow: [
              BoxShadow(color: AppColors.navyShadow.withValues(alpha: 0.5), offset: const Offset(0, 4)),
              const BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 6)),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.goldTop, AppColors.goldBottom],
                  ),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                padding: const EdgeInsets.all(2),
                child: TobooPortrait(size: 42, talking: talking),
              ),
              const SizedBox(width: 8),
              Expanded(child: body),
            ],
          ),
        ),
        if (tailRight)
          Positioned(
            right: 46,
            top: -11,
            child: CustomPaint(size: const Size(24, 14), painter: _TailPainter()),
          ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height + 2)
      ..lineTo(size.width * 0.75, 0)
      ..lineTo(size.width, size.height + 2)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height)
        ..lineTo(size.width * 0.75, 0)
        ..lineTo(size.width, size.height),
      Paint()
        ..color = AppColors.sunYellow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

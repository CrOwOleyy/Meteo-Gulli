import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'toboo_images.dart';

/// Bulle de dialogue de Toboo : blanche et brillante, liseré doré, pointe
/// tournée vers le singe, médaillon de Toboo qui bouge la bouche.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.text,
    this.talking = false,
    this.height,
    this.tailRight = true,
    this.hint,
  });

  final String text;
  final bool talking;

  /// Hauteur fixe : évite que la mise en page saute quand le texte change.
  final double? height;

  /// Pointe en haut à droite (vers le panneau de Toboo) ou absente.
  final bool tailRight;

  /// Petite flèche en bas à droite (agrandir ou replier la bulle).
  final IconData? hint;

  /// Place prise à gauche et autour du texte (médaillon, marges, liseré).
  static const textInset = 87.0;
  static const verticalInset = 23.0;
  static TextStyle get textStyle => AppText.body(13.5, color: AppColors.navy);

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
          child: Text(text, style: textStyle),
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
        if (hint != null)
          Positioned(
            right: 6,
            bottom: 4,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(color: AppColors.sunYellow, shape: BoxShape.circle),
                child: Icon(hint, size: 18, color: AppColors.navy),
              ),
            ),
          ),
      ],
    );
  }
}

/// Bulle qui grandit quand Toboo a beaucoup à dire : elle s'ouvre toute
/// seule pendant qu'il parle, se replie un peu après, et un toucher
/// l'ouvre ou la referme. Elle s'agrandit vers le bas, par-dessus ce qui
/// suit, sans déplacer le reste de l'écran.
class ExpandingSpeechBubble extends StatefulWidget {
  const ExpandingSpeechBubble({
    super.key,
    required this.text,
    required this.talking,
    required this.collapsedHeight,
    required this.maxHeight,
  });

  final String text;
  final bool talking;
  final double collapsedHeight;
  final double maxHeight;

  @override
  State<ExpandingSpeechBubble> createState() => _ExpandingSpeechBubbleState();
}

class _ExpandingSpeechBubbleState extends State<ExpandingSpeechBubble> {
  bool _expanded = false;
  Timer? _collapse;

  @override
  void didUpdateWidget(ExpandingSpeechBubble old) {
    super.didUpdateWidget(old);
    if (widget.talking && (!old.talking || widget.text != old.text)) {
      // Il commence à parler : on ouvre (si le texte dépasse, voir build).
      _collapse?.cancel();
      _expanded = true;
    } else if (!widget.talking && old.talking) {
      // Il a fini : on laisse le temps de lire la fin, puis on replie.
      _collapse?.cancel();
      _collapse = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _expanded = false);
      });
    }
  }

  @override
  void dispose() {
    _collapse?.cancel();
    super.dispose();
  }

  double _neededHeight(BuildContext context, double width) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: SpeechBubble.textStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: (width - SpeechBubble.textInset).clamp(40, double.infinity));
    final h = painter.height + SpeechBubble.verticalInset + 2;
    painter.dispose();
    return h;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final needed = _neededHeight(context, c.maxWidth);
        final overflows = needed > widget.collapsedHeight + 1;
        final open = _expanded && overflows;
        final target = open ? needed.clamp(widget.collapsedHeight, widget.maxHeight) : widget.collapsedHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: overflows
              ? () {
                  _collapse?.cancel();
                  setState(() => _expanded = !open);
                }
              : null,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: target),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            builder: (context, h, _) => SpeechBubble(
              text: widget.text,
              talking: widget.talking,
              height: h,
              hint: overflows ? (open ? Icons.expand_less_rounded : Icons.expand_more_rounded) : null,
            ),
          ),
        );
      },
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

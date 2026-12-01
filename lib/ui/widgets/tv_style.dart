import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Texte façon habillage télé : capitales arrondies épaisses, gros contour
/// bleu nuit, ombre portée, et remplissage uni ou en dégradé brillant.
class TvText extends StatelessWidget {
  const TvText(
    this.text, {
    super.key,
    required this.size,
    this.fill = Colors.white,
    this.gradient,
    this.outline = AppColors.navy,
    this.outlineWidth,
    this.maxLines = 1,
    this.align = TextAlign.start,
    this.weight = 700,
    this.shadow = true,
  });

  final String text;
  final double size;
  final Color fill;
  final Gradient? gradient;
  final Color outline;
  final double? outlineWidth;
  final int maxLines;
  final TextAlign align;
  final double weight;
  final bool shadow;

  /// Dégradé « or » des titres.
  static const gold = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.goldTop, AppColors.sunYellow, AppColors.goldBottom],
    stops: [0.0, 0.45, 1.0],
  );

  /// Dégradé « glace » des températures.
  static const frost = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.white, Colors.white, Color(0xFFC8E8FF)],
    stops: [0.0, 0.5, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      height: 1.05,
      letterSpacing: size * 0.02,
      fontWeight: FontWeight.w700,
      fontVariations: [FontVariation('wght', weight)],
    );
    final stroke = Text(
      text,
      maxLines: maxLines,
      textAlign: align,
      overflow: TextOverflow.ellipsis,
      style: base.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outlineWidth ?? (size * 0.17).clamp(2.0, 12.0)
          ..strokeJoin = StrokeJoin.round
          ..color = outline,
        shadows: shadow
            ? [Shadow(color: const Color(0x66000000), offset: Offset(0, size * 0.07), blurRadius: size * 0.06)]
            : null,
      ),
    );
    Widget body = Text(
      text,
      maxLines: maxLines,
      textAlign: align,
      overflow: TextOverflow.ellipsis,
      style: base.copyWith(color: gradient == null ? fill : Colors.white),
    );
    if (gradient != null) {
      body = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => gradient!.createShader(rect),
        child: body,
      );
    }
    return Stack(children: [stroke, body]);
  }
}

/// Panneau « sticker » : dégradé, gros liseré blanc, reflet brillant en haut
/// et ombre dure décalée vers le bas, comme les cartons des bulletins télé.
class GlossyPanel extends StatelessWidget {
  const GlossyPanel({
    super.key,
    required this.child,
    this.colors = const [AppColors.panelBlue, AppColors.panelBlueDark],
    this.radius = 28,
    this.border = Colors.white,
    this.borderWidth = 4,
    this.padding = EdgeInsets.zero,
    this.gloss = 0.28,
    this.shadowDepth = 5,
  });

  final Widget child;
  final List<Color> colors;
  final double radius;
  final Color border;
  final double borderWidth;
  final EdgeInsets padding;

  /// Opacité du reflet (0 = aucun).
  final double gloss;
  final double shadowDepth;

  @override
  Widget build(BuildContext context) {
    final inner = BorderRadius.circular(radius - borderWidth);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: borderWidth),
        boxShadow: [
          if (shadowDepth > 0)
            BoxShadow(color: AppColors.navyShadow.withValues(alpha: 0.55), offset: Offset(0, shadowDepth)),
          const BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: inner,
        child: Stack(
          // passthrough : l'enfant reçoit les contraintes du parent (plein
          // panneau dans un Expanded, taille du contenu sinon).
          fit: StackFit.passthrough,
          children: [
            if (gloss > 0)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 60,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: gloss), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Pastille arrondie (date, libellé météo, badges).
class GlossyPill extends StatelessWidget {
  const GlossyPill({
    super.key,
    required this.child,
    this.colors = const [AppColors.goldTop, AppColors.goldBottom],
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    this.border = Colors.white,
  });

  final Widget child;
  final List<Color> colors;
  final EdgeInsets padding;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: border, width: 2.5),
        boxShadow: [BoxShadow(color: AppColors.navyShadow.withValues(alpha: 0.5), offset: const Offset(0, 3))],
      ),
      child: child,
    );
  }
}

/// Petit rebond quand on appuie (boutons, cartes).
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'tv_style.dart';

/// Bouton rond brillant (barre du haut) : blanc bombé, icône bleue,
/// ombre dure bleu nuit, petit rebond à l'appui.
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.color});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  /// Couleur de fond : blanc par défaut, orange pour le bouton voix.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final base = color ?? Colors.white;
    final light = Color.lerp(base, Colors.white, 0.45)!;
    final iconColor = color == null ? AppColors.panelBlue : Colors.white;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Bouncy(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [light, base, Color.lerp(base, AppColors.navy, 0.12)!],
              ),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(color: AppColors.navyShadow.withValues(alpha: 0.6), offset: const Offset(0, 3)),
              ],
            ),
            child: Icon(icon, color: iconColor, size: 23),
          ),
        ),
      ),
    );
  }
}

/// En-tête des écrans secondaires : bouton retour + titre télé.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Retour', onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TvText(title, size: 28, gradient: TvText.gold),
          ),
        ),
      ],
    );
  }
}

/// Carte blanche « sticker » : dégradé léger, liseré, ombre dure.
class WhiteCard extends StatelessWidget {
  const WhiteCard({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.color = Colors.white, this.border});

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final bottom = color == Colors.white ? AppColors.cardBottom : Color.lerp(color, AppColors.sunOrange, 0.35)!;
    return GlossyPanel(
      colors: [color, bottom],
      radius: 20,
      borderWidth: 3,
      border: border ?? Colors.white,
      shadowDepth: 4,
      gloss: 0.5,
      padding: padding,
      child: child,
    );
  }
}

/// Petit bouton plein, blanc sur bleu.
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onTap,
      icon: icon == null ? null : Icon(icon, size: 18),
      label: Text(label, style: AppText.title(14, color: AppColors.ink, weight: 600)),
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Fait flotter doucement son enfant (icône météo).
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child});

  final Widget child;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, -6 * t),
          child: Transform.scale(scale: 0.97 + 0.05 * t, child: child),
        );
      },
    );
  }
}

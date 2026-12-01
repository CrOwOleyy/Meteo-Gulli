import 'package:material_ui/material_ui.dart';

/// Palette cartoon : bleu mer, panneaux bleu vif et blanc, soleil orangé.
abstract final class AppColors {
  static const seaTop = Color(0xFF1E9BE0);
  static const seaBottom = Color(0xFF0A4C98);
  static const nightTop = Color(0xFF13285E);
  static const nightBottom = Color(0xFF060F2E);
  static const stormTop = Color(0xFF3A5A86);
  static const stormBottom = Color(0xFF1A2B4A);
  static const panelBlue = Color(0xFF1673D1);
  static const panelBlueDark = Color(0xFF0C55A6);
  static const mapOrange = Color(0xFFFFB36B);
  static const sunYellow = Color(0xFFFFD23F);
  static const sunOrange = Color(0xFFFF9F1C);
  static const skyTurquoise = Color(0xFF3ED6E3);
  static const skyTurquoiseDeep = Color(0xFF0F9BD6);
  static const ink = Color(0xFF0D3B66);
  static const inkSoft = Color(0xFF4A6A8A);
  static const cloud = Color(0xFFFFFFFF);
  static const rainBlue = Color(0xFF7FD3FF);
  static const danger = Color(0xFFE8452E);

  // Look « bulletin télé » : contours bleu nuit, ciel d'intro bleu profond.
  static const navy = Color(0xFF0B2F6B);
  static const navyShadow = Color(0xFF07214D);
  static const introTop = Color(0xFF1546B4);
  static const introMid = Color(0xFF1E8FE0);
  static const introBottom = Color(0xFF6FE3F0);
  static const goldTop = Color(0xFFFFF08A);
  static const goldBottom = Color(0xFFFFB321);
  static const cardTop = Color(0xFFFFFFFF);
  static const cardBottom = Color(0xFFE3F2FF);
}

/// Styles de texte : Fredoka (arrondie, épaisse) pour les titres,
/// Varela Round pour le texte courant.
abstract final class AppText {
  static const _titleShadow = [
    Shadow(color: Color(0x55000000), offset: Offset(0, 2), blurRadius: 4),
  ];

  static TextStyle title(double size, {Color color = Colors.white, double weight = 650}) {
    return TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      color: color,
      height: 1.0,
      letterSpacing: 0.6,
      fontWeight: FontWeight.w700,
      fontVariations: [FontVariation('wght', weight)],
      shadows: color == Colors.white ? _titleShadow : null,
    );
  }

  static TextStyle body(double size, {Color color = AppColors.ink, FontWeight? weight}) {
    return TextStyle(
      fontFamily: 'VarelaRound',
      fontSize: size,
      color: color,
      height: 1.3,
      fontWeight: weight,
    );
  }
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.panelBlue,
    primary: AppColors.panelBlue,
    secondary: AppColors.sunOrange,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'VarelaRound',
    scaffoldBackgroundColor: AppColors.seaBottom,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: AppText.title(24),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? AppColors.sunYellow : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? AppColors.sunOrange : const Color(0xFFC9D6E6),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.sunOrange,
      thumbColor: AppColors.sunYellow,
      inactiveTrackColor: Colors.white24,
    ),
  );
}

import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Portrait 3D du singe (rendu Blender) : médaillon de la bulle.
/// Quand il parle, il dodeline et rebondit un peu.
class TobooPortrait extends StatefulWidget {
  const TobooPortrait({super.key, this.size = 44, this.talking = false});

  final double size;
  final bool talking;

  @override
  State<TobooPortrait> createState() => _TobooPortraitState();
}

class _TobooPortraitState extends State<TobooPortrait> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TobooPortrait old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.talking && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.talking && _c.isAnimating) {
      _c.animateTo(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * 2 * pi;
        return Transform.translate(
          offset: Offset(0, -sin(t * 2).abs() * widget.size * 0.05),
          child: Transform.rotate(angle: sin(t) * 0.08, child: child),
        );
      },
      child: ClipOval(
        child: Image.asset(
          'assets/ui/toboo_portrait.png',
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.2),
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// Le singe en entier (rendu Blender) : affiché pendant que la 3D charge,
/// ou à sa place si la WebView n'est pas disponible.
class TobooFullBody extends StatefulWidget {
  const TobooFullBody({super.key, this.bounce = true, this.talking = false});

  final bool bounce;
  final bool talking;

  @override
  State<TobooFullBody> createState() => _TobooFullBodyState();
}

class _TobooFullBodyState extends State<TobooFullBody> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * 2 * pi;
        final hop = widget.bounce ? sin(t).abs() * 0.025 : 0.0;
        final sway = widget.talking ? sin(t * 2) * 0.03 : sin(t) * 0.015;
        return FractionalTranslation(
          translation: Offset(0, -hop),
          child: Transform.rotate(angle: sway, alignment: Alignment.bottomCenter, child: child),
        );
      },
      child: Image.asset(
        'assets/ui/toboo_full.png',
        fit: BoxFit.contain,
        alignment: const Alignment(0, 0.55),
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

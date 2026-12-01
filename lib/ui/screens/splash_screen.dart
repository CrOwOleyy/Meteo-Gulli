import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/monkey_director.dart';
import '../../domain/weather_controller.dart';
import '../widgets/intro_sky.dart';
import '../widgets/monkey_stage.dart';
import '../widgets/sparkles.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/sun_transition.dart';
import 'home_screen.dart';

/// Intro : Toboo saute sur le ciel turquoise, fait coucou et dit bonjour.
/// La météo se charge en parallèle.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _introFallback;
  Timer? _maxWait;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(weatherProvider.notifier).loadInitial(),
    );
    // Si la 3D tarde, l'intro démarre quand même (Toboo 2D en attendant).
    _introFallback = Timer(const Duration(seconds: 8), _startIntro);
    _maxWait = Timer(const Duration(seconds: 18), _goHome);
  }

  void _startIntro() {
    _introFallback?.cancel();
    if (mounted) ref.read(monkeyProvider.notifier).playIntro();
  }

  void _goHome() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _introFallback?.cancel();
    _maxWait?.cancel();
    Navigator.of(context)
        .pushReplacement(SunPageRoute(builder: (_) => const HomeScreen()));
  }

  @override
  void dispose() {
    _introFallback?.cancel();
    _maxWait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(monkeyProvider.select((s) => s.modelReady), (_, ready) {
      if (ready) _startIntro();
    });
    ref.listen<bool>(monkeyProvider.select((s) => s.introComplete), (_, done) {
      if (done) Future.delayed(const Duration(milliseconds: 700), _goHome);
    });
    final bubble = ref.watch(monkeyProvider.select((s) => s.bubble));
    final talking = ref.watch(monkeyProvider.select((s) => s.speaking));
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goHome,
        child: IntroSky(
          child: Stack(
            children: [
              // Toboo saute au-dessus du banc de nuages.
              const Positioned(
                left: 0,
                right: 0,
                top: 150,
                bottom: 150,
                child: MonkeyStage(
                  orbitRadius: 105,
                  targetHeight: 0.75,
                  enableTouch: false,
                ),
              ),
              const Positioned(
                left: -30,
                right: -30,
                bottom: 0,
                child: CloudFloor(height: 230),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const _Title(),
                        const Spacer(),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: bubble == null
                              ? const SizedBox(height: 80)
                              : SpeechBubble(
                                  key: const ValueKey('bubble'),
                                  text: bubble,
                                  talking: talking,
                                  height: 80,
                                  tailRight: false,
                                ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Touche l'écran pour continuer",
                          style: AppText.title(
                            15,
                            color: AppColors.navy,
                            weight: 600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Titre qui rebondit, doré et contouré, avec une gerbe d'étoiles.
class _Title extends StatefulWidget {
  const _Title();

  @override
  State<_Title> createState() => _TitleState();
}

class _TitleState extends State<_Title> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final pop = Curves.elasticOut.transform(
          (_c.value / 0.7).clamp(0.0, 1.0),
        );
        return SizedBox(
          height: 160,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _BurstPainter(_c.value)),
              ),
              // Logo en relief doré (rendu Blender).
              Transform.scale(
                scale: pop,
                child: Image.asset(
                  'assets/ui/logo.png',
                  height: 160,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'Météo Toboo',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0.15 || t >= 1) return;
    final p = (t - 0.15) / 0.85;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + 0.2;
      final d = 60 + p * size.width * 0.45;
      final o = c + Offset(cos(a) * d, sin(a) * d * 0.55);
      final r = 10 * (1 - p) + 2;
      final path = Path()
        ..moveTo(o.dx, o.dy - r)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
        ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = (i.isEven ? AppColors.goldTop : Colors.white).withValues(
            alpha: 1 - p,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

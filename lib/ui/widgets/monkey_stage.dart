import 'dart:async';

import 'package:flutter_3d_controller/flutter_3d_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../domain/monkey_director.dart';
import 'toboo_images.dart';

/// Affiche Toboo en 3D (GLB animé via model-viewer) et l'expose au
/// metteur en scène. Si le modèle ne charge pas, un Toboo 2D prend le relais.
class MonkeyStage extends ConsumerStatefulWidget {
  const MonkeyStage({super.key, this.orbitRadius = 125, this.targetHeight = 0.88, this.enableTouch = true});

  /// Tests seulement : pas de WebView en test, on affiche le Toboo 2D.
  @visibleForTesting
  static bool force2D = false;

  /// Distance de la caméra en % du cadrage automatique de model-viewer.
  final double orbitRadius;

  /// Hauteur (m) visée par la caméra : laisse de la place au parapluie.
  final double targetHeight;
  final bool enableTouch;

  @override
  ConsumerState<MonkeyStage> createState() => _MonkeyStageState();
}

class _MonkeyStageState extends ConsumerState<MonkeyStage> implements MonkeyPuppet {
  // Lu dès initState : dispose() ne doit jamais faire le premier ref.read.
  late final MonkeyDirector _director;
  late String _src;
  Flutter3DController _controller = Flutter3DController();
  bool _loaded = false;
  bool _failed = false;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _director = ref.read(monkeyProvider.notifier);
    _src = _srcFor(ref.read(monkeyProvider).winterOutfit);
    _armTimeout();
  }

  String _srcFor(bool winter) => winter ? AppConstants.modelWinter : AppConstants.modelSummer;

  void _armTimeout() {
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 15), () {
      if (!mounted || _loaded) return;
      _fallback('délai de chargement dépassé');
    });
  }

  void _fallback(String reason) {
    debugPrint('Toboo 3D indisponible : $reason');
    _timeout?.cancel();
    setState(() => _failed = true);
    _director.attach(this, const {});
  }

  /// Bonnet et écharpe : on recharge l'autre GLB (même squelette, mêmes clips).
  void _switchOutfit(bool winter) {
    final src = _srcFor(winter);
    if (src == _src || _failed) return;
    _director.detach(this);
    setState(() {
      _src = src;
      _controller = Flutter3DController();
      _loaded = false;
    });
    _armTimeout();
  }

  Future<void> _onLoad(String _) async {
    _timeout?.cancel();
    final controller = _controller;
    var clips = <String>{};
    try {
      clips = (await controller.getAvailableAnimations()).toSet();
    } catch (e) {
      debugPrint('Liste des animations illisible : $e');
    }
    if (!mounted || !identical(controller, _controller)) return;
    try {
      controller.setCameraTarget(0, widget.targetHeight, 0);
      controller.setCameraOrbit(0, 82, widget.orbitRadius);
    } catch (_) {
      // cadrage par défaut
    }
    setState(() => _loaded = true);
    _director.attach(this, clips);
  }

  @override
  void play(String clip, {bool once = false}) {
    if (_failed || !_loaded) return;
    try {
      _controller.playAnimation(animationName: clip, loopCount: once ? 1 : 0);
    } catch (e) {
      debugPrint('Animation $clip : $e');
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _director.detach(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final winter = ref.watch(monkeyProvider.select((s) => s.winterOutfit));
    if (_srcFor(winter) != _src && !_failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _switchOutfit(ref.read(monkeyProvider).winterOutfit);
      });
    }
    if (_failed || MonkeyStage.force2D) {
      final talking = ref.watch(monkeyProvider.select((s) => s.speaking));
      return Padding(
        padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
        child: TobooFullBody(talking: talking, bounce: !talking),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Flutter3DViewer(
          key: ValueKey(_src),
          src: _src,
          controller: _controller,
          progressBarColor: Colors.transparent,
          enableTouch: widget.enableTouch,
          onLoad: _onLoad,
          onError: (error) => _fallback(error),
        ),
        // Pendant le chargement de la 3D, son rendu fixe : pas d'écran vide.
        if (!_loaded)
          const IgnorePointer(
            child: Padding(padding: EdgeInsets.fromLTRB(6, 16, 6, 10), child: TobooFullBody()),
          ),
      ],
    );
  }
}

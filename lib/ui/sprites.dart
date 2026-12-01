import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Rendus 3D (tools/blender/render_ui_assets.py) décodés une fois au
/// démarrage, puis dessinés directement dans les CustomPainter.
abstract final class Sprites {
  static const names = [
    'cloud', 'cloud_b', 'cloud_grey', 'cloud_dark',
    'sun_core', 'sun_rays', 'drop', 'flake', 'bolt', 'moon',
  ];

  static final Map<String, ui.Image> _images = {};

  static ui.Image? get(String name) => _images[name];

  static bool get ready => _images.length == names.length;

  static Future<void> load() async {
    await Future.wait(names.map((name) async {
      try {
        final data = await rootBundle.load('assets/ui/$name.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _images[name] = (await codec.getNextFrame()).image;
      } catch (e) {
        debugPrint('Sprite $name indisponible : $e');
      }
    }));
  }

  /// Dessine [name] centré sur [center], de largeur [width] (hauteur selon
  /// les proportions de l'image). Ne fait rien si l'image manque.
  static bool draw(
    Canvas canvas,
    String name,
    Offset center,
    double width, {
    double opacity = 1,
    double rotation = 0,
  }) {
    final img = _images[name];
    if (img == null || opacity <= 0) return false;
    final height = width * img.height / img.width;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (rotation != 0) canvas.rotate(rotation);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      paint,
    );
    canvas.restore();
    return true;
  }
}

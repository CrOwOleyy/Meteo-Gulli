// Génère les icônes des widgets Android à partir des icônes de l'appli.
//
//   flutter test tool/render_widget_icons_test.dart
//
// Écrit android/app/src/main/res/drawable-nodpi/wx_<type>.png (192 px,
// fond transparent), avec le même rendu 3D que dans l'appli.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meteo_toboo/domain/weather_mapping.dart';
import 'package:meteo_toboo/ui/sprites.dart';
import 'package:meteo_toboo/ui/widgets/weather_icon.dart';

String snake(String s) => s.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

void main() {
  setUpAll(Sprites.load);

  testWidgets('icônes des widgets Android', (tester) async {
    const out = 'android/app/src/main/res/drawable-nodpi';
    Directory(out).createSync(recursive: true);
    for (final type in WeatherIconType.values) {
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(key: key, child: WeatherIcon(type, size: 160, animated: false)),
          ),
        ),
      );
      await tester.pump();
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$out/wx_${snake(type.name)}.png').writeAsBytesSync(bytes!);
    }
  });
}

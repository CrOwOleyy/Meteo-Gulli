import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Envoie le dernier bulletin aux widgets d'écran d'accueil (code Kotlin,
/// voir android/app/src/main/kotlin/.../widget/).
class HomeWidgetChannel {
  static const _channel = MethodChannel('fr.toboo/widgets');
  bool _phrasesSent = false;

  Future<void> publish(Map<String, Object?> data, Map<String, List<String>> phrases) async {
    try {
      await _channel.invokeMethod('update', {
        'data': jsonEncode(data),
        // Les répliques ne changent pas : envoyées une seule fois par lancement.
        if (!_phrasesSent) 'phrases': jsonEncode(phrases),
      });
      _phrasesSent = true;
    } on MissingPluginException {
      // pas de widgets hors Android (tests, web)
    } on PlatformException catch (e) {
      debugPrint('Widgets : $e');
    }
  }
}

final homeWidgetChannelProvider = Provider<HomeWidgetChannel>((ref) => HomeWidgetChannel());

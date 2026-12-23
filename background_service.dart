import 'package:flutter/services.dart';
import 'package:nebula/core/app_strings.dart';

/// Pont vers le code Android : garde Ulysse actif quand tu quittes l'appli
/// pendant une réponse, et envoie une notification quand elle est prête.
class BackgroundService {
  static const MethodChannel _channel = MethodChannel('ulysse/background');

  static Future<void> _call(String method, [Map<String, String>? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } catch (_) {
      // Pas de code natif (autre plateforme, test…) : on ignore.
    }
  }

  static Future<void> requestPermission() => _call('requestPermission');

  static Future<void> start() => _call('start', {
        'title': '${AppStrings.appName} écrit sa réponse…',
        'text': 'Touche pour revenir à la conversation.',
      });

  static Future<void> stop() => _call('stop');

  static Future<void> notify(String title, String body) =>
      _call('notify', {'title': title, 'body': body});
}

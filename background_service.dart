import 'dart:typed_data';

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

  /// Appelé quand la lecture à voix haute est terminée.
  static void Function()? onSpeechDone;

  /// Appelé quand un contenu partagé ou un raccourci arrive pendant que l'appli est ouverte.
  static void Function(Map<String, dynamic>)? onIncoming;
  static bool _handlerSet = false;

  static void ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'ttsDone') onSpeechDone?.call();
      if (call.method == 'incoming' && call.arguments is Map) {
        onIncoming?.call(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
  }

  static Future<void> speak(String text) {
    ensureHandler();
    return _call('speak', {'text': text});
  }

  static Future<void> stopSpeaking() => _call('stopSpeaking');

  /// Contenu reçu au lancement (partage Android ou raccourci de l'icône).
  static Future<Map<String, dynamic>?> getInitial() async {
    ensureHandler();
    try {
      final r = await _channel.invokeMethod<Map<dynamic, dynamic>>('getInitial');
      return r == null ? null : Map<String, dynamic>.from(r);
    } catch (_) {
      return null;
    }
  }

  /// Transforme les premières pages d'un PDF en images JPEG.
  static Future<List<Uint8List>> renderPdf(Uint8List bytes, {int maxPages = 4}) async {
    try {
      final r = await _channel.invokeMethod<List<dynamic>>(
          'renderPdf', {'bytes': bytes, 'maxPages': maxPages});
      return (r ?? const []).map((e) => e as Uint8List).toList();
    } catch (_) {
      return [];
    }
  }

  /// Alarme, minuteur ou événement d'agenda.
  static Future<bool> phoneAction(Map<String, dynamic> args) async {
    try {
      return (await _channel.invokeMethod<bool>('phoneAction', args)) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Verrouillage de l'appareil (empreinte, schéma ou code du téléphone).
  static Future<bool> deviceAuth() async {
    try {
      return (await _channel.invokeMethod<bool>('deviceAuth')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestPermission() => _call('requestPermission');

  static Future<void> start() => _call('start', {
        'title': '${AppStrings.appName} écrit sa réponse…',
        'text': 'Touche pour revenir à la conversation.',
      });

  static Future<void> stop() => _call('stop');

  /// Ouvre le menu de partage Android avec ce texte.
  static Future<void> share(String text) => _call('share', {'text': text});

  /// Enregistre une image dans la galerie (dossier Ulysse).
  static Future<bool> saveImage(Uint8List bytes, String name, String mime) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'saveImage',
        {'bytes': bytes, 'name': name, 'mime': mime},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> notify(String title, String body) =>
      _call('notify', {'title': title, 'body': body});
}

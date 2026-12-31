import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:nebula/services/image_gen_service.dart';
import 'package:nebula/services/settings_service.dart';

/// Transcription d'audio via Cloudflare Workers AI (Whisper), avec les mêmes identifiants que les images.
class AudioService {
  static const String model = '@cf/openai/whisper-large-v3-turbo';

  String accountId = '';
  String token = '';

  bool get configured => accountId.trim().isNotEmpty && token.trim().isNotEmpty;

  Future<void> loadFromSettings() async {
    accountId = (await SettingsService.getCfAccount()) ?? '';
    token = (await SettingsService.getCfToken()) ?? '';
  }

  Future<String> transcribe(Uint8List bytes) async {
    if (!configured) {
      throw ImageGenException(
          'Pour transcrire un audio, ajoute ton identifiant de compte et ton jeton Cloudflare dans Paramètres > Capacités.');
    }
    final uri = Uri.parse(
        'https://api.cloudflare.com/client/v4/accounts/${accountId.trim()}/ai/run/$model');
    try {
      final res = await http
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer ${token.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'audio': base64Encode(bytes)}),
          )
          .timeout(const Duration(seconds: 150));
      if (res.statusCode != 200) {
        var detail = '';
        try {
          final errors = jsonDecode(res.body)['errors'];
          if (errors is List && errors.isNotEmpty) {
            detail = (errors.first['message'] ?? '').toString();
          }
        } catch (_) {}
        if (res.statusCode == 401 || res.statusCode == 403) {
          throw ImageGenException('Jeton ou identifiant Cloudflare refusé. $detail');
        }
        if (res.statusCode == 429) {
          throw ImageGenException("Quota gratuit Cloudflare atteint pour aujourd'hui. $detail");
        }
        throw ImageGenException('Transcription impossible (${res.statusCode}). $detail');
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final result = json['result'];
      final text = (result is Map ? result['text'] : null) ?? json['text'];
      if (text is! String || text.trim().isEmpty) {
        throw ImageGenException("Je n'ai rien entendu dans cet audio.");
      }
      return text.trim();
    } on ImageGenException {
      rethrow;
    } on TimeoutException {
      throw ImageGenException('La transcription prend trop de temps. Essaie un audio plus court.');
    } on http.ClientException {
      throw ImageGenException('Connexion impossible. Vérifie ton réseau.');
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:nebula/services/settings_service.dart';

class ImageGenException implements Exception {
  ImageGenException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Création d'images via Cloudflare Workers AI (FLUX.1 schnell), gratuit chaque jour.
class ImageGenService {
  static const String defaultModel = '@cf/black-forest-labs/flux-1-schnell';

  String accountId = '';
  String token = '';
  String model = defaultModel;

  bool get configured => accountId.trim().isNotEmpty && token.trim().isNotEmpty;

  Future<void> loadFromSettings() async {
    accountId = (await SettingsService.getCfAccount()) ?? '';
    token = (await SettingsService.getCfToken()) ?? '';
    model = (await SettingsService.getCfModel()) ?? defaultModel;
  }

  Future<Uint8List> generate(String prompt) async {
    if (!configured) {
      throw ImageGenException(
          "Pour créer des images, ajoute ton identifiant de compte et ton jeton Cloudflare dans Paramètres > Capacités.");
    }
    final uri = Uri.parse(
        'https://api.cloudflare.com/client/v4/accounts/${accountId.trim()}/ai/run/${model.trim()}');
    final text = prompt.length > 2000 ? prompt.substring(0, 2000) : prompt;
    try {
      final res = await http
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer ${token.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'prompt': text, 'steps': 4}),
          )
          .timeout(const Duration(seconds: 90));

      if (res.statusCode != 200) {
        var detail = '';
        try {
          final j = jsonDecode(res.body);
          final errors = j['errors'];
          if (errors is List && errors.isNotEmpty) {
            detail = (errors.first['message'] ?? '').toString();
          }
        } catch (_) {}
        if (res.statusCode == 401 || res.statusCode == 403) {
          throw ImageGenException(
              'Jeton ou identifiant Cloudflare refusé. Vérifie-les dans Paramètres > Capacités. $detail');
        }
        if (res.statusCode == 429 || detail.toLowerCase().contains('neurons')) {
          throw ImageGenException(
              "Tu as utilisé tout le quota gratuit d'images du jour (il se remet à zéro à 00:00 UTC). $detail");
        }
        throw ImageGenException('Création d\'image impossible (${res.statusCode}). $detail');
      }

      final type = res.headers['content-type'] ?? '';
      if (type.contains('image/')) return res.bodyBytes;

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final result = json['result'];
      final b64 = (result is Map ? result['image'] : null) ?? json['image'];
      if (b64 is! String || b64.isEmpty) {
        throw ImageGenException(
            "Cloudflare n'a pas renvoyé d'image (la demande a peut-être été filtrée). Reformule-la.");
      }
      return base64Decode(b64);
    } on ImageGenException {
      rethrow;
    } on TimeoutException {
      throw ImageGenException("La création d'image prend trop de temps. Réessaie.");
    } on http.ClientException {
      throw ImageGenException('Connexion impossible. Vérifie ton réseau.');
    }
  }
}

/// Détecte une demande du type « génère une image de… ».
class ImageIntent {
  static final RegExp _re = RegExp(
    r"^\s*(?:peux[- ]tu\s+|pourrais[- ]tu\s+|tu peux\s+)?(?:me\s+)?"
    r"(?:génère|genere|générer|crée|cree|créer|dessine|dessiner|fais|fabrique|imagine|produis|réalise)"
    r"(?:[- ]moi)?\s+(?:une?\s+|des\s+|l'|la\s+|le\s+)?"
    r"(?:image|photo|illustration|dessin|logo|affiche|portrait|peinture|wallpaper|fond d'écran|icône|icone)\b"
    r"|^\s*(?:please\s+)?(?:generate|create|draw|make)\s+(?:me\s+)?(?:an?\s+)?(?:image|picture|photo|logo)\b",
    caseSensitive: false,
  );

  static bool matches(String text) => _re.hasMatch(text);
}

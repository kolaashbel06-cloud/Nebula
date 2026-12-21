import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:nebula/core/app_config.dart';
import 'package:nebula/models/message_model.dart';

class GeminiException implements Exception {
  GeminiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Client minimal de l'API Gemini (réponses en streaming SSE).
class GeminiService {
  GeminiService({String? model}) : _model = _clean(model ?? AppConfig.geminiModel);

  static const String _base = 'https://generativelanguage.googleapis.com/v1beta';
  static const List<String> _excluded = [
    'image', 'tts', 'audio', 'live', 'embedding', 'thinking',
    'exp', 'robotics', 'computer', 'native',
  ];

  String _model;

  String get model => _model;
  set model(String value) => _model = _clean(value);

  static String _clean(String v) => v.trim().replaceFirst('models/', '');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'x-goog-api-key': AppConfig.geminiApiKey,
      };

  Future<http.StreamedResponse> _send(
      http.Client client, List<ChatMessage> history) {
    final uri = Uri.parse('$_base/models/$_model:streamGenerateContent?alt=sse');
    final request = http.Request('POST', uri)
      ..headers.addAll(_headers)
      ..body = jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': AppConfig.systemPrompt}
          ]
        },
        'contents': [
          for (final m in history)
            {
              'role': m.role,
              'parts': [
                if (m.content.trim().isNotEmpty) {'text': m.content},
                for (final a in m.attachments)
                  {
                    'inlineData': {
                      'mimeType': a.mimeType,
                      'data': base64Encode(a.bytes),
                    }
                  },
              ]
            }
        ],
        'generationConfig': {'temperature': 0.8},
      });
    return client.send(request).timeout(const Duration(seconds: 30));
  }

  /// Renvoie la réponse morceau par morceau.
  Stream<String> streamReply(List<ChatMessage> history) async* {
    final client = http.Client();
    try {
      var res = await _send(client, history);

      // Modèle inconnu : on cherche automatiquement un modèle Flash disponible.
      if (res.statusCode == 404) {
        await res.stream.drain<void>();
        final found = await _discoverModel(client);
        if (found == null || found == _model) {
          throw GeminiException(
              'Modèle Gemini introuvable. Change-le dans Réglages > Modèle Gemini.');
        }
        _model = found;
        res = await _send(client, history);
      }

      if (res.statusCode != 200) {
        final body = await res.stream.bytesToString();
        throw GeminiException(_explain(res.statusCode, body));
      }

      await for (final line
          in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload.isEmpty || payload == '[DONE]') continue;
        final text = _extractText(payload);
        if (text.isNotEmpty) yield text;
      }
    } on GeminiException {
      rethrow;
    } on TimeoutException {
      throw GeminiException('Gemini met trop de temps à répondre. Réessaie.');
    } on http.ClientException catch (e) {
      throw GeminiException('Connexion impossible. Vérifie ton réseau. (${e.message})');
    } finally {
      client.close();
    }
  }

  String _extractText(String payload) {
    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;
      final candidates = json['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) return '';
      final content = (candidates.first as Map<String, dynamic>)['content']
          as Map<String, dynamic>?;
      final parts = content?['parts'] as List?;
      if (parts == null) return '';
      final buffer = StringBuffer();
      for (final p in parts) {
        final t = (p as Map<String, dynamic>)['text'];
        if (t is String) buffer.write(t);
      }
      return buffer.toString();
    } catch (_) {
      return '';
    }
  }

  Future<String?> _discoverModel(http.Client client) async {
    try {
      final res = await client
          .get(Uri.parse('$_base/models?pageSize=200'), headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final models = (jsonDecode(res.body)['models'] as List?) ?? const [];
      final names = <String>[];
      for (final m in models) {
        final map = m as Map<String, dynamic>;
        final methods =
            (map['supportedGenerationMethods'] as List?)?.cast<String>() ??
                const <String>[];
        final name = _clean((map['name'] as String?) ?? '');
        if (!methods.contains('generateContent')) continue;
        if (!name.contains('flash')) continue;
        if (_excluded.any(name.contains)) continue;
        names.add(name);
      }
      if (names.isEmpty) return null;
      final latest = names.where((n) => n.endsWith('-latest')).toList()..sort();
      if (latest.isNotEmpty) return latest.first;
      names.sort();
      return names.last;
    } catch (_) {
      return null;
    }
  }

  String _explain(int code, String body) {
    var detail = '';
    try {
      final json = jsonDecode(body);
      detail = json['error']?['message']?.toString() ?? '';
    } catch (_) {}
    switch (code) {
      case 400:
        return 'Gemini a refusé la requête (400). $detail';
      case 401:
      case 403:
        return 'Clé API refusée (403). Vérifie-la dans app_config.dart. $detail';
      case 429:
        return "Trop de messages d'affilée ou quota gratuit atteint. "
            'Réessaie dans un moment.';
      case 500:
      case 503:
        return 'Gemini est surchargé en ce moment. Réessaie dans quelques secondes.';
      default:
        return 'Erreur Gemini ($code). $detail';
    }
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/reply_parser.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/services/memory_service.dart';
import 'package:nebula/services/settings_service.dart';

class LlmException implements Exception {
  LlmException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Client d'API compatible OpenAI (Groq par défaut, aussi OpenRouter, Cerebras,
/// Mistral, etc.). Les réponses arrivent en streaming.
class LlmService {
  String apiKey = AppConfig.llmApiKey;
  String baseUrl = AppConfig.llmBaseUrl;
  String model = AppConfig.llmModel;
  String visionModel = AppConfig.llmVisionModel;
  String nickname = '';
  String projectContext = '';
  String personaContext = '';
  String instructions = '';
  String memory = '';
  bool memoryEnabled = true;
  bool thinkingEnabled = true;
  String? _lastGoodVision;

  bool get needsKey => apiKey.trim().isEmpty;

  /// Charge la clé, le serveur, les modèles et la personnalisation enregistrés.
  Future<void> loadFromSettings() async {
    apiKey = (await SettingsService.getApiKey()) ?? AppConfig.llmApiKey;
    baseUrl = (await SettingsService.getBaseUrl()) ?? AppConfig.llmBaseUrl;
    model = (await SettingsService.getModel()) ?? AppConfig.llmModel;
    visionModel =
        (await SettingsService.getVisionModel()) ?? AppConfig.llmVisionModel;
    nickname = (await SettingsService.getNickname()) ?? '';
    instructions = (await SettingsService.getInstructions()) ?? '';
    memoryEnabled = await SettingsService.getMemoryEnabled();
    thinkingEnabled = await SettingsService.getThinking();
    memory = '';
    if (memoryEnabled) {
      try {
        memory = await MemoryService().promptBlock();
      } catch (_) {}
    }
  }

  /// Réponse complète (sans streaming), avec une consigne système dédiée.
  Future<String> complete(String prompt, {required String system}) async {
    final b = StringBuffer();
    await for (final c in streamReply(
      [ChatMessage.local('user', prompt)],
      systemOverride: system,
    )) {
      b.write(c);
    }
    return ReplyParser.parse(b.toString()).answer.trim();
  }

  String get _root => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  static const List<String> _skip = [
    'whisper', 'guard', 'tts', 'orpheus', 'embed', 'safeguard', 'moderation',
  ];
  static const List<String> _preferred = [
    'llama-3.3-70b-versatile',
    'openai/gpt-oss-120b',
    'openai/gpt-oss-20b',
  ];

  static const List<String> _days = [
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
  ];

  String _systemText(String? webContext) {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final b = StringBuffer(AppStrings.systemPrompt)
      ..write(' ${AppStrings.identity}')
      ..write(' Date et heure actuelles : ${now.year}-${two(now.month)}-${two(now.day)} '
          '${two(now.hour)}:${two(now.minute)} (${_days[now.weekday - 1]}).');
    if (nickname.trim().isNotEmpty) {
      b.write(" L'utilisateur s'appelle ${nickname.trim()}.");
    }
    if (instructions.trim().isNotEmpty) {
      b
        ..write("\n\nInstructions de l'utilisateur :\n")
        ..write(instructions.trim());
    }
    if (thinkingEnabled) {
      b
        ..write('\n\n')
        ..write(AppStrings.thinkingInstruction);
    }
    if (personaContext.trim().isNotEmpty) {
      b
        ..write('\n\n')
        ..write(personaContext.trim());
    }
    b
      ..write('\n\n')
      ..write(AppStrings.actionInstruction);
    if (projectContext.trim().isNotEmpty) {
      b
        ..write('\n\n')
        ..write(projectContext.trim());
    }
    if (memoryEnabled) {
      if (memory.trim().isNotEmpty) {
        b
          ..write("\n\nMémoire : ce que tu sais déjà de l'utilisateur grâce à vos "
              "conversations passées (utilise-la naturellement, sans la réciter) :\n")
          ..write(memory);
      }
      b
        ..write('\n\n')
        ..write(AppStrings.memoryInstruction);
    }
    if (webContext != null && webContext.trim().isNotEmpty) {
      b
        ..write('\n\nRésultats de recherche web :\n')
        ..write(webContext)
        ..write('Appuie-toi sur ces résultats pour répondre et cite tes sources '
            'avec [1], [2]… Si les résultats ne répondent pas à la question, dis-le.');
    }
    return b.toString();
  }

  Map<String, dynamic> _toMessage(ChatMessage m, {bool keepImages = true}) {
    final role = m.isUser ? 'user' : 'assistant';
    final buffer = StringBuffer(m.content);
    final images = <Attachment>[];
    // Les images créées par Ulysse ne repartent pas vers le modèle.
    for (final a in (m.isUser ? m.attachments : const <Attachment>[])) {
      if (a.isImage) {
        if (keepImages) {
          images.add(a);
        } else {
          buffer.write('\n[image envoyée plus tôt]');
        }
        continue;
      }
      var text = utf8.decode(a.bytes, allowMalformed: true);
      if (text.length > 30000) text = '${text.substring(0, 30000)}\n[…tronqué]';
      buffer
        ..write('\n\n--- Fichier : ${a.name} ---\n')
        ..write(text);
    }
    final text = buffer.toString().trim();
    if (images.isEmpty) return {'role': role, 'content': text};
    return {
      'role': role,
      'content': [
        {'type': 'text', 'text': text.isEmpty ? 'Décris cette image.' : text},
        for (final a in images)
          {
            'type': 'image_url',
            'image_url': {
              'url': 'data:${a.mimeType};base64,${base64Encode(a.bytes)}',
            },
          },
      ],
    };
  }

  Future<http.StreamedResponse> _send(
    http.Client client,
    String key,
    String modelName,
    List<ChatMessage> history,
    String? webContext,
    String? systemOverride,
  ) {
    ChatMessage? lastImg;
    for (final m in history) {
      if (m.isUser && m.attachments.any((a) => a.isImage)) lastImg = m;
    }
    final request = http.Request('POST', Uri.parse('$_root/chat/completions'))
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $key',
      })
      ..body = jsonEncode({
        'model': modelName,
        'stream': true,
        'temperature': 0.8,
        'messages': [
          {'role': 'system', 'content': systemOverride ?? _systemText(webContext)},
          for (final m in history) _toMessage(m, keepImages: identical(m, lastImg)),
        ],
      });
    return client.send(request).timeout(const Duration(seconds: 30));
  }

  Future<List<String>> _textFallbacks(String exclude) async {
    try {
      final ids = await listModels();
      int score(String id) {
        const prefs = ['llama', 'gemma', 'qwen', 'mistral', 'deepseek', 'gpt-oss'];
        for (var i = 0; i < prefs.length; i++) {
          if (id.contains(prefs[i])) return i;
        }
        return prefs.length;
      }

      final out = ids
          .where((id) =>
              id != exclude &&
              id != 'openrouter/free' &&
              !id.contains('vision') &&
              !id.contains('-vl'))
          .toList();
      out.sort((a, b) => score(a).compareTo(score(b)));
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Images : essaie plusieurs modèles gratuits capables de voir, jusqu'à ce qu'un réponde.
  Future<http.StreamedResponse> _sendVision(
    http.Client client,
    String key,
    List<ChatMessage> history,
    String? webContext,
    String? systemOverride,
  ) async {
    final candidates = <String>[];
    void add(String? m) {
      if (m != null && m.isNotEmpty && m != 'openrouter/free' && !candidates.contains(m)) {
        candidates.add(m);
      }
    }

    add(_lastGoodVision);
    add(visionModel);
    for (final m in await _visionModels(client, key)) {
      add(m);
    }
    if (candidates.isEmpty) candidates.add(visionModel);

    var tried = 0;
    for (final m in candidates) {
      if (tried >= 6) break;
      tried++;
      final res = await _send(client, key, m, history, webContext, systemOverride);
      if (res.statusCode == 200) {
        _lastGoodVision = m;
        return res;
      }
      if (res.statusCode == 401 || res.statusCode == 403) return res;
      await res.stream.drain<void>();
    }
    throw LlmException(
        "Aucun modèle gratuit d'analyse d'images n'est disponible pour le moment "
        '(ils sont souvent saturés). Réessaie dans un instant.');
  }

  Future<List<String>> _visionModels(http.Client client, String key) async {
    try {
      final res = await client.get(
        Uri.parse('$_root/models'),
        headers: {'Authorization': 'Bearer $key'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final data = (jsonDecode(res.body)['data'] as List?) ?? const [];
      final openrouter = _root.contains('openrouter');
      final out = <String>[];
      for (final m in data) {
        final map = m as Map<String, dynamic>;
        final id = (map['id'] ?? '').toString();
        if (id.isEmpty || _skip.any(id.contains)) continue;
        final arch = map['architecture'];
        final mods = arch is Map ? arch['input_modalities'] : null;
        final sees = mods is List
            ? mods.map((e) => e.toString()).contains('image')
            : ['scout', 'maverick', 'vision', '-vl', 'pixtral'].any(id.contains);
        if (!sees) continue;
        if (openrouter && !id.endsWith(':free')) continue;
        out.add(id);
      }
      int score(String id) {
        const prefs = ['gemini', 'llama-4', 'gemma', 'qwen', 'mistral', 'pixtral'];
        for (var i = 0; i < prefs.length; i++) {
          if (id.contains(prefs[i])) return i;
        }
        return prefs.length;
      }

      out.sort((a, b) => score(a).compareTo(score(b)));
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Renvoie la réponse morceau par morceau.
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? webContext,
    String? systemOverride,
    void Function()? onSent,
    void Function(String model)? onFallback,
    String? modelOverride,
  }) async* {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw LlmException(
          'Aucune clé API. Ouvre Réglages et colle ta clé (gratuite sur console.groq.com/keys).');
    }
    final hasImage =
        history.any((m) => m.isUser && m.attachments.any((a) => a.isImage));
    var useModel = modelOverride ?? (hasImage ? visionModel : model);

    final client = http.Client();
    try {
      http.StreamedResponse res = hasImage
          ? await _sendVision(client, key, history, webContext, systemOverride)
          : await _send(client, key, useModel, history, webContext, systemOverride);

      // Modèle retiré ou inconnu : on en cherche un autre automatiquement.
      if (res.statusCode == 404 || res.statusCode == 400) {
        final body = await res.stream.bytesToString();
        if (!body.toLowerCase().contains('model')) {
          throw LlmException(_explain(res.statusCode, body));
        }
        final found = await _discover(client, key, vision: hasImage);
        if (found == null || found == useModel) {
          throw LlmException(_explain(res.statusCode, body));
        }
        useModel = found;
        if (hasImage) {
          visionModel = found;
        } else {
          model = found;
        }
        res = await _send(client, key, useModel, history, webContext, systemOverride);
      }

      // Modèle saturé : on essaie automatiquement d'autres modèles gratuits.
      if (!hasImage && (res.statusCode == 429 || res.statusCode >= 500)) {
        final code = res.statusCode;
        final body = await res.stream.bytesToString();
        http.StreamedResponse? alt;
        for (final m in (await _textFallbacks(useModel)).take(3)) {
          final r2 = await _send(client, key, m, history, webContext, systemOverride);
          if (r2.statusCode == 200) {
            alt = r2;
            onFallback?.call(m);
            break;
          }
          await r2.stream.drain<void>();
        }
        if (alt == null) throw LlmException(_explain(code, body));
        res = alt;
      }

      if (res.statusCode != 200) {
        final body = await res.stream.bytesToString();
        throw LlmException(_explain(res.statusCode, body));
      }

      onSent?.call();
      SettingsService.incrementUsage();

      final lines = res.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 60), onTimeout: (sink) {
        sink.addError(TimeoutException('inactif'));
        sink.close();
      });
      var inReasoning = false;
      await for (final line in lines) {
        if (!line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload.isEmpty) continue;
        if (payload == '[DONE]') break;
        final parts = _extractParts(payload);
        if (parts.$1.isNotEmpty) {
          if (!inReasoning) {
            inReasoning = true;
            yield '<reflexion>';
          }
          yield parts.$1;
        }
        if (parts.$2.isNotEmpty) {
          if (inReasoning) {
            inReasoning = false;
            yield '</reflexion>';
          }
          yield parts.$2;
        }
      }
      if (inReasoning) yield '</reflexion>';
    } on LlmException {
      rethrow;
    } on TimeoutException {
      throw LlmException("Le serveur met trop de temps à répondre. Réessaie.");
    } on http.ClientException catch (e) {
      throw LlmException('Connexion impossible. Vérifie ton réseau. (${e.message})');
    } finally {
      client.close();
    }
  }

  /// (raisonnement, texte) contenus dans un morceau du flux.
  (String, String) _extractParts(String payload) {
    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;
      final choices = json['choices'] as List?;
      if (choices == null || choices.isEmpty) return ('', '');
      final delta = (choices.first as Map<String, dynamic>)['delta'];
      if (delta is! Map) return ('', '');
      final r = delta['reasoning'] ?? delta['reasoning_content'];
      final c = delta['content'];
      return (r is String ? r : '', c is String ? c : '');
    } catch (_) {
      return ('', '');
    }
  }

  Future<String?> _discover(http.Client client, String key,
      {required bool vision}) async {
    try {
      final res = await client.get(
        Uri.parse('$_root/models'),
        headers: {'Authorization': 'Bearer $key'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final data = (jsonDecode(res.body)['data'] as List?) ?? const [];
      final ids = data
          .map((m) => (m as Map<String, dynamic>)['id'].toString())
          .where((id) => !_skip.any(id.contains))
          .toList();
      if (vision) {
        final v = ids
            .where((id) => ['scout', 'maverick', 'vision'].any(id.contains))
            .toList();
        return v.isEmpty ? null : v.first;
      }
      for (final p in _preferred) {
        if (ids.contains(p)) return p;
      }
      return ids.isEmpty ? null : ids.first;
    } catch (_) {
      return null;
    }
  }

  /// Liste des modèles proposés par le serveur (gratuits uniquement sur OpenRouter).
  Future<List<String>> listModels() async {
    final key = apiKey.trim();
    try {
      final res = await http
          .get(
            Uri.parse('$_root/models'),
            headers: key.isEmpty ? {} : {'Authorization': 'Bearer $key'},
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw LlmException('Impossible de charger les modèles (${res.statusCode}).');
      }
      final data = (jsonDecode(res.body)['data'] as List?) ?? const [];
      var ids = data
          .map((m) => (m as Map<String, dynamic>)['id'].toString())
          .where((id) => !_skip.any(id.contains))
          .toList();
      if (_root.contains('openrouter')) {
        ids = ids
            .where((id) => id.endsWith(':free') || id == 'openrouter/free')
            .toList();
      }
      ids.sort();
      final i = ids.indexOf('openrouter/free');
      if (i > 0) {
        ids.removeAt(i);
        ids.insert(0, 'openrouter/free');
      }
      return ids;
    } on LlmException {
      rethrow;
    } on TimeoutException {
      throw LlmException('Le serveur met trop de temps à répondre.');
    } on http.ClientException {
      throw LlmException('Connexion impossible. Vérifie ton réseau.');
    }
  }

  String _explain(int code, String body) {
    var detail = '';
    try {
      final json = jsonDecode(body);
      detail = json['error']?['message']?.toString() ?? '';
    } catch (_) {}
    switch (code) {
      case 401:
      case 403:
        return 'Clé API refusée. Vérifie-la dans Réglages. $detail';
      case 413:
        return 'Message ou fichier trop volumineux pour le plan gratuit.';
      case 429:
        return "Trop de messages d'affilée ou quota gratuit atteint. "
            'Réessaie dans un moment.';
      case 500:
      case 502:
      case 503:
        return 'Le serveur est surchargé. Réessaie dans quelques secondes.';
      default:
        return 'Erreur du serveur ($code). $detail';
    }
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:nebula/models/search_result_model.dart';

class WebSearchException implements Exception {
  WebSearchException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Recherche web via Tavily. Sans clé, l'accès « keyless » gratuit est utilisé
/// (quota limité). Avec une clé gratuite (1 000 recherches par mois), pas de souci.
class WebSearchService {
  String tavilyKey = '';

  Future<List<SearchResult>> search(String query) async {
    final key = tavilyKey.trim();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (key.isEmpty)
        'X-Tavily-Access-Mode': 'keyless'
      else
        'Authorization': 'Bearer $key',
    };
    try {
      final res = await http
          .post(
            Uri.parse('https://api.tavily.com/search'),
            headers: headers,
            body: jsonEncode({
              'query': query,
              'max_results': 5,
              'search_depth': 'basic',
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 429 || res.statusCode == 432 || res.statusCode == 433) {
        throw WebSearchException(
            'Quota de recherche web atteint. Ajoute une clé Tavily gratuite dans Réglages.');
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw WebSearchException('Clé Tavily refusée. Vérifie-la dans Réglages.');
      }
      if (res.statusCode != 200) {
        throw WebSearchException('Recherche web indisponible (${res.statusCode}).');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (data['results'] as List?) ?? const [];
      return [
        for (final r in list)
          SearchResult(
            title: ((r as Map<String, dynamic>)['title'] ?? '').toString(),
            url: (r['url'] ?? '').toString(),
            snippet: _short((r['content'] ?? '').toString()),
          ),
      ];
    } on WebSearchException {
      rethrow;
    } on TimeoutException {
      throw WebSearchException('La recherche web met trop de temps. Réessaie.');
    } on http.ClientException {
      throw WebSearchException('Recherche web impossible : vérifie ton réseau.');
    }
  }

  String _short(String s) {
    final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length > 500 ? '${t.substring(0, 500)}…' : t;
  }
}

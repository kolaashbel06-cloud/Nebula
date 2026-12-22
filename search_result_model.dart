/// Un résultat de recherche web.
class SearchResult {
  const SearchResult({
    required this.title,
    required this.url,
    required this.snippet,
  });

  final String title;
  final String url;
  final String snippet;

  String get domain {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// Texte injecté dans le prompt pour que le modèle puisse s'appuyer dessus.
  static String formatForPrompt(List<SearchResult> results) {
    final b = StringBuffer();
    for (var i = 0; i < results.length; i++) {
      final r = results[i];
      b.writeln('[${i + 1}] ${r.title} (${r.url})');
      b.writeln(r.snippet);
      b.writeln();
    }
    return b.toString();
  }
}

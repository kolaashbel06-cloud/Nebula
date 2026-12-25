/// Résultat de l'analyse d'une réponse en cours de réception.
class ParsedReply {
  const ParsedReply({
    required this.thinking,
    required this.answer,
    required this.thinkingOpen,
  });

  /// Texte de réflexion (balises <reflexion> ou <think>), sans les balises.
  final String thinking;

  /// Texte de la réponse, sans la réflexion.
  final String answer;

  /// Vrai tant que la balise de réflexion n'est pas refermée (réflexion en cours).
  final bool thinkingOpen;
}

class ReplyParser {
  static final RegExp _closed = RegExp(
    r'<(reflexion|think)>(.*?)</\1>',
    dotAll: true,
    caseSensitive: false,
  );
  static final RegExp _openTag =
      RegExp(r'<(reflexion|think)>', caseSensitive: false);
  static const List<String> _prefixes = ['<reflexion>', '<think>'];

  static ParsedReply parse(String raw) {
    final thoughts = <String>[];
    var text = raw.replaceAllMapped(_closed, (m) {
      final t = (m.group(2) ?? '').trim();
      if (t.isNotEmpty) thoughts.add(t);
      return '';
    });

    var open = false;
    final m = _openTag.firstMatch(text);
    if (m != null) {
      final t = text.substring(m.end).trim();
      if (t.isNotEmpty) thoughts.add(t);
      text = text.substring(0, m.start);
      open = true;
    } else {
      // Début de balise coupé en fin de flux : « <refl »
      final lower = text.toLowerCase();
      outer:
      for (var k = 10; k >= 1; k--) {
        for (final pre in _prefixes) {
          if (k < pre.length && lower.endsWith(pre.substring(0, k))) {
            text = text.substring(0, text.length - k);
            break outer;
          }
        }
      }
    }
    return ParsedReply(
      thinking: thoughts.join('\n\n'),
      answer: text.trimLeft(),
      thinkingOpen: open,
    );
  }
}

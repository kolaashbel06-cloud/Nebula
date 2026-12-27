/// Prépare un texte pour la lecture à voix haute (sans symboles ni code).
class SpeechText {
  static String clean(String s) {
    var t = s.replaceAll(RegExp(r'```[\s\S]*?```'), ' (bloc de code) ');
    t = t.replaceAll(RegExp(r'```[\s\S]*$'), ' (bloc de code) ');
    t = t.replaceAll(RegExp(r'https?://\S+'), ' lien ');
    t = t.replaceAll(RegExp(r'[*_`#>•\[\]]'), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t;
  }
}

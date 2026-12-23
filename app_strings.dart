/// Textes de l'interface regroupés au même endroit.
class AppStrings {
  /// Consigne d'identité ajoutée au prompt système.
  static const String identity =
      "Tu as été créée par Belop : c'est lui qui a conçu et développé l'application "
      "Nébula. Si on te demande qui t'a créée, qui est ton créateur ou qui est "
      "derrière toi, tu réponds que c'est Belop. Tu fonctionnes grâce à un modèle de "
      "langage ; si on te demande précisément quel modèle ou quelle entreprise se "
      "trouve derrière, tu dis honnêtement que tu es propulsée par un modèle de langage "
      "dont tu ne connais pas les détails techniques. Tu ne prétends jamais être humaine.";

  static const String tagline = 'Ton assistant IA';
  static const String welcomeTitle = 'Bonjour, je suis Nébula';
  static const String welcomeSubtitle =
      'Pose-moi une question, ou choisis une idée pour démarrer.';
  static const String inputHint = 'Écris à Nébula…';
  static const String newChat = 'Nouvelle conversation';
  static const String settings = 'Réglages';
  static const String localMode =
      'Mode local : ajoute ta configuration Supabase pour sauvegarder '
      'tes conversations.';

  static const List<String> suggestions = [
    'Explique-moi les trous noirs simplement',
    "Aide-moi à écrire un e-mail pro",
    "Donne-moi une idée de recette rapide",
    'Raconte-moi une histoire courte',
  ];
}

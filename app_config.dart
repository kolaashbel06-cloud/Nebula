/// Configuration de Nébula.
/// Colle ici ta configuration Supabase (Project Settings > API).
class AppConfig {
  static const String appName = 'Nébula';

  // --- Gemini (API gratuite) ---
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: 'AQ.Ab8RN6LjzFrFCWMNhDKS542urOtPjAX4Kt4bLv5dE4D7LoxTjA',
  );

  /// Alias qui pointe toujours vers le dernier modèle Flash.
  /// Modifiable dans Réglages > Modèle Gemini.
  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-flash-latest',
  );

  // --- Supabase (projet "nebula", clé publique publishable) ---
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ssidwcplhiidihtnbbgh.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_xeIS87xp1vSRpMnkR8pXRA_ZRqCiqZt',
  );

  static bool get hasSupabase =>
      supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;

  static const String systemPrompt =
      'Tu es Nébula, un assistant IA conversationnel au ton chaleureux, '
      'curieux et un peu poétique créé par Belop. Tu réponds dans la langue de '
      "l'utilisateur (français par défaut), de façon claire et concise. "
      'Tu utilises un Markdown simple (**gras**, listes, blocs de code) '
      "quand c'est utile. Si tu ne sais pas, tu le dis honnêtement.";
}

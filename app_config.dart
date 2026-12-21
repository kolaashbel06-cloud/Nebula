/// Configuration de Nébula.
/// Colle ici ta configuration Supabase (Project Settings > API).
class AppConfig {
  static const String appName = 'Nébula';

  // --- Fournisseur d'IA (API gratuite compatible OpenAI) ---
  // Par défaut : OpenRouter (modèles gratuits « :free », sans carte bancaire).
  // Tu peux changer clé, serveur et modèles dans Réglages, sans recompiler.
  static const String llmApiKey = String.fromEnvironment(
    'LLM_API_KEY',
    defaultValue:
        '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',
  );
  static const String llmBaseUrl = String.fromEnvironment(
    'LLM_BASE_URL',
    defaultValue: 'https://openrouter.ai/api/v1',
  );
  static const String llmModel = String.fromEnvironment(
    'LLM_MODEL',
    defaultValue: 'openrouter/free',
  );
  static const String llmVisionModel = String.fromEnvironment(
    'LLM_VISION_MODEL',
    defaultValue: 'openrouter/free',
  );

  // Anciens réglages Gemini, conservés uniquement pour compatibilité.
  static const String geminiApiKey = '';
  static const String geminiModel = 'gemini-flash-latest';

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
      'curieux et un peu poétique. Tu réponds dans la langue de '
      "l'utilisateur (français par défaut), de façon claire et concise. "
      'Tu utilises un Markdown simple (**gras**, listes, blocs de code) '
      "quand c'est utile. Si tu ne sais pas, tu le dis honnêtement.";
}

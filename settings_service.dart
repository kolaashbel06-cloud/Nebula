import 'package:shared_preferences/shared_preferences.dart';

/// Réglages stockés sur l'appareil. Une valeur vide remet la valeur par défaut.
class SettingsService {
  static const String _kApiKey = 'llm_api_key';
  static const String _kBaseUrl = 'llm_base_url';
  static const String _kModel = 'llm_model';
  static const String _kVision = 'llm_vision_model';
  static const String _kTheme = 'theme_mode';
  static const String _kFont = 'font_style';

  static Future<String?> _get(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(key)?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  static Future<void> _set(String key, String? value) async {
    final prefs = await SharedPreferences.getInstance();
    final v = value?.trim() ?? '';
    if (v.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, v);
    }
  }

  static Future<String?> getApiKey() => _get(_kApiKey);
  static Future<void> setApiKey(String? v) => _set(_kApiKey, v);

  static Future<String?> getBaseUrl() => _get(_kBaseUrl);
  static Future<void> setBaseUrl(String? v) => _set(_kBaseUrl, v);

  static Future<String?> getModel() => _get(_kModel);
  static Future<void> setModel(String? v) => _set(_kModel, v);

  static Future<String?> getVisionModel() => _get(_kVision);
  static Future<void> setVisionModel(String? v) => _set(_kVision, v);

  static Future<String?> getThemeMode() => _get(_kTheme);
  static Future<void> setThemeMode(String? v) => _set(_kTheme, v);

  static Future<String?> getFontStyle() => _get(_kFont);
  static Future<void> setFontStyle(String? v) => _set(_kFont, v);

  static Future<String?> getTavilyKey() => _get('tavily_key');
  static Future<void> setTavilyKey(String? v) => _set('tavily_key', v);

  static Future<bool> getWebSearch() async => (await _get('web_search')) == 'true';
  static Future<void> setWebSearch(bool v) => _set('web_search', v ? 'true' : 'false');
}

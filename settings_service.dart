import 'dart:convert';

import 'package:crypto/crypto.dart';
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

  static Future<bool> _getBool(String key, bool fallback) async {
    final v = await _get(key);
    return v == null ? fallback : v == 'true';
  }

  static Future<void> _setBool(String key, bool v) => _set(key, v ? 'true' : 'false');

  // Personnalisation
  static Future<String?> getNickname() => _get('nickname');
  static Future<void> setNickname(String? v) => _set('nickname', v);
  static Future<String?> getInstructions() => _get('instructions');
  static Future<void> setInstructions(String? v) => _set('instructions', v);

  // Application
  static Future<bool> getHaptics() => _getBool('haptics', true);
  static Future<void> setHaptics(bool v) => _setBool('haptics', v);

  // Confidentialité
  static Future<bool> getSaveHistory() => _getBool('save_history', true);
  static Future<void> setSaveHistory(bool v) => _setBool('save_history', v);

  // Verrouillage par code
  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('nebula:$pin')).toString();
  static Future<String?> getPinHash() => _get('pin_hash');
  static Future<void> setPinHash(String? v) => _set('pin_hash', v);

  // Voix et dictée
  static Future<String> getSttLang() async => (await _get('stt_lang')) ?? 'auto';
  static Future<void> setSttLang(String v) => _set('stt_lang', v);
  static Future<bool> getSttAutoSend() => _getBool('stt_autosend', false);
  static Future<void> setSttAutoSend(bool v) => _setBool('stt_autosend', v);

  // Rétrospective (texte généré, gardé par mois)
  static Future<String?> getRetro(String monthKey) => _get('retro_$monthKey');
  static Future<void> setRetro(String monthKey, String? v) => _set('retro_$monthKey', v);

  // Mémoire
  static Future<bool> getMemoryEnabled() => _getBool('memory_enabled', true);
  static Future<void> setMemoryEnabled(bool v) => _setBool('memory_enabled', v);

  static Future<List<String>> getLocalMemories() async {
    final raw = await _get('local_memories');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> setLocalMemories(List<String> items) =>
      _set('local_memories', items.isEmpty ? null : jsonEncode(items));

  // Réponse en arrière-plan
  static Future<bool> getBackground() => _getBool('background', true);
  static Future<void> setBackground(bool v) => _setBool('background', v);

  // Création d'images (Cloudflare Workers AI)
  static Future<String?> getCfAccount() => _get('cf_account');
  static Future<void> setCfAccount(String? v) => _set('cf_account', v);
  static Future<String?> getCfToken() => _get('cf_token');
  static Future<void> setCfToken(String? v) => _set('cf_token', v);
  static Future<String?> getCfModel() => _get('cf_model');
  static Future<void> setCfModel(String? v) => _set('cf_model', v);

  // Réflexion visible
  static Future<bool> getThinking() => _getBool('thinking', true);
  static Future<void> setThinking(bool v) => _setBool('thinking', v);

  // Titres automatiques
  static Future<bool> getAutoTitle() => _getBool('auto_title', true);
  static Future<void> setAutoTitle(bool v) => _setBool('auto_title', v);

  // Compteur de requêtes du jour (approximatif, remis à zéro à 00:00 UTC)
  static String _today() {
    final n = DateTime.now().toUtc();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  static Future<int> getUsageToday() async {
    final d = await _get('usage_date');
    if (d != _today()) return 0;
    return int.tryParse((await _get('usage_count')) ?? '0') ?? 0;
  }

  static Future<void> incrementUsage() async {
    final today = _today();
    final d = await _get('usage_date');
    var n = 0;
    if (d == today) n = int.tryParse((await _get('usage_count')) ?? '0') ?? 0;
    await _set('usage_date', today);
    await _set('usage_count', '${n + 1}');
  }

  static Future<int> getUsageLimit() async =>
      int.tryParse((await _get('usage_limit')) ?? '') ?? 50;
  static Future<void> setUsageLimit(int v) => _set('usage_limit', v.toString());
}

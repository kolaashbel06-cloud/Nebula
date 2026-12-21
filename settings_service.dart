import 'package:shared_preferences/shared_preferences.dart';

/// Réglages stockés sur l'appareil.
class SettingsService {
  static const String _kModel = 'gemini_model';

  static Future<String?> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kModel);
  }

  /// Une valeur vide ou nulle remet le modèle par défaut.
  static Future<void> setModel(String? value) async {
    final prefs = await SharedPreferences.getInstance();
    final v = value?.trim() ?? '';
    if (v.isEmpty) {
      await prefs.remove(_kModel);
    } else {
      await prefs.setString(_kModel, v);
    }
  }
}

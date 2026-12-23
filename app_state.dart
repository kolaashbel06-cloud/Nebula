import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/services/settings_service.dart';

/// Réglages d'apparence, observables par toute l'appli.
class AppState {
  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  static final ValueNotifier<bool> haptics = ValueNotifier<bool>(true);

  /// Petite vibration, si le retour haptique est activé.
  static void haptic() {
    if (haptics.value) HapticFeedback.lightImpact();
  }

  /// "serif" (défaut), "sans" ou "system".
  static final ValueNotifier<String> fontStyle = ValueNotifier<String>('serif');

  static Future<void> load() async {
    haptics.value = await SettingsService.getHaptics();
    final t = await SettingsService.getThemeMode();
    themeMode.value = switch (t) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    final f = await SettingsService.getFontStyle();
    fontStyle.value = (f == 'sans' || f == 'system') ? f! : 'serif';
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await SettingsService.setThemeMode(mode.name);
  }

  static Future<void> setHaptics(bool v) async {
    haptics.value = v;
    await SettingsService.setHaptics(v);
  }

  static Future<void> setFontStyle(String font) async {
    fontStyle.value = font;
    await SettingsService.setFontStyle(font);
  }
}

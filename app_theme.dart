import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette de Ulysse, tirée de l'icône : bleu marine + blanc.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceHigh,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.danger,
    this.fontStyle = 'serif',
  });

  final Color bg;
  final Color surface;
  final Color surfaceHigh;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color danger;

  /// "serif" (défaut), "sans" ou "system".
  final String fontStyle;

  static const Color navy = Color(0xFF020B4D);

  static const AppPalette light = AppPalette(
    bg: Color(0xFFF7F8FC),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFECEEF7),
    border: Color(0xFFD9DCEB),
    text: Color(0xFF0B0F33),
    muted: Color(0xFF5B6188),
    accent: navy,
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFC62840),
  );

  static const AppPalette dark = AppPalette(
    bg: Color(0xFF080A1A),
    surface: Color(0xFF12152E),
    surfaceHigh: Color(0xFF1C2045),
    border: Color(0xFF2B3060),
    text: Color(0xFFF2F4FF),
    muted: Color(0xFF9AA0CC),
    accent: Color(0xFFFFFFFF),
    onAccent: navy,
    danger: Color(0xFFFF8FA3),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? dark;

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceHigh,
    Color? border,
    Color? text,
    Color? muted,
    Color? accent,
    Color? onAccent,
    Color? danger,
    String? fontStyle,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      danger: danger ?? this.danger,
      fontStyle: fontStyle ?? this.fontStyle,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      fontStyle: t < 0.5 ? fontStyle : other.fontStyle,
    );
  }
}

/// Police du contenu (messages, saisie), choisie dans Réglages > Apparence.
class AppFonts {
  static TextStyle content(
    BuildContext context, {
    double size = 16,
    Color? color,
    FontWeight? weight,
    double height = 1.5,
  }) {
    final p = AppPalette.of(context);
    final base = TextStyle(
      fontSize: size,
      color: color ?? p.text,
      fontWeight: weight,
      height: height,
    );
    switch (p.fontStyle) {
      case 'serif':
        return GoogleFonts.sourceSerif4(textStyle: base);
      case 'sans':
        return GoogleFonts.inter(textStyle: base);
      default:
        return base;
    }
  }
}

class AppTheme {
  /// Rayon utilisé pour obtenir des pilules.
  static const double pillRadius = 999;

  static OutlineInputBorder pillBorder(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(pillRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static ThemeData build(Brightness brightness, String fontStyle) {
    final p = (brightness == Brightness.dark ? AppPalette.dark : AppPalette.light)
        .copyWith(fontStyle: fontStyle);
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accent,
      onSecondary: p.onAccent,
      error: p.danger,
      onError: p.onAccent,
      surface: p.bg,
      onSurface: p.text,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      extensions: [p],
      textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: p.text,
        titleTextStyle: TextStyle(
          color: p.text,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        hintStyle: TextStyle(color: p.muted),
        prefixIconColor: p.muted,
        suffixIconColor: p.muted,
        border: pillBorder(p.border),
        enabledBorder: pillBorder(p.border),
        disabledBorder: pillBorder(p.border.withValues(alpha: 0.5)),
        focusedBorder: pillBorder(p.accent, 1.4),
        errorBorder: pillBorder(p.danger, 1.2),
        focusedErrorBorder: pillBorder(p.danger, 1.6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.accent,
        contentTextStyle: TextStyle(color: p.onAccent),
        behavior: SnackBarBehavior.floating,
        shape: const StadiumBorder(),
      ),
      dividerTheme: DividerThemeData(color: p.border),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.28),
        selectionHandleColor: p.accent,
      ),
    );
  }
}

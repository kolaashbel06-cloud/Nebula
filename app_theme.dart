import 'package:flutter/material.dart';

/// Identité visuelle de Nébula : deux couleurs, indigo profond + lilas lumineux.
class NebulaColors {
  static const Color indigo = Color(0xFF14093A);
  static const Color lilac = Color(0xFFC77DFF);
  static const Color text = Color(0xFFF3E6FF);
  static const Color danger = Color(0xFFFF8FA3);

  static Color lilacA(double alpha) => lilac.withValues(alpha: alpha);
  static Color indigoA(double alpha) => indigo.withValues(alpha: alpha);
}

class AppTheme {
  /// Rayon utilisé partout pour obtenir des pilules.
  static const double pillRadius = 999;

  static OutlineInputBorder pillBorder(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(pillRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: NebulaColors.lilac,
      onPrimary: NebulaColors.indigo,
      secondary: NebulaColors.lilac,
      onSecondary: NebulaColors.indigo,
      surface: NebulaColors.indigo,
      onSurface: NebulaColors.text,
      error: NebulaColors.danger,
      onError: NebulaColors.indigo,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
    );
    return base.copyWith(
      scaffoldBackgroundColor: NebulaColors.indigo,
      textTheme: base.textTheme.apply(
        bodyColor: NebulaColors.text,
        displayColor: NebulaColors.text,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: NebulaColors.text,
        titleTextStyle: TextStyle(
          color: NebulaColors.text,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NebulaColors.lilacA(0.10),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        hintStyle: TextStyle(color: NebulaColors.lilacA(0.55)),
        prefixIconColor: NebulaColors.lilacA(0.8),
        suffixIconColor: NebulaColors.lilacA(0.8),
        border: pillBorder(NebulaColors.lilacA(0.25)),
        enabledBorder: pillBorder(NebulaColors.lilacA(0.25)),
        disabledBorder: pillBorder(NebulaColors.lilacA(0.12)),
        focusedBorder: pillBorder(NebulaColors.lilac, 1.6),
        errorBorder: pillBorder(NebulaColors.danger, 1.2),
        focusedErrorBorder: pillBorder(NebulaColors.danger, 1.6),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: NebulaColors.lilac,
        contentTextStyle: TextStyle(color: NebulaColors.indigo),
        behavior: SnackBarBehavior.floating,
        shape: StadiumBorder(),
      ),
      dividerTheme: DividerThemeData(color: NebulaColors.lilacA(0.15)),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: NebulaColors.lilac,
        selectionColor: NebulaColors.lilacA(0.35),
        selectionHandleColor: NebulaColors.lilac,
      ),
    );
  }
}

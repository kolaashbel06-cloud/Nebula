import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Champ de saisie en pilule très arrondie, utilisé dans toute l'appli.
class PillTextField extends StatelessWidget {
  const PillTextField({
    super.key,
    this.controller,
    this.hint,
    this.icon,
    this.prefix,
    this.obscure = false,
    this.keyboardType,
    this.minLines = 1,
    this.maxLines = 1,
    this.onSubmitted,
    this.onChanged,
    this.textInputAction,
    this.suffix,
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final Widget? prefix;
  final bool obscure;
  final TextInputType? keyboardType;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final Widget? suffix;
  final bool autofocus;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final multiline = !obscure && maxLines != 1;
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: autofocus,
      obscureText: obscure,
      minLines: multiline ? minLines : 1,
      maxLines: multiline ? maxLines : 1,
      keyboardType:
          keyboardType ?? (multiline ? TextInputType.multiline : TextInputType.text),
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      style: AppFonts.content(context, size: 16, height: 1.3),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.muted),
        prefixIcon: prefix ?? (icon == null ? null : Icon(icon)),
        suffixIcon: suffix,
        filled: true,
        fillColor: p.surface,
        border: AppTheme.pillBorder(p.border),
        enabledBorder: AppTheme.pillBorder(p.border),
        disabledBorder: AppTheme.pillBorder(p.border.withValues(alpha: 0.5)),
        focusedBorder: AppTheme.pillBorder(p.accent, 1.4),
      ),
    );
  }
}

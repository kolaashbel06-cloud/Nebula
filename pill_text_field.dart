import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Champ de saisie en pilule très arrondie, utilisé partout dans l'appli.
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
  final TextInputAction? textInputAction;
  final Widget? suffix;
  final bool autofocus;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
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
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: prefix ?? (icon == null ? null : Icon(icon)),
        suffixIcon: suffix,
        filled: true,
        fillColor: NebulaColors.lilacA(0.10),
        border: AppTheme.pillBorder(NebulaColors.lilacA(0.25)),
        enabledBorder: AppTheme.pillBorder(NebulaColors.lilacA(0.25)),
        disabledBorder: AppTheme.pillBorder(NebulaColors.lilacA(0.12)),
        focusedBorder: AppTheme.pillBorder(NebulaColors.lilac, 1.6),
      ),
    );
  }
}

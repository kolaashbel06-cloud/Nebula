import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Bouton en pilule, plein (lilas) ou contour.
class NebulaButton extends StatelessWidget {
  const NebulaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final fg = outlined ? NebulaColors.lilac : NebulaColors.indigo;
    return Opacity(
      opacity: enabled || loading ? 1 : 0.55,
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: outlined ? Colors.transparent : NebulaColors.lilac,
          shape: StadiumBorder(
            side: outlined
                ? BorderSide(color: NebulaColors.lilacA(0.55))
                : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                    )
                  else ...[
                    if (icon != null) ...[
                      Icon(icon, color: fg, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        color: fg,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Fond uni de l'appli (suit le thème clair ou sombre).
class NebulaBackground extends StatelessWidget {
  const NebulaBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: AppPalette.of(context).bg, child: child);
  }
}

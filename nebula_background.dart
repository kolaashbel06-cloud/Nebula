import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Fond étoilé avec des halos de nébuleuse.
class NebulaBackground extends StatelessWidget {
  const NebulaBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: NebulaColors.indigo),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topRight,
              radius: 1.2,
              colors: [NebulaColors.lilacA(0.26), NebulaColors.lilacA(0)],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.bottomLeft,
              radius: 1.0,
              colors: [NebulaColors.lilacA(0.14), NebulaColors.lilacA(0)],
            ),
          ),
        ),
        RepaintBoundary(child: CustomPaint(painter: _StarsPainter())),
        child,
      ],
    );
  }
}

class _StarsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42);
    final paint = Paint();
    for (var i = 0; i < 80; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height;
      final r = rnd.nextDouble() * 1.4 + 0.3;
      paint.color = NebulaColors.lilacA(rnd.nextDouble() * 0.5 + 0.1);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A soft, faded landscape painted in code (no image assets, fully offline):
/// a hazy moon, a few faint stars, layered misty hills and quiet pines.
/// It sits behind every screen so the glass panels have something gentle to
/// blur. Colours are kept low-contrast on purpose: it should feel like a
/// memory of a place, never compete with the text.
class Scenery extends StatelessWidget {
  const Scenery({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: _ScenePainter())),
          _MistDrift(),
        ],
      ),
    );
  }
}

class _Layer {
  final double base; // fraction of height where the ridge sits
  final double amp; // ridge height variation (fraction of height)
  final double phase;
  final double freq;
  final Color color;
  final double alpha;
  const _Layer(this.base, this.amp, this.phase, this.freq, this.color, this.alpha);
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  static const _layers = <_Layer>[
    _Layer(0.50, 0.050, 0.6, 1.0, Color(0xFF4A7FA8), 0.26),
    _Layer(0.58, 0.045, 2.1, 1.3, Color(0xFF3A7686), 0.30),
    _Layer(0.67, 0.040, 4.0, 1.1, Color(0xFF357A5C), 0.36),
    _Layer(0.77, 0.036, 1.3, 1.6, Color(0xFF3F8040), 0.42),
    _Layer(0.88, 0.030, 3.3, 1.2, Color(0xFF1E4A3C), 0.55),
  ];

  /// Global softness: lower is fainter.
  static const _k = 0.72;

  static double _ridge(_Layer l, double t, double h) {
    final x = t * math.pi * 2 * l.freq;
    final v = math.sin(x + l.phase) * 0.55 +
        math.sin(x * 2.3 + l.phase * 1.7) * 0.30 +
        math.sin(x * 4.1 + l.phase * 0.6) * 0.15;
    return (l.base + v * l.amp) * h;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    // Moon glow: a wide, very soft halo with a faint disc in the middle.
    final moon = Offset(w * 0.74, h * 0.19);
    canvas.drawCircle(
      moon,
      w * 0.75,
      Paint()
        ..shader = ui.Gradient.radial(moon, w * 0.75, [
          const Color(0xFFCDE8D0).withValues(alpha: 0.20),
          const Color(0xFF9CC7D8).withValues(alpha: 0.07),
          const Color(0x00000000),
        ], [0.0, 0.45, 1.0]),
    );
    canvas.drawCircle(
      moon,
      w * 0.07,
      Paint()
        ..color = const Color(0xFFF1F6E4).withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // Stars: deterministic so they never jump between frames.
    final rnd = math.Random(7);
    final star = Paint();
    for (var i = 0; i < 46; i++) {
      final x = rnd.nextDouble() * w;
      final y = rnd.nextDouble() * h * 0.38;
      final fade = 1 - y / (h * 0.38); // fainter toward the horizon
      star.color = Colors.white.withValues(alpha: (0.10 + rnd.nextDouble() * 0.30) * fade);
      canvas.drawCircle(Offset(x, y), 0.6 + rnd.nextDouble() * 1.0, star);
    }

    // Hills, far to near, with haze between them (atmospheric perspective).
    for (var i = 0; i < _layers.length; i++) {
      final l = _layers[i];
      final path = Path()..moveTo(0, h);
      const step = 6.0;
      for (double x = 0; x <= w + step; x += step) {
        path.lineTo(x, _ridge(l, x / w, h));
      }
      path
        ..lineTo(w, h)
        ..close();

      final top = (l.base - l.amp) * h;
      final haze = Color.lerp(l.color, const Color(0xFFB7D6E6), 0.40)!;
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [
            haze.withValues(alpha: l.alpha * _k),
            l.color.withValues(alpha: l.alpha * 0.85 * _k),
          ]),
      );

      // Mist band resting on the ridge line.
      final mistTop = top - h * 0.01;
      final mistRect = Rect.fromLTWH(0, mistTop, w, h * 0.12);
      canvas.drawRect(
        mistRect,
        Paint()
          ..shader = ui.Gradient.linear(mistRect.topCenter, mistRect.bottomCenter, [
            const Color(0x00DCEEF5),
            const Color(0xFFDCEEF5).withValues(alpha: 0.06 + i * 0.008),
            const Color(0x00DCEEF5),
          ], [0.0, 0.5, 1.0]),
      );
    }

    // Quiet pines along the nearest ridge.
    final near = _layers.last;
    final pine = Paint()..color = const Color(0xFF0F2F2A).withValues(alpha: 0.38);
    final pr = math.Random(21);
    for (var i = 0; i < 14; i++) {
      final t = (i + 0.3 + pr.nextDouble() * 0.5) / 14;
      final x = t * w;
      final base = _ridge(near, t, h) + 6;
      final ph = h * (0.035 + pr.nextDouble() * 0.035);
      final pw = ph * 0.42;
      for (var k = 0; k < 3; k++) {
        final yTop = base - ph + k * ph * 0.26;
        final half = pw * (0.45 + k * 0.28);
        canvas.drawPath(
          Path()
            ..moveTo(x, yTop)
            ..lineTo(x - half, yTop + ph * 0.42)
            ..lineTo(x + half, yTop + ph * 0.42)
            ..close(),
          pine,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Two slow banks of mist that drift sideways. Cheap: the blobs are painted
/// once and only translated, and the animation is skipped entirely when the
/// device asks for reduced motion.
class _MistDrift extends StatefulWidget {
  const _MistDrift();

  @override
  State<_MistDrift> createState() => _MistDriftState();
}

class _MistDriftState extends State<_MistDrift> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 120));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bank(double width, double height, double alpha) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        gradient: RadialGradient(
          colors: [
            const Color(0xFFDCEEF5).withValues(alpha: alpha),
            const Color(0x00DCEEF5),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    final a = RepaintBoundary(child: _bank(w * 1.1, h * 0.12, 0.10));
    final b = RepaintBoundary(child: _bank(w * 1.4, h * 0.10, 0.08));
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * math.pi * 2;
        return Stack(
          children: [
            Positioned(
              top: h * 0.60,
              left: -w * 0.2 + math.sin(t) * w * 0.12,
              child: a,
            ),
            Positioned(
              top: h * 0.74,
              left: -w * 0.35 + math.sin(t + 2.2) * w * 0.15,
              child: b,
            ),
          ],
        );
      },
    );
  }
}

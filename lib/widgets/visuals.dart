import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SceneInfo {
  final String stem;
  final String name;
  final bool night;
  const SceneInfo(this.stem, this.name, this.night);
  String get asset => 'assets/scenes/$stem.jpg';
}

/// Order alternates light / dark so "all scenes" feels like a slow journey.
const List<SceneInfo> kScenes = [
  SceneInfo('dawn_ridges', 'Dawn Ridges', false),
  SceneInfo('aurora_night', 'Aurora', true),
  SceneInfo('ocean_sunrise', 'Ocean Sunrise', false),
  SceneInfo('lake_moon', 'Moon Lake', true),
  SceneInfo('forest_mist', 'Misty Forest', false),
  SceneInfo('milky_way', 'Milky Way', true),
  SceneInfo('cloud_sea', 'Above the Clouds', false),
  SceneInfo('meadow_hills', 'Green Hills', false),
];

List<SceneInfo> scenesFor(String set, {bool nightOnly = false}) {
  if (set != 'all') {
    final s = kScenes.where((e) => e.stem == set).toList();
    if (s.isNotEmpty) return s;
  }
  if (nightOnly) return kScenes.where((e) => e.night).toList();
  return kScenes;
}

/// Full-screen, high-resolution scenes that crossfade slowly while drifting and
/// zooming (a "Ken Burns" move), so a still image feels like calm video.
class SceneSlideshow extends StatefulWidget {
  final List<SceneInfo> scenes;
  final int seconds;
  final bool running;
  const SceneSlideshow({super.key, required this.scenes, this.seconds = 16, this.running = true});

  @override
  State<SceneSlideshow> createState() => _SceneSlideshowState();
}

class _SceneSlideshowState extends State<SceneSlideshow> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _i = Random().nextInt(max(1, widget.scenes.length));
    _schedule();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheNext();
  }

  @override
  void didUpdateWidget(covariant SceneSlideshow old) {
    super.didUpdateWidget(old);
    if (old.scenes.length != widget.scenes.length || old.seconds != widget.seconds || old.scenes.first.stem != widget.scenes.first.stem) {
      _i = 0;
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: max(6, widget.seconds)), (_) {
      if (!mounted || !widget.running || widget.scenes.length < 2) return;
      setState(() => _i = (_i + 1) % widget.scenes.length);
      _precacheNext();
    });
  }

  void _precacheNext() {
    if (widget.scenes.length < 2) return;
    final next = widget.scenes[(_i + 1) % widget.scenes.length];
    precacheImage(ResizeImage(AssetImage(next.asset), width: 1080), context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = widget.scenes[_i % widget.scenes.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 3200),
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      child: _KenBurns(key: ValueKey('${scene.stem}-$_i'), asset: scene.asset, seconds: widget.seconds + 6, seed: _i),
    );
  }
}

class _KenBurns extends StatefulWidget {
  final String asset;
  final int seconds;
  final int seed;
  const _KenBurns({super.key, required this.asset, required this.seconds, required this.seed});

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds))..forward();
  late final Random _r = Random(widget.seed * 7919 + 13);
  late final bool _zoomIn = widget.seed.isEven;
  late final double _dx = (_r.nextDouble() * 2 - 1);
  late final double _dy = (_r.nextDouble() * 2 - 1) * 0.6;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      return AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = Curves.easeInOutSine.transform(_c.value);
          final scale = _zoomIn ? 1.10 + 0.10 * t : 1.20 - 0.10 * t;
          final maxX = box.maxWidth * (scale - 1) / 2 * 0.9;
          final maxY = box.maxHeight * (scale - 1) / 2 * 0.9;
          final p = (t - 0.5) * 2; // -1..1
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..translateByDouble(_dx * maxX * p, _dy * maxY * p, 0, 1)
              ..scaleByDouble(scale, scale, 1, 1),
            child: child,
          );
        },
        child: Image.asset(
          widget.asset,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: 1080,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
        ),
      );
    });
  }
}

/// Slowly drifting points of light. Adds gentle life on top of the stills.
class FloatingMotes extends StatefulWidget {
  final int count;
  final Color color;
  const FloatingMotes({super.key, this.count = 34, this.color = Colors.white});

  @override
  State<FloatingMotes> createState() => _FloatingMotesState();
}

class _FloatingMotesState extends State<FloatingMotes> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 90))..repeat();
  late final List<List<double>> _m;

  @override
  void initState() {
    super.initState();
    final r = Random(5);
    _m = List.generate(widget.count, (_) => [r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 2.2, 0.4 + r.nextDouble() * 1.2, r.nextDouble() * 6.28]);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(painter: _MotePainter(_m, _c.value * 90, widget.color), size: Size.infinite),
        ),
      ),
    );
  }
}

class _MotePainter extends CustomPainter {
  final List<List<double>> motes;
  final double t;
  final Color color;
  _MotePainter(this.motes, this.t, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (final m in motes) {
      final speed = m[3] * 0.006;
      final y = 1 - ((m[1] + t * speed) % 1);
      final x = (m[0] + sin(t * 0.08 + m[4]) * 0.03) % 1;
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 0.5 * m[3] + m[4]));
      glow.color = color.withValues(alpha: 0.38 * tw);
      canvas.drawCircle(Offset(x * size.width, y * size.height), m[2], glow);
    }
  }

  @override
  bool shouldRepaint(covariant _MotePainter old) => old.t != t;
}

/// Guided breathing: in for 4s, out for 6s (longer exhale = calmer).
class BreathingRing extends StatefulWidget {
  final double size;
  final Color color;
  final bool showLabel;
  const BreathingRing({super.key, this.size = 230, this.color = BA.greenSoft, this.showLabel = true});

  @override
  State<BreathingRing> createState() => _BreathingRingState();
}

class _BreathingRingState extends State<BreathingRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // 0..1 expansion for a given phase of the 10 s cycle
  double _expand(double v) {
    if (v < 0.4) return Curves.easeInOutSine.transform(v / 0.4);
    return 1 - Curves.easeInOutSine.transform((v - 0.4) / 0.6);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final e = _expand(_c.value);
        final s = widget.size * (0.58 + 0.42 * e);
        final inhale = _c.value < 0.4;
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(alignment: Alignment.center, children: [
            // outer soft halo
            Container(
              width: s * 1.12,
              height: s * 1.12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [widget.color.withValues(alpha: 0.22 * e + 0.06), widget.color.withValues(alpha: 0)]),
              ),
            ),
            ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Colors.white.withValues(alpha: 0.20), widget.color.withValues(alpha: 0.12)],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.4),
                  ),
                ),
              ),
            ),
            if (widget.showLabel)
              Text(inhale ? 'Breathe in' : 'Breathe out',
                  style: TextStyle(
                    fontSize: 17,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.92),
                    shadows: const [Shadow(color: Colors.black38, blurRadius: 8)],
                  )),
          ]),
        );
      },
    );
  }
}

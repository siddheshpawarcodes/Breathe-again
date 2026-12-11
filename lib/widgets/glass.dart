import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'scenery.dart';

/// Deep navy→slate gradient with soft colour orbs. The orbs give the glass
/// panels something to refract, which is what makes glassmorphism read well.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [BA.navy, Color(0xFF173A5A), Color(0xFF1B3F52), BA.slate],
              stops: [0.0, 0.38, 0.70, 1.0],
            ),
          ),
        ),
        const Positioned(top: -140, right: -110, child: _Orb(size: 400, color: Color(0xFF8FBF4A), opacity: 0.16)),
        const Positioned(top: 300, left: -170, child: _Orb(size: 360, color: Color(0xFF4F95C9), opacity: 0.14)),
        const Positioned(bottom: -160, right: -90, child: _Orb(size: 360, color: BA.crimson, opacity: 0.08)),
        const Scenery(),
        child,
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;
  const _Orb({required this.size, required this.color, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final double blur;
  final Color? tint;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double fillOpacity;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = 26,
    this.blur = 26,
    this.tint,
    this.onTap,
    this.onLongPress,
    this.fillOpacity = 0.10,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final tintC = tint;
    Widget card = ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                (tintC ?? Colors.white).withValues(alpha: tintC != null ? 0.30 : fillOpacity + 0.07),
                (tintC ?? Colors.white).withValues(alpha: tintC != null ? 0.12 : fillOpacity * 0.45),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.13), width: 1),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: r,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
    if (margin != null) card = Padding(padding: margin!, child: card);
    return card;
  }
}

class GlassButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;
  final bool filled;
  final bool expand;
  final double height;

  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color,
    this.filled = true,
    this.expand = true,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? BA.green;
    final r = BorderRadius.circular(height / 2);
    final disabled = onPressed == null;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 20, color: Colors.white), const SizedBox(width: 10)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
        ),
      ],
    );
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: filled
                    ? [c.withValues(alpha: 0.85), c.withValues(alpha: 0.55)]
                    : [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.05)],
              ),
              border: Border.all(color: filled ? Colors.white.withValues(alpha: 0.35) : c.withValues(alpha: 0.7), width: 1.2),
              boxShadow: filled ? [BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8))] : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                borderRadius: r,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  const GlassChip({super.key, required this.label, this.selected = false, this.onTap, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? BA.green;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          color: selected ? c.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: selected ? c : Colors.white.withValues(alpha: 0.22)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: Colors.white), const SizedBox(width: 6)],
          Text(label, style: const TextStyle(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(children: [
        Expanded(
          child: Text(text.toUpperCase(),
              style: TextStyle(fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.62))),
        ),
        ?trailing,
      ]),
    );
  }
}

/// Glass bottom sheet host.
Future<T?> showGlassSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scroll = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (ctx) {
      final mq = MediaQuery.of(ctx);
      return Padding(
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.88),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [BA.navy.withValues(alpha: 0.82), BA.slate.withValues(alpha: 0.92)],
                  ),
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(height: 10),
                    Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
                    Flexible(
                      child: scroll
                          ? SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 16, 22, 24), child: builder(ctx))
                          : Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 24), child: builder(ctx)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// A big number with a small caption, used in stat tiles.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const StatTile({super.key, required this.icon, required this.value, required this.label, this.color = BA.greenSoft});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: Colors.white)),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.65))),
      ]),
    );
  }
}

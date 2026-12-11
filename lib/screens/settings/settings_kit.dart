import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';

/// Shared building blocks so every settings page looks and feels the same.

/// A full page with a back button, a calm title and a scrolling body.
class SettingsPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const SettingsPage({super.key, required this.title, this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 18, 0),
              child: Row(children: [
                IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                ),
                Expanded(child: Text(title, style: t.headlineSmall)),
              ]),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 2, 22, 0),
                child: Text(subtitle!, style: t.bodyMedium?.copyWith(color: Colors.white70)),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded icon badge used on hub tiles and rows.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconBadge(this.icon, {super.key, this.color, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Icon(icon, size: size * 0.46, color: color ?? Colors.white),
    );
  }
}

/// A glass card holding a stack of rows, separated by hairlines.
class SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  const SettingsGroup({super.key, required this.children, this.padding = const EdgeInsets.symmetric(vertical: 6)});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, indent: 18, endIndent: 18, color: Colors.white.withValues(alpha: 0.09)));
      rows.add(children[i]);
    }
    return GlassCard(padding: padding, child: Column(children: rows));
  }
}

/// A tappable row with an icon, title, optional subtitle and chevron.
class SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool danger;
  final Widget? trailing;
  const SettingsRow({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.danger = false, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = danger ? BA.crimsonSoft : BA.greenSoft;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, color: c),
      title: Text(title, style: TextStyle(color: danger ? BA.crimsonSoft : Colors.white, fontWeight: FontWeight.w500)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
      trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: Colors.white38)),
      onTap: onTap,
    );
  }
}

/// A labelled switch row.
class SettingsSwitch extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SettingsSwitch({super.key, required this.title, this.subtitle, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// A labelled slider with a small value hint on the right.
class SettingsSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String? hint;
  final ValueChanged<double>? onChangeEnd;
  const SettingsSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.hint,
    this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500))),
          if (hint != null) Text(hint!, style: const TextStyle(color: BA.greenSoft, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
        Slider(value: value.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged, onChangeEnd: onChangeEnd),
      ]),
    );
  }
}

/// Small caption under a group.
class SettingsNote extends StatelessWidget {
  final String text;
  const SettingsNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45)),
    );
  }
}

/// Pushes a settings page with a soft fade so it feels like part of the app.
Future<T?> openSettingsPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: SlideTransition(
        position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  ));
}

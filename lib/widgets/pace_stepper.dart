import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pace control for the voice: big − / + buttons with a plain-words label.
/// The value is the same 0.2–0.6 "speech rate" used everywhere else in the app.
class PaceStepper extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const PaceStepper({super.key, required this.value, required this.onChanged});

  static const min = 0.20;
  static const max = 0.60;
  static const step = 0.04;

  static String label(double v) {
    if (v < 0.27) return 'Very slow';
    if (v < 0.35) return 'Slow';
    if (v < 0.45) return 'Calm';
    if (v < 0.53) return 'Natural';
    return 'Brisk';
  }

  /// Shown as a percentage of the default calm pace (0.40 = 100%).
  static int percent(double v) => (v / 0.40 * 100).round();

  void _nudge(double d) => onChanged(((value + d).clamp(min, max) * 100).round() / 100);

  @override
  Widget build(BuildContext context) {
    final canSlower = value > min + 0.001;
    final canFaster = value < max - 0.001;
    Widget btn(IconData icon, bool on, VoidCallback tap, String tip) => IconButton.filledTonal(
          tooltip: tip,
          onPressed: on ? tap : null,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: on ? 0.14 : 0.05),
            foregroundColor: Colors.white,
            minimumSize: const Size(52, 52),
          ),
          icon: Icon(icon, size: 28),
        );
    return Row(children: [
      btn(Icons.remove_rounded, canSlower, () => _nudge(-step), 'Slower'),
      Expanded(
        child: Column(children: [
          Text(label(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('${percent(value)}% speed', style: const TextStyle(color: BA.greenSoft, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      ),
      btn(Icons.add_rounded, canFaster, () => _nudge(step), 'Faster'),
    ]);
  }
}

import 'models.dart';

/// Learns, on the device only, WHEN the user's cravings and slips cluster and
/// what usually sets them off, so the app can warn them just before.
class RiskInsights {
  /// Logged cravings + slips needed before the app trusts a pattern.
  static const minEvents = 5;

  /// Up to [max] hours of the day (0-23), earliest first, that are clearly
  /// harder than the rest. Empty until there is enough data.
  static List<int> riskHours(List<Craving> cravings, List<Slip> slips, {int max = 3}) {
    final w = List<double>.filled(24, 0);
    var n = 0;
    void add(DateTime at, double weight) {
      n++;
      final h = at.hour;
      w[h] += weight;
      w[(h + 23) % 24] += weight * 0.4; // neighbours: urges rarely hit on the dot
      w[(h + 1) % 24] += weight * 0.4;
    }

    for (final c in cravings) {
      add(c.at, 1 + c.intensity / 10);
    }
    for (final s in slips) {
      add(s.at, 2.0 + 0.5 * (s.count - 1).clamp(0, 4));
    }
    if (n < minEvents) return const [];

    final order = List<int>.generate(24, (i) => i)..sort((a, b) => w[b].compareTo(w[a]));
    final top = w[order.first];
    final picked = <int>[];
    for (final h in order) {
      if (picked.length >= max) break;
      if (w[h] < 2.0 || w[h] < top * 0.45) break;
      final tooClose = picked.any((p) {
        final d = (p - h).abs();
        return (d < 24 - d ? d : 24 - d) < 3;
      });
      if (!tooClose) picked.add(h);
    }
    picked.sort();
    return picked;
  }

  /// The trigger logged most often within an hour of [hour], if any.
  static String? topTriggerNear(List<Craving> cravings, List<Slip> slips, int hour) {
    final m = <String, int>{};
    bool near(DateTime at) {
      final d = (at.hour - hour).abs();
      return (d < 24 - d ? d : 24 - d) <= 1;
    }

    for (final c in cravings) {
      if (c.trigger != null && c.trigger!.isNotEmpty && near(c.at)) m[c.trigger!] = (m[c.trigger!] ?? 0) + 1;
    }
    for (final s in slips) {
      if (s.trigger != null && s.trigger!.isNotEmpty && near(s.at)) m[s.trigger!] = (m[s.trigger!] ?? 0) + 2;
    }
    if (m.isEmpty) return null;
    return (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }
}

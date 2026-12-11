import 'package:breath_again/data/models.dart';
import 'package:breath_again/data/risk.dart';
import 'package:flutter_test/flutter_test.dart';

Craving c(int hour, {int intensity = 6, String? trigger, int day = 1}) =>
    Craving(id: '$hour-$day-${trigger ?? ''}', at: DateTime(2026, 12, day, hour, 15), intensity: intensity, trigger: trigger);

void main() {
  test('too few logs: no risky hours yet', () {
    expect(RiskInsights.riskHours([c(15), c(15, day: 2), c(21)], const []), isEmpty);
  });

  test('finds the clusters and keeps them apart', () {
    final cravings = [
      for (var d = 1; d <= 5; d++) c(15, day: d, trigger: 'Tea / coffee'),
      for (var d = 1; d <= 4; d++) c(21, day: d, trigger: 'Boredom'),
      c(9),
    ];
    final h = RiskInsights.riskHours(cravings, const []);
    expect(h, containsAll([15, 21]));
    expect(h.length, lessThanOrEqualTo(3));
    expect(h, equals([...h]..sort()));
  });

  test('a lone odd hour is not treated as a risky time', () {
    final cravings = [for (var d = 1; d <= 8; d++) c(15, day: d), c(3)];
    final h = RiskInsights.riskHours(cravings, const []);
    expect(h, [15]);
  });

  test('top trigger near an hour (slips count double)', () {
    final cravings = [c(15, trigger: 'Stress'), c(15, day: 2, trigger: 'Stress'), c(16, day: 3, trigger: 'Boredom')];
    final slips = [Slip(id: 's', at: DateTime(2026, 12, 4, 15), trigger: 'Boredom')];
    expect(RiskInsights.topTriggerNear(cravings, slips, 15), 'Boredom'); // 1 + 2 beats 2
    expect(RiskInsights.topTriggerNear(cravings, slips, 3), isNull);
  });

  test('plans, supporter and helpline survive a save/restore', () {
    final p = Profile(quitAt: DateTime(2026, 12, 1), plans: {'Stress': 'Walk for 5 minutes'}, supportName: 'Sam', supportPhone: '+91 98765 43210', quitline: '1800-11-2356');
    final back = Profile.fromJson(p.toJson());
    expect(back.plans, {'Stress': 'Walk for 5 minutes'});
    expect(back.supportName, 'Sam');
    expect(back.supportPhone, '+91 98765 43210');
    expect(back.quitline, '1800-11-2356');
    // older backups without the new fields still load
    final old = Profile.fromJson({'quitAt': '2026-12-01T00:00:00.000'});
    expect(old.plans, isEmpty);
    expect(old.supportPhone, '');
  });

  test('risk reminders default to off and persist', () {
    expect(AppSettings().riskReminders, false);
    expect(AppSettings.fromJson((AppSettings()..riskReminders = true).toJson()).riskReminders, true);
  });
}

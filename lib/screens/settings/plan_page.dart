import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../data/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/plan_sheet.dart';
import 'settings_kit.dart';

/// "My quit plan": for each trigger, what I will do instead.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    final counts = app.triggerCounts;
    final plans = p?.plans ?? const <String, String>{};
    final mine = <String>{...(p?.triggers ?? const <String>[]), ...plans.keys, ...counts.keys}.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    final others = kDefaultTriggers.where((t) => !mine.contains(t)).toList();
    final t = Theme.of(context).textTheme;

    Widget row(String trig) {
      final plan = plans[trig];
      final seen = counts[trig] ?? 0;
      return SettingsRow(
        icon: plan == null ? Icons.add_circle_outline_rounded : Icons.check_circle_rounded,
        title: trig,
        subtitle: [if (seen > 0) 'Seen $seen×', plan ?? 'Tap to choose what you will do instead'].join(' · '),
        onTap: () => showPlanEditSheet(context, trig),
      );
    }

    return SettingsPage(
      title: 'My quit plan',
      subtitle: 'Decide now what you will do when a trigger hits.',
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const IconBadge(Icons.psychology_alt_rounded, color: BA.greenSoft),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Cravings follow patterns. A plan written in advance ("After coffee, I will walk for five minutes") beats willpower in the moment. '
                'Your plans appear in the craving rescue and in the heads-up before your hard hours.',
                style: t.bodyMedium?.copyWith(height: 1.45),
              ),
            ),
          ]),
        ),
        const SectionTitle('My triggers'),
        if (mine.isEmpty)
          const SettingsNote('You have not picked any triggers yet. Choose from the common ones below, or add your own.')
        else
          SettingsGroup(children: [for (final x in mine) row(x)]),
        if (others.isNotEmpty) ...[
          const SectionTitle('Other common triggers'),
          SettingsGroup(children: [for (final x in others) row(x)]),
        ],
        const SizedBox(height: 14),
        GlassButton(
          label: 'Add my own trigger',
          icon: Icons.add_rounded,
          filled: false,
          onPressed: () async {
            final ctl = TextEditingController();
            final name = await showDialog<String>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Add a trigger'),
                content: TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. Sitting on the balcony')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.white70))),
                  TextButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Next', style: TextStyle(color: BA.greenSoft))),
                ],
              ),
            );
            ctl.dispose();
            if (name != null && name.isNotEmpty && context.mounted) await showPlanEditSheet(context, name);
          },
        ),
      ],
    );
  }
}

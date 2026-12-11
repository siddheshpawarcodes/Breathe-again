import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import 'glass.dart';

/// Write (or change) the "when [trigger] happens, I will..." plan.
/// Used from My quit plan, from the craving rescue and after a slip.
Future<void> showPlanEditSheet(BuildContext context, String trigger, {String? title, String? intro}) async {
  final app = context.read<AppState>();
  final existing = app.profile?.plans[trigger];
  final ctl = TextEditingController(text: existing ?? '');
  final ideas = kTriggerIdeas[trigger] ?? kGenericIdeas;
  await showGlassSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final t = Theme.of(ctx).textTheme;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title ?? 'Plan for "$trigger"', style: t.titleLarge),
        const SizedBox(height: 6),
        Text(
          intro ?? 'A plan made now is far easier to follow than willpower in the moment. Choose one, or write your own.',
          style: t.bodyMedium?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 16),
        Text('When this happens, I will…', style: t.titleMedium),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final i in ideas)
            GlassChip(label: i, selected: ctl.text == i, onTap: () => set(() => ctl.text = i)),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: ctl,
          maxLines: 2,
          onChanged: (_) => set(() {}),
          decoration: const InputDecoration(hintText: 'Or write your own'),
        ),
        const SizedBox(height: 18),
        GlassButton(
          label: 'Save my plan',
          icon: Icons.check_rounded,
          onPressed: ctl.text.trim().isEmpty
              ? null
              : () {
                  app.updateProfile((p) {
                    p.plans[trigger] = ctl.text.trim();
                    if (!p.triggers.contains(trigger)) p.triggers.add(trigger);
                  });
                  Navigator.pop(ctx);
                },
        ),
        if (existing != null) ...[
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: () {
                app.updateProfile((p) => p.plans.remove(trigger));
                Navigator.pop(ctx);
              },
              child: const Text('Remove this plan', style: TextStyle(color: BA.crimsonSoft)),
            ),
          ),
        ],
      ]);
    }),
  );
  ctl.dispose();
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import 'glass.dart';
import 'plan_sheet.dart';

const List<String> kMoods = ['😣', '😕', '😐', '🙂', '😄'];
const List<String> kMoodNames = ['Rough', 'Low', 'Okay', 'Good', 'Great'];

class MoodPicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int> onChanged;
  const MoodPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(5, (i) {
        final sel = value == i + 1;
        return GestureDetector(
          onTap: () => onChanged(i + 1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: sel ? BA.green.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08),
              border: Border.all(color: sel ? BA.greenSoft : Colors.white.withValues(alpha: 0.2), width: sel ? 1.6 : 1),
            ),
            child: Text(kMoods[i], style: TextStyle(fontSize: sel ? 28 : 24)),
          ),
        );
      }),
    );
  }
}

class TriggerWrap extends StatelessWidget {
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onChanged;
  const TriggerWrap({super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in options) GlassChip(label: t, selected: selected == t, onTap: () => onChanged(selected == t ? null : t)),
      ],
    );
  }
}

List<String> triggerOptions(AppState app) {
  final mine = app.profile?.triggers ?? const <String>[];
  return {...mine, ...kDefaultTriggers}.toList();
}

/// Manual craving log (for cravings that happened away from the app).
Future<void> showCravingLogSheet(BuildContext context) async {
  final app = context.read<AppState>();
  var intensity = 6.0;
  String? trigger;
  var resisted = true;
  final note = TextEditingController();
  await showGlassSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Log a craving', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('Seeing your patterns is how you beat them.', style: Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height: 18),
        Text('How strong was it? ${intensity.round()}/10', style: Theme.of(ctx).textTheme.titleMedium),
        Slider(value: intensity, min: 1, max: 10, divisions: 9, onChanged: (v) => set(() => intensity = v)),
        const SizedBox(height: 6),
        Text('Trigger', style: Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height: 10),
        TriggerWrap(options: triggerOptions(app), selected: trigger, onChanged: (v) => set(() => trigger = v)),
        const SizedBox(height: 14),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('I got through it without smoking'),
          value: resisted,
          onChanged: (v) => set(() => resisted = v),
        ),
        TextField(controller: note, maxLines: 2, decoration: const InputDecoration(hintText: 'Anything you noticed? (optional)')),
        const SizedBox(height: 18),
        GlassButton(
          label: 'Save',
          icon: Icons.check_rounded,
          onPressed: () {
            app.logCraving(intensity: intensity.round(), trigger: trigger, resisted: resisted, note: note.text.trim().isEmpty ? null : note.text.trim());
            Navigator.pop(ctx);
          },
        ),
      ]);
    }),
  );
}

/// Logs a craving that was ridden out: how strong, what set it off.
/// Returns true if saved.
Future<bool> showCravingWinSheet(BuildContext context, {String? trigger, int durationSec = 0}) async {
  final app = context.read<AppState>();
  var intensity = 6.0;
  var picked = trigger;
  var saved = false;
  await showGlassSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: const Icon(Icons.emoji_events_rounded, size: 44, color: BA.greenSoft)),
        const SizedBox(height: 8),
        Center(child: Text('You rode it out.', style: Theme.of(ctx).textTheme.titleLarge)),
        const SizedBox(height: 4),
        Center(child: Text('Each craving you outlast weakens the habit.', style: Theme.of(ctx).textTheme.bodyMedium)),
        const SizedBox(height: 18),
        Text('How strong was it at its peak? ${intensity.round()}/10', style: Theme.of(ctx).textTheme.titleMedium),
        Slider(value: intensity, min: 1, max: 10, divisions: 9, onChanged: (v) => set(() => intensity = v)),
        Text('What set it off?', style: Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height: 10),
        TriggerWrap(options: triggerOptions(app), selected: picked, onChanged: (v) => set(() => picked = v)),
        const SizedBox(height: 18),
        GlassButton(
          label: 'Log this win',
          icon: Icons.check_rounded,
          onPressed: () {
            app.logCraving(intensity: intensity.round(), trigger: picked, resisted: true, durationSec: durationSec);
            saved = true;
            Navigator.pop(ctx);
          },
        ),
      ]);
    }),
  );
  return saved;
}

/// Compassionate slip flow. A slip is data, not failure.
Future<bool> showSlipSheet(BuildContext context) async {
  final app = context.read<AppState>();
  var count = 1;
  String? trigger;
  var reset = true;
  final note = TextEditingController();
  var saved = false;
  await showGlassSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final best = app.bestStreak;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('It happened. You are still here.', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'A slip is information, not a verdict. Most people who quit for good had slips along the way. '
          'Log it honestly, learn the trigger, and take the next breath.',
          style: Theme.of(ctx).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: Text('How many cigarettes?', style: Theme.of(ctx).textTheme.titleMedium)),
          IconButton(onPressed: count > 1 ? () => set(() => count--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
          Text('$count', style: Theme.of(ctx).textTheme.titleLarge),
          IconButton(onPressed: () => set(() => count++), icon: const Icon(Icons.add_circle_outline_rounded)),
        ]),
        const SizedBox(height: 6),
        Text('What led to it?', style: Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height: 10),
        TriggerWrap(options: triggerOptions(app), selected: trigger, onChanged: (v) => set(() => trigger = v)),
        const SizedBox(height: 14),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Restart my smoke-free clock'),
          subtitle: Text('Your best streak (${_fmtDur(best)}) is always kept.'),
          value: reset,
          onChanged: (v) => set(() => reset = v),
        ),
        TextField(controller: note, maxLines: 2, decoration: const InputDecoration(hintText: 'What would you do differently? (optional)')),
        const SizedBox(height: 18),
        GlassButton(
          label: 'Log it and keep going',
          icon: Icons.favorite_rounded,
          color: BA.crimson,
          onPressed: () {
            app.logSlip(count: count, trigger: trigger, note: note.text.trim().isEmpty ? null : note.text.trim(), resetClock: reset);
            saved = true;
            Navigator.pop(ctx);
          },
        ),
      ]);
    }),
  );
  // A slip is most useful as a lesson: turn it into a stronger plan.
  if (saved && trigger != null && context.mounted) {
    await showPlanEditSheet(
      context,
      trigger!,
      title: 'Make a stronger plan for next time',
      intro: 'You slipped around "${trigger!}". '
          '${app.profile?.plans[trigger!] != null ? 'Your current plan is below. What would make it easier to follow?' : 'What will you do instead next time?'}',
    );
  }
  return saved;
}

String _fmtDur(Duration d) {
  if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m';
}

String fmtDuration(Duration d) => _fmtDur(d);

Future<bool> confirm(BuildContext context, {required String title, required String message, String yes = 'Yes', String no = 'Cancel', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no, style: const TextStyle(color: Colors.white70))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(yes, style: TextStyle(color: danger ? BA.crimsonSoft : BA.greenSoft, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return r ?? false;
}

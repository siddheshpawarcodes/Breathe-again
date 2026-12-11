import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../services/contact.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/plan_sheet.dart';
import 'player_screen.dart';
import 'settings/settings_kit.dart';
import 'settings/support_page.dart';

/// The craving rescue: everything proven to help, on one screen.
/// Delay (urges peak and fade), breathe, remember why, follow your plan,
/// reach a person.
class RescueScreen extends StatefulWidget {
  const RescueScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, _, _) => const RescueScreen(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
    ));
  }

  @override
  State<RescueScreen> createState() => _RescueScreenState();
}

class _RescueScreenState extends State<RescueScreen> with SingleTickerProviderStateMixin {
  static const _total = 600; // a 10-minute delay: most urges peak and fade well before
  late final AnimationController _breath;
  Timer? _tick;
  int _elapsed = 0;
  String? _trigger;
  int _idea = 0;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
    WakelockPlus.enable();
    _idea = math.Random().nextInt(kDistractions.length);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _breath.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  String _mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    final t = Theme.of(context).textTheme;
    final left = (_total - _elapsed).clamp(0, _total);
    final done = left == 0;
    final reasons = p?.reasons.where((r) => r.trim().isNotEmpty).toList() ?? const <String>[];
    final reason = reasons.isEmpty ? 'Every minute without smoking is your body healing.' : reasons[(_elapsed ~/ 8) % reasons.length];
    final plan = _trigger == null ? null : p?.plans[_trigger!];
    final name = (p?.supportName ?? '').trim();
    final phone = (p?.supportPhone ?? '').trim();
    final rescue = kSessions.firstWhere((s) => s.id == 'rescue');

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
          children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.close_rounded)),
              Expanded(child: Text('This will pass', style: t.headlineSmall)),
            ]),
            const SizedBox(height: 4),
            Center(child: _ring(left, done)),
            const SizedBox(height: 6),
            Center(
              child: AnimatedBuilder(
                animation: _breath,
                builder: (_, _) => Text(_breath.value < 0.4 ? 'Breathe in…' : 'Breathe out… slowly', style: t.titleMedium?.copyWith(color: BA.greenSoft)),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                done ? 'You made it through 10 minutes.' : 'Urges rise and fall. Stay with the breath until the ring completes.',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 18),
            // ---- why
            GlassCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.favorite_rounded, size: 18, color: BA.crimsonSoft),
                  const SizedBox(width: 8),
                  Text('Why I quit', style: t.titleSmall?.copyWith(color: Colors.white70)),
                ]),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 700),
                  child: Text(reason, key: ValueKey(reason), style: t.titleMedium?.copyWith(height: 1.35)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            // ---- plan
            GlassCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.psychology_alt_rounded, size: 18, color: BA.greenSoft),
                  const SizedBox(width: 8),
                  Text('What set this off?', style: t.titleSmall?.copyWith(color: Colors.white70)),
                ]),
                const SizedBox(height: 10),
                TriggerWrap(options: triggerOptions(app), selected: _trigger, onChanged: (v) => setState(() => _trigger = v)),
                if (_trigger != null) ...[
                  const SizedBox(height: 14),
                  if (plan != null) ...[
                    Text('Your plan', style: t.labelLarge?.copyWith(color: BA.greenSoft)),
                    const SizedBox(height: 4),
                    Text(plan, style: t.titleMedium?.copyWith(height: 1.35)),
                  ] else
                    Text('You have no plan for this yet.', style: t.bodyMedium?.copyWith(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => showPlanEditSheet(context, _trigger!),
                      child: Text(plan == null ? 'Make a plan for it' : 'Change this plan', style: const TextStyle(color: BA.greenSoft)),
                    ),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            // ---- do this now
            GlassCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Do this now', style: t.titleSmall?.copyWith(color: Colors.white70)),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(kDistractions[_idea], key: ValueKey(_idea), style: t.titleMedium?.copyWith(height: 1.35)),
                    ),
                  ]),
                ),
                IconButton(
                  tooltip: 'Another idea',
                  onPressed: () => setState(() => _idea = (_idea + 1) % kDistractions.length),
                  icon: const Icon(Icons.refresh_rounded, color: BA.greenSoft),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            // ---- a person
            GlassCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Reach someone', style: t.titleSmall?.copyWith(color: Colors.white70)),
                const SizedBox(height: 10),
                if (phone.isEmpty) ...[
                  Text('Add one person you can call or text when it gets hard. Talking for 5 minutes often ends the urge.', style: t.bodyMedium?.copyWith(height: 1.4)),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => openSettingsPage<void>(context, const SupportPage()),
                    child: const Text('Add someone', style: TextStyle(color: BA.greenSoft)),
                  ),
                ] else
                  Row(children: [
                    Expanded(child: GlassButton(label: name.isEmpty ? 'Call' : 'Call $name', icon: Icons.call_rounded, height: 48, onPressed: () => Contact.call(context, phone))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton(
                        label: 'Message',
                        icon: Icons.sms_rounded,
                        height: 48,
                        filled: false,
                        onPressed: () => Contact.message(context, phone, body: "I'm having a craving. Can you talk with me for a few minutes?"),
                      ),
                    ),
                  ]),
              ]),
            ),
            const SizedBox(height: 12),
            GlassButton(
              label: 'Calming voice and visuals',
              icon: Icons.graphic_eq_rounded,
              filled: false,
              onPressed: () => PlayerScreen.open(context, rescue),
            ),
            const SizedBox(height: 22),
            GlassButton(
              label: done ? 'I rode it out. Log it' : 'It has passed. Log it',
              icon: Icons.check_rounded,
              onPressed: () async {
                final saved = await showCravingWinSheet(context, trigger: _trigger, durationSec: _elapsed);
                if (saved && context.mounted) Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () async {
                  final saved = await showSlipSheet(context);
                  if (saved && context.mounted) Navigator.of(context).pop();
                },
                child: Text('I smoked anyway', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring(int left, bool done) {
    return SizedBox(
      width: 220,
      height: 220,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (_, _) {
          // 4 s in (grow), 6 s out (shrink)
          final v = _breath.value;
          final k = v < 0.4 ? Curves.easeInOut.transform(v / 0.4) : 1 - Curves.easeInOut.transform((v - 0.4) / 0.6);
          return Stack(alignment: Alignment.center, children: [
            Container(
              width: 120 + 76 * k,
              height: 120 + 76 * k,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [BA.greenSoft.withValues(alpha: 0.30 + 0.2 * k), BA.green.withValues(alpha: 0.04)]),
              ),
            ),
            SizedBox(
              width: 212,
              height: 212,
              child: CircularProgressIndicator(
                value: _elapsed / _total,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
                color: done ? BA.greenSoft : BA.green,
                backgroundColor: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            Text(done ? 'Done' : _mmss(left), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w300, letterSpacing: 1)),
          ]);
        },
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../audio/speech_engine.dart';
import '../content/content.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import 'player_screen.dart';
import 'rescue_screen.dart';
import 'settings/plan_page.dart';
import 'settings/settings_kit.dart';

String money(AppState app, double v) {
  final cur = app.profile?.currency ?? '';
  final f = NumberFormat.decimalPattern();
  return '$cur${v >= 1000 ? f.format(v.round()) : v.toStringAsFixed(v >= 100 ? 0 : 2)}';
}

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenTrain;
  const HomeScreen({super.key, required this.onOpenTrain});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _shift = 0;
  bool _speaking = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lib = context.read<ContentLibrary>();
    final p = app.profile;
    if (p == null) return const SizedBox();
    final hour = DateTime.now().hour;
    final greet = hour < 5 ? 'Still up' : hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : hour < 22 ? 'Good evening' : 'Good night';
    final affirmation = lib.affirmationOfDay(null, _shift, app.settings.customAffirmations);
    final suggested = kSessions.firstWhere((s) => s.id == (hour < 11 ? 'morning' : hour >= 21 ? 'sleep' : 'core'));

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(DateFormat('EEEE, d MMMM').format(DateTime.now()).toUpperCase(),
                      style: TextStyle(fontSize: 11.5, letterSpacing: 1.6, color: Colors.white.withValues(alpha: 0.6), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(p.name.isEmpty ? greet : '$greet, ${p.name}', style: Theme.of(context).textTheme.headlineMedium),
                ]),
              ),
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/icon/icon.png', width: 44, height: 44, cacheWidth: 132, errorBuilder: (_, _, _) => const SizedBox())),
            ]),
          ),
        ),
        _HeroClock(app: app),
        const SizedBox(height: 14),
        // ---- SOS
        GlassCard(
          tint: BA.crimson,
          radius: 30,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          onTap: () => RescueScreen.open(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(shape: BoxShape.circle, color: BA.crimson.withValues(alpha: 0.75), boxShadow: [BoxShadow(color: BA.crimson.withValues(alpha: 0.6), blurRadius: 18)]),
                child: const Icon(Icons.sos_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("I'm having a craving", style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 2),
                  Text('Delay, breathe, follow your plan, reach someone.', style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white70),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              TextButton.icon(
                onPressed: () => showCravingLogSheet(context),
                icon: const Icon(Icons.edit_note_rounded, size: 18, color: Colors.white70),
                label: const Text('Log a craving', style: TextStyle(color: Colors.white70)),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => showSlipSheet(context),
                icon: const Icon(Icons.favorite_border_rounded, size: 18, color: Colors.white70),
                label: const Text('I slipped', style: TextStyle(color: Colors.white70)),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        _PlanCard(app: app),
        const SectionTitle('Your progress'),
        GridView.count(
          crossAxisCount: 2,
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.3,
          children: [
            StatTile(icon: Icons.smoke_free_rounded, value: app.cigarettesAvoided.floor().toString(), label: 'cigarettes not smoked'),
            StatTile(icon: Icons.savings_rounded, value: money(app, app.moneySaved), label: 'money saved', color: const Color(0xFFE8B84A)),
            StatTile(icon: Icons.favorite_rounded, value: _life(app.lifeRegained), label: 'of life regained (≈)', color: BA.crimsonSoft),
            StatTile(icon: Icons.shield_rounded, value: '${app.cravingsDefeated}', label: 'cravings defeated', color: const Color(0xFF6FD0FF)),
          ],
        ),
        const SectionTitle('Today'),
        _CheckInCard(app: app),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.format_quote_rounded, color: BA.greenSoft),
              const SizedBox(width: 8),
              Text('AFFIRMATION', style: TextStyle(fontSize: 11.5, letterSpacing: 1.6, color: Colors.white.withValues(alpha: 0.6), fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: Text(affirmation, key: ValueKey(affirmation), style: const TextStyle(fontSize: 21, height: 1.38, fontWeight: FontWeight.w400)),
            ),
            const SizedBox(height: 8),
            Row(children: [
              TextButton.icon(
                onPressed: () => setState(() => _shift++),
                icon: const Icon(Icons.shuffle_rounded, size: 18, color: BA.greenSoft),
                label: const Text('Another', style: TextStyle(color: BA.greenSoft)),
              ),
              TextButton.icon(
                onPressed: _speaking ? null : () => _speak(affirmation),
                icon: Icon(_speaking ? Icons.graphic_eq_rounded : Icons.volume_up_rounded, size: 18, color: BA.greenSoft),
                label: const Text('Hear it', style: TextStyle(color: BA.greenSoft)),
              ),
            ]),
          ]),
        ),
        const SectionTitle('Train your mind'),
        GlassCard(
          radius: 28,
          padding: const EdgeInsets.all(18),
          onTap: () => PlayerScreen.open(context, suggested),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: suggested.color.withValues(alpha: 0.35), border: Border.all(color: Colors.white24)),
              child: Icon(suggested.icon, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Suggested now', style: Theme.of(context).textTheme.bodySmall),
                Text(suggested.title, style: Theme.of(context).textTheme.titleMedium),
                Text('${suggested.estimateMinutes(lib, app.settings.customAffirmations, rate: app.settings.voiceRate)} min · ${suggested.subtitle}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            const Icon(Icons.play_circle_fill_rounded, size: 40, color: BA.greenSoft),
          ]),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: widget.onOpenTrain, child: const Text('All sessions →', style: TextStyle(color: BA.greenSoft))),
        ),
        _MilestoneCard(app: app),
        if (p.reasons.isNotEmpty) ...[
          const SectionTitle('Why I am doing this'),
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final r in p.reasons)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle_rounded, size: 18, color: BA.greenSoft)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(r, style: Theme.of(context).textTheme.bodyLarge)),
                  ]),
                ),
            ]),
          ),
        ],
      ],
    );
  }

  String _life(Duration d) {
    if (d.inDays >= 2) return '${d.inDays}d ${d.inHours % 24}h';
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
    return '${d.inMinutes}m';
  }

  Future<void> _speak(String text) async {
    final app = context.read<AppState>();
    final engine = context.read<SpeechEngine>();
    setState(() => _speaking = true);
    await engine.init();
    final v = app.settings.voiceName;
    if (v != null) await engine.setVoice(VoiceOption(v, app.settings.voiceLocale ?? 'en-US'));
    await engine.speak(text, rate: app.settings.voiceRate, pitch: app.settings.voicePitch, volume: app.settings.voiceVolume);
    if (mounted) setState(() => _speaking = false);
  }
}

class _HeroClock extends StatefulWidget {
  final AppState app;
  const _HeroClock({required this.app});

  @override
  State<_HeroClock> createState() => _HeroClockState();
}

class _HeroClockState extends State<_HeroClock> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final future = app.quitInFuture;
    final d = future ? app.untilQuit : app.elapsed;
    final days = d.inDays;
    String two(int v) => v.toString().padLeft(2, '0');
    final best = app.bestStreak;
    return GlassCard(
      radius: 34,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      fillOpacity: 0.12,
      child: Column(children: [
        Text(future ? 'YOUR QUIT STARTS IN' : 'SMOKE-FREE FOR',
            style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.65))),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('$days', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(width: 8),
          Text(days == 1 ? 'day' : 'days', style: TextStyle(fontSize: 22, color: Colors.white.withValues(alpha: 0.75))),
        ]),
        const SizedBox(height: 6),
        Text('${two(d.inHours % 24)} : ${two(d.inMinutes % 60)} : ${two(d.inSeconds % 60)}',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w300, letterSpacing: 3, color: BA.greenSoft, fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(height: 14),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.12)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _mini('Best streak', fmtDuration(best)),
          _mini('Slips', '${app.slips.length}'),
          _mini('Sessions', '${app.sessionLogs.length}'),
        ]),
      ]),
    );
  }

  Widget _mini(String l, String v) => Column(children: [
        Text(v, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(l, style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.6))),
      ]);
}

class _CheckInCard extends StatelessWidget {
  final AppState app;
  const _CheckInCard({required this.app});

  @override
  Widget build(BuildContext context) {
    final c = app.todayCheckIn;
    final done = c != null;
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(done && c.smokeFree ? Icons.verified_rounded : Icons.today_rounded, color: done && !c.smokeFree ? BA.crimsonSoft : BA.greenSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(done ? (c.smokeFree ? 'Smoke-free today. Well done.' : 'Today was tough. Tomorrow is a fresh page.') : 'How is today going?',
                style: Theme.of(context).textTheme.titleMedium),
          ),
        ]),
        const SizedBox(height: 14),
        MoodPicker(value: c?.mood, onChanged: (m) => app.setCheckIn(smokeFree: c?.smokeFree ?? true, mood: m)),
        if (!done) ...[
          const SizedBox(height: 14),
          GlassButton(label: 'I stayed smoke-free today', icon: Icons.check_rounded, onPressed: () => app.setCheckIn(smokeFree: true)),
        ],
      ]),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  final AppState app;
  const _MilestoneCard({required this.app});

  @override
  Widget build(BuildContext context) {
    final hours = app.elapsed.inSeconds / 3600;
    final nextIdx = kMilestones.indexWhere((m) => m.hours > hours);
    final done = nextIdx == -1 ? kMilestones.length : nextIdx;
    final next = nextIdx == -1 ? null : kMilestones[nextIdx];
    final prevH = nextIdx <= 0 ? 0.0 : kMilestones[nextIdx - 1].hours;
    final prog = next == null ? 1.0 : ((hours - prevH) / (next.hours - prevH)).clamp(0.0, 1.0);
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.monitor_heart_rounded, color: BA.crimsonSoft),
          const SizedBox(width: 10),
          Expanded(child: Text(next == null ? 'Every milestone reached' : 'Next: ${next.label}', style: Theme.of(context).textTheme.titleMedium)),
          Text('$done/${kMilestones.length}', style: Theme.of(context).textTheme.bodySmall),
        ]),
        const SizedBox(height: 10),
        if (next != null) Text(next.text, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: prog, minHeight: 8, backgroundColor: Colors.white.withValues(alpha: 0.12), valueColor: const AlwaysStoppedAnimation(BA.green)),
        ),
        const SizedBox(height: 8),
        Text('General estimates from public health sources; individual results vary.', style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}


/// Home card: nudges the user to make a trigger plan, then reminds them of it.
class _PlanCard extends StatelessWidget {
  final AppState app;
  const _PlanCard({required this.app});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final plans = app.profile?.plans ?? const <String, String>{};
    final counts = app.triggerCounts;
    // Most common trigger first (from logs), else any plan.
    String? top;
    if (counts.isNotEmpty) {
      top = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    }
    final hasPlan = plans.isNotEmpty;
    final String title;
    final String sub;
    if (!hasPlan) {
      title = 'Make your trigger plan';
      sub = 'Two minutes now makes a craving much easier to beat later.';
    } else if (top != null && plans[top] == null) {
      title = 'Plan for "$top"';
      sub = 'This is your most common trigger. Decide what you will do instead.';
    } else {
      final k = top != null && plans[top] != null ? top : plans.keys.first;
      title = 'When $k hits';
      sub = plans[k]!;
    }
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      onTap: () => openSettingsPage<void>(context, const PlanPage()),
      child: Row(children: [
        const IconBadge(Icons.psychology_alt_rounded, color: BA.greenSoft, size: 44),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: Colors.white54),
      ]),
    );
  }
}

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import 'home_screen.dart' show money;

class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    if (p == null) return const SizedBox();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text('Track', style: Theme.of(context).textTheme.headlineMedium),
          ),
        ),
        Row(children: [
          Expanded(child: StatTile(icon: Icons.local_fire_department_rounded, value: '${app.elapsed.inDays}d', label: 'current streak', color: const Color(0xFFFFA24A))),
          const SizedBox(width: 12),
          Expanded(child: StatTile(icon: Icons.emoji_events_rounded, value: fmtDuration(app.bestStreak), label: 'best streak', color: const Color(0xFFE8B84A))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: GlassButton(label: 'Log craving', icon: Icons.add_rounded, onPressed: () => showCravingLogSheet(context), filled: false, height: 50)),
          const SizedBox(width: 12),
          Expanded(child: GlassButton(label: 'I slipped', icon: Icons.favorite_border_rounded, color: BA.crimson, onPressed: () => showSlipSheet(context), filled: false, height: 50)),
        ]),
        const SectionTitle('Calendar'),
        _calendar(context, app),
        const SectionTitle('Cravings, last 14 days'),
        _cravingChart(context, app),
        const SectionTitle('Riskiest hours'),
        _hourChart(context, app),
        const SectionTitle('Your triggers'),
        _triggers(context, app),
        const SectionTitle('Savings'),
        _savings(context, app),
        const SectionTitle('Health timeline'),
        _timeline(context, app),
        const SectionTitle('History'),
        _history(context, app),
      ],
    );
  }

  // ------------------------------------------------------------- calendar

  Widget _calendar(BuildContext context, AppState app) {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = (first.weekday + 6) % 7; // Monday first
    final today = DateTime.now();
    final canNext = DateTime(_month.year, _month.month + 1).isBefore(DateTime(today.year, today.month + 1));
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: Center(child: Text(DateFormat('MMMM yyyy').format(_month), style: Theme.of(context).textTheme.titleMedium))),
          IconButton(onPressed: canNext ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null, icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        Row(children: [
          for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(child: Center(child: Text(d, style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.5))))),
        ]),
        const SizedBox(height: 6),
        GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6),
          itemCount: lead + daysInMonth,
          itemBuilder: (_, i) {
            if (i < lead) return const SizedBox();
            final day = DateTime(_month.year, _month.month, i - lead + 1);
            final st = app.dayStatus(day);
            final isToday = DateUtils.isSameDay(day, today);
            final future = day.isAfter(today);
            Color? c;
            if (st == 1) c = BA.green.withValues(alpha: 0.65);
            if (st == 2) c = BA.crimson.withValues(alpha: 0.85);
            return GestureDetector(
              onTap: future ? null : () => _dayDetail(context, app, day),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c ?? Colors.white.withValues(alpha: future ? 0.02 : 0.06),
                  border: isToday ? Border.all(color: Colors.white, width: 1.6) : null,
                ),
                child: Text('${day.day}', style: TextStyle(fontSize: 12.5, color: future ? Colors.white30 : Colors.white, fontWeight: isToday ? FontWeight.w700 : FontWeight.w400)),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _dot(BA.green.withValues(alpha: 0.65), 'Smoke-free'),
          const SizedBox(width: 18),
          _dot(BA.crimson.withValues(alpha: 0.85), 'Slip'),
        ]),
      ]),
    );
  }

  Widget _dot(Color c, String t) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(t, style: Theme.of(context).textTheme.bodySmall),
      ]);

  void _dayDetail(BuildContext context, AppState app, DateTime day) {
    final k = dayKey(day);
    final cr = app.cravings.where((c) => dayKey(c.at) == k).toList();
    final sl = app.slips.where((s) => dayKey(s.at) == k).toList();
    final ci = app.checkIns[k];
    final jr = app.journal.where((j) => dayKey(j.created) == k).length;
    showGlassSheet<void>(
      context,
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(DateFormat('EEEE, d MMMM').format(day), style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 14),
        _row(Icons.shield_rounded, '${cr.length} craving${cr.length == 1 ? '' : 's'} logged'),
        _row(Icons.favorite_border_rounded, sl.isEmpty ? 'No slips' : '${sl.fold(0, (a, s) => a + s.count)} cigarette(s) smoked'),
        if (ci?.mood != null) _row(Icons.mood_rounded, 'Mood: ${kMoods[ci!.mood! - 1]} ${kMoodNames[ci.mood! - 1]}'),
        _row(Icons.menu_book_rounded, '$jr journal entr${jr == 1 ? 'y' : 'ies'}'),
        for (final c in cr)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${DateFormat('HH:mm').format(c.at)} · intensity ${c.intensity}/10${c.trigger != null ? ' · ${c.trigger}' : ''}', style: Theme.of(ctx).textTheme.bodySmall),
          ),
      ]),
    );
  }

  Widget _row(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Icon(i, size: 20, color: BA.greenSoft), const SizedBox(width: 12), Expanded(child: Text(t))]),
      );

  // --------------------------------------------------------------- charts

  Widget _cravingChart(BuildContext context, AppState app) {
    final data = app.cravingsByDay(14);
    final maxV = max(3, data.fold<int>(0, (m, e) => max(m, e.value.length)));
    final total = data.fold<int>(0, (a, e) => a + e.value.length);
    final won = data.fold<int>(0, (a, e) => a + e.value.where((c) => c.resisted).length);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(total == 0 ? 'No cravings logged yet. When one hits, tap the red button on Home.' : '$won of $total cravings defeated', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 14),
        SizedBox(
          height: 130,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final e in data)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    if (e.value.isNotEmpty) Text('${e.value.length}', style: const TextStyle(fontSize: 10.5, color: Colors.white70)),
                    const SizedBox(height: 3),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: max(0.03, e.value.length / maxV),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: e.value.isEmpty ? [Colors.white12, Colors.white10] : [BA.greenSoft, BA.green.withValues(alpha: 0.6)],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(DateFormat('E').format(e.key).substring(0, 1), style: const TextStyle(fontSize: 10.5, color: Colors.white54)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _hourChart(BuildContext context, AppState app) {
    final h = app.cravingsByHour;
    final maxV = max(1, h.reduce(max));
    final peak = h.indexOf(maxV);
    String hh(int x) => DateFormat('h a').format(DateTime(2000, 1, 1, x % 24));
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(h.every((x) => x == 0) ? 'Log a few cravings and your danger hours will appear here.' : 'Most cravings hit around ${hh(peak)}. Plan something for that hour.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 14),
        SizedBox(
          height: 70,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 24; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: FractionallySizedBox(
                    heightFactor: max(0.05, h[i] / maxV),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: h[i] == 0 ? Colors.white12 : (i == peak ? BA.crimsonSoft : BA.greenSoft.withValues(alpha: 0.8)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final t in ['12a', '6a', '12p', '6p', '11p']) Text(t, style: const TextStyle(fontSize: 10.5, color: Colors.white54)),
        ]),
      ]),
    );
  }

  Widget _triggers(BuildContext context, AppState app) {
    final t = app.triggerCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = t.take(6).toList();
    final maxV = top.isEmpty ? 1 : top.first.value;
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: top.isEmpty
          ? Text('Tag your cravings with a trigger and the biggest ones will rank here.', style: Theme.of(context).textTheme.bodyMedium)
          : Column(children: [
              for (final e in top)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    SizedBox(width: 108, child: Text(e.key, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: e.value / maxV, minHeight: 10, backgroundColor: Colors.white12, valueColor: const AlwaysStoppedAnimation(BA.green)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
            ]),
    );
  }

  Widget _savings(BuildContext context, AppState app) {
    final p = app.profile!;
    final perDay = p.cigsPerDay / max(1, p.packSize) * p.packPrice;
    Widget cell(String v, String l) => Expanded(
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600))),
            const SizedBox(height: 2),
            Text(l, style: Theme.of(context).textTheme.bodySmall),
          ]),
        );
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        Row(children: [cell(money(app, app.moneySaved), 'saved so far'), cell(money(app, perDay * 30), 'per month'), cell(money(app, perDay * 365), 'per year')]),
        const SizedBox(height: 12),
        Text('Based on ${p.cigsPerDay} cigarettes a day at ${p.currency}${p.packPrice.toStringAsFixed(p.packPrice % 1 == 0 ? 0 : 2)} per pack of ${p.packSize}. What will you spend it on?',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  Widget _timeline(BuildContext context, AppState app) {
    final hours = app.elapsed.inSeconds / 3600;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(children: [
        for (var i = 0; i < kMilestones.length; i++)
          _milestone(context, kMilestones[i], hours >= kMilestones[i].hours, last: i == kMilestones.length - 1),
      ]),
    );
  }

  Widget _milestone(BuildContext context, Milestone m, bool done, {required bool last}) {
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: Column(children: [
            Container(
              margin: const EdgeInsets.only(top: 4),
              width: 18,
              height: 18,
              decoration: BoxDecoration(shape: BoxShape.circle, color: done ? BA.green : Colors.white10, border: Border.all(color: done ? BA.greenSoft : Colors.white30)),
              child: done ? const Icon(Icons.check_rounded, size: 13) : null,
            ),
            if (!last) Expanded(child: Container(width: 2, color: Colors.white.withValues(alpha: 0.14))),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Opacity(
              opacity: done ? 1 : 0.55,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(m.text, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _history(BuildContext context, AppState app) {
    final items = <_Hist>[
      ...app.cravings.map((c) => _Hist(c.at, c.resisted ? Icons.shield_rounded : Icons.warning_amber_rounded, c.resisted ? BA.greenSoft : BA.crimsonSoft,
          'Craving ${c.intensity}/10${c.trigger != null ? ' · ${c.trigger}' : ''}', c.note, () => app.deleteCraving(c.id))),
      ...app.slips.map((s) => _Hist(s.at, Icons.favorite_border_rounded, BA.crimsonSoft, 'Slip · ${s.count} cigarette${s.count == 1 ? '' : 's'}${s.trigger != null ? ' · ${s.trigger}' : ''}', s.note, () => app.deleteSlip(s.id))),
    ]..sort((a, b) => b.at.compareTo(a.at));
    if (items.isEmpty) {
      return GlassCard(child: Text('Nothing yet. This is where your wins (and any honest slips) will live.', style: Theme.of(context).textTheme.bodyMedium));
    }
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Column(children: [
        for (final h in items.take(25))
          ListTile(
            dense: true,
            leading: Icon(h.icon, color: h.color),
            title: Text(h.title),
            subtitle: Text('${DateFormat('d MMM, HH:mm').format(h.at)}${h.note != null ? '\n${h.note}' : ''}', style: Theme.of(context).textTheme.bodySmall),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.white38),
              onPressed: () async {
                if (await confirm(context, title: 'Delete this entry?', message: 'It will be removed from your history.', yes: 'Delete', danger: true)) h.onDelete();
              },
            ),
          ),
      ]),
    );
  }
}

class _Hist {
  final DateTime at;
  final IconData icon;
  final Color color;
  final String title;
  final String? note;
  final VoidCallback onDelete;
  _Hist(this.at, this.icon, this.color, this.title, this.note, this.onDelete);
}

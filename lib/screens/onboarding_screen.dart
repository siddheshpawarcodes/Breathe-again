import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../services/notifier.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;
  static const _pages = 6;

  final _name = TextEditingController();
  final _cigs = TextEditingController(text: '15');
  final _pack = TextEditingController(text: '20');
  final _price = TextEditingController(text: '10');
  final _cur = TextEditingController(text: '₹');
  final _reasonCtl = TextEditingController();
  int _years = 5;
  bool _quitNow = true;
  DateTime _quitAt = DateTime.now();
  final List<String> _reasons = [];
  final Set<String> _triggers = {};
  bool _remind = true;
  TimeOfDay _remindAt = const TimeOfDay(hour: 9, minute: 0);

  static const _reasonIdeas = [
    'My health',
    'My family',
    'Money',
    'Freedom',
    'Breathing and fitness',
    'Self-respect',
  ];

  @override
  void dispose() {
    _page.dispose();
    for (final c in [_name, _cigs, _pack, _price, _cur, _reasonCtl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(int to) {
    FocusScope.of(context).unfocus();
    _page.animateToPage(
      to,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    final app = context.read<AppState>();
    final lib = context.read<ContentLibrary>();
    final profile = Profile(
      name: _name.text.trim(),
      quitAt: _quitNow ? DateTime.now() : _quitAt,
      cigsPerDay: (int.tryParse(_cigs.text) ?? 15).clamp(1, 200),
      packSize: (int.tryParse(_pack.text) ?? 20).clamp(1, 100),
      packPrice: double.tryParse(_price.text.replaceAll(',', '.')) ?? 10,
      currency: _cur.text.trim().isEmpty ? '₹' : _cur.text.trim(),
      yearsSmoked: _years,
      reasons: _reasons,
      triggers: _triggers.toList(),
    );
    app.updateSettings((s) {
      s.remindersOn = _remind;
      s.riskReminders = _remind;
      s.reminderHour = _remindAt.hour;
      s.reminderMinute = _remindAt.minute;
    });
    if (_remind) {
      final ok = await Notifier.requestPermission();
      if (!ok) {
        app.updateSettings((s) {
          s.remindersOn = false;
          s.riskReminders = false;
        });
      }
    }
    await app.completeOnboarding(profile);
    Notifier.sync(app, lib);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppBackground(child: SizedBox.expand()),
          PageView(
            controller: _page,
            physics: const NeverScrollableScrollPhysics(),
            onPageChanged: (v) => setState(() => _i = v),
            children: [
              _welcome(),
              _about(),
              _habit(),
              _quit(),
              _why(),
              _finalPage(),
            ],
          ),
          // Back arrow + progress bar. It fades in with the page position, so it
          // is never drawn over the welcome page (not even mid-transition).
          AnimatedBuilder(
            animation: _page,
            builder: (context, child) {
              final pos = _page.hasClients ? (_page.page ?? _i.toDouble()) : _i.toDouble();
              final t = pos.clamp(0.0, 1.0).toDouble();
              return IgnorePointer(
                ignoring: pos < 0.9,
                child: Opacity(opacity: t * t, child: child),
              );
            },
            child: Align(
              alignment: Alignment.topCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 20, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _go(_i - 1),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                        ),
                      ),
                      Expanded(
                        child: Row(
                          children: [
                            for (var k = 1; k < _pages; k++)
                              Expanded(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  height: 4,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: k <= _i
                                        ? BA.greenSoft
                                        : Colors.white24,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scroll(List<Widget> children, {required Widget bottom}) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 64, 22, 20),
              children: children,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
            child: bottom,
          ),
        ],
      ),
    );
  }

  Widget _welcome() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/hero.jpg',
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00000000),
                Color(0x00000000),
                Color(0x000D2B52),
                Color(0xE60D2B52),
              ],
              stops: [0, 0.55, 0.82, 1],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(26, 18, 26, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Breath\nAgain',
                  style: TextStyle(
                    fontSize: 58,
                    height: 0.98,
                    fontWeight: FontWeight.w300,
                    color: BA.navy,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Quit smoking by retraining the part of you that believes the lie.',
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    color: BA.navy.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(Icons.wifi_off_rounded, 'Fully offline'),
                    _pill(Icons.lock_rounded, 'Private by design'),
                    _pill(Icons.psychology_rounded, 'Mind training'),
                  ],
                ),
                const Spacer(),
                GlassButton(
                  label: 'Begin',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => _go(1),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(IconData i, String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      color: Colors.white.withValues(alpha: 0.45),
      border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 15, color: BA.navy),
        const SizedBox(width: 6),
        Text(
          t,
          style: const TextStyle(
            fontSize: 12.5,
            color: BA.navy,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _about() {
    return _scroll([
      Text(
        'First, a little about you',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'Everything you enter stays on this phone. Nothing is ever uploaded.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 22),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'What should I call you? (optional)',
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'How many years have you smoked? $_years',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Slider(
              value: _years.toDouble(),
              min: 1,
              max: 50,
              divisions: 49,
              onChanged: (v) => setState(() => _years = v.round()),
            ),
          ],
        ),
      ),
    ], bottom: GlassButton(label: 'Continue', onPressed: () => _go(2)));
  }

  Widget _habit() {
    return _scroll([
      Text(
        'Your habit, in numbers',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'This powers your savings and "cigarettes not smoked" counters.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 22),
      GlassCard(
        child: Column(
          children: [
            TextField(
              controller: _cigs,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cigarettes per day',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pack,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cigarettes per pack',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _cur,
                    decoration: const InputDecoration(labelText: 'Currency'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Price of one pack'),
            ),
          ],
        ),
      ),
    ], bottom: GlassButton(label: 'Continue', onPressed: () => _go(3)));
  }

  Widget _quit() {
    return _scroll([
      Text(
        'When did you stop?',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'Your smoke-free clock starts here.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 22),
      GlassCard(
        tint: _quitNow ? BA.green : null,
        onTap: () => setState(() => _quitNow = true),
        child: Row(
          children: [
            Icon(
              _quitNow
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: BA.greenSoft,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Right now',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'My last cigarette was my last cigarette.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      GlassCard(
        tint: !_quitNow ? BA.green : null,
        onTap: () async {
          setState(() => _quitNow = false);
          final d = await showDatePicker(
            context: context,
            initialDate: _quitAt,
            firstDate: DateTime(2000),
            lastDate: DateTime.now().add(const Duration(days: 60)),
          );
          if (d == null || !mounted) return;
          final t = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(_quitAt),
          );
          if (t == null) return;
          setState(
            () => _quitAt = DateTime(d.year, d.month, d.day, t.hour, t.minute),
          );
        },
        child: Row(
          children: [
            Icon(
              !_quitNow
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: BA.greenSoft,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'A specific date and time',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _quitNow
                        ? 'Already quit earlier, or planning a quit day.'
                        : DateFormat('EEE d MMM yyyy, HH:mm').format(_quitAt),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ], bottom: GlassButton(label: 'Continue', onPressed: () => _go(4)));
  }

  Widget _why() {
    return _scroll([
      Text(
        'Why are you doing this?',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'On a hard day, your own reasons will be shown back to you.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in _reasonIdeas)
            GlassChip(
              label: r,
              selected: _reasons.contains(r),
              onTap: () => setState(
                () =>
                    _reasons.contains(r) ? _reasons.remove(r) : _reasons.add(r),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _reasonCtl,
                decoration: const InputDecoration(
                  hintText: 'Write your own reason',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onSubmitted: (_) => _addReason(),
              ),
            ),
            IconButton(
              onPressed: _addReason,
              icon: const Icon(Icons.add_circle_rounded, color: BA.greenSoft),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      for (final r in _reasons.where((r) => !_reasonIdeas.contains(r)))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.check_circle_rounded, color: BA.greenSoft),
          title: Text(r),
          trailing: IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () => setState(() => _reasons.remove(r)),
          ),
        ),
      const SizedBox(height: 14),
      Text(
        'When do cravings usually hit?',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in kDefaultTriggers)
            GlassChip(
              label: t,
              selected: _triggers.contains(t),
              onTap: () => setState(
                () => _triggers.contains(t)
                    ? _triggers.remove(t)
                    : _triggers.add(t),
              ),
            ),
        ],
      ),
    ], bottom: GlassButton(label: 'Continue', onPressed: () => _go(5)));
  }

  void _addReason() {
    final t = _reasonCtl.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _reasons.add(t);
      _reasonCtl.clear();
    });
  }

  Widget _finalPage() {
    return _scroll(
      [
        Text('Almost there', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          'One gentle nudge a day helps the new belief stick.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 22),
        GlassCard(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Daily reminder'),
                subtitle: Text(
                  'Scheduled by your phone, no server. You can change this later.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: _remind,
                onChanged: (v) => setState(() => _remind = v),
              ),
              if (_remind)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me at'),
                  trailing: Text(
                    _remindAt.format(context),
                    style: const TextStyle(
                      color: BA.greenSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: _remindAt,
                    );
                    if (t != null) setState(() => _remindAt = t);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_rounded, color: BA.greenSoft),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'You can add a PIN lock any time in Settings. No account, no cloud, no tracking, ever.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: GlassButton(
        label: 'Start my journey',
        icon: Icons.air_rounded,
        onPressed: _finish,
      ),
    );
  }
}

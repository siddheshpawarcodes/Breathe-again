import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../audio/ambient_synth.dart';
import '../audio/session_controller.dart';
import '../audio/speech_engine.dart';
import '../content/content.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/pace_stepper.dart';
import '../widgets/visuals.dart';

class PlayerScreen extends StatefulWidget {
  final SessionDef def;
  const PlayerScreen({super.key, required this.def});

  static Future<void> open(BuildContext context, SessionDef def) {
    return Navigator.of(context).push(PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 700),
      reverseTransitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, _, _) => PlayerScreen(def: def),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final SessionController c;
  bool _ui = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    c = SessionController(
      app: context.read<AppState>(),
      lib: context.read<ContentLibrary>(),
      def: widget.def,
      engine: context.read<SpeechEngine>(),
    );
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    c.start();
    _armHide();
  }

  @override
  void dispose() {
    _hide?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    c.dispose();
    super.dispose();
  }

  void _armHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 7), () {
      if (mounted && c.playing && !_sheetOpen) setState(() => _ui = false);
    });
  }

  bool _sheetOpen = false;

  void _tap() {
    if (c.dim) {
      c.toggleDim();
      setState(() => _ui = true);
      _armHide();
      return;
    }
    setState(() => _ui = !_ui);
    if (_ui) _armHide();
  }

  Future<T?> _sheet<T>(WidgetBuilder b) async {
    _sheetOpen = true;
    final r = await showGlassSheet<T>(context, builder: b);
    _sheetOpen = false;
    _armHide();
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final scenes = scenesFor(s.sceneSet, nightOnly: widget.def.id == 'sleep' && s.sceneSet == 'all');
    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tap,
              child: Stack(fit: StackFit.expand, children: [
                SceneSlideshow(scenes: scenes, seconds: s.sceneSeconds, running: c.playing || c.preparing),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0x88000000)],
                      stops: [0, 0.25, 0.55, 1],
                    ),
                  ),
                ),
                const FloatingMotes(),
                _centre(context),
                _topBar(context),
                _bottomBar(context),
                if (c.preparing) _preparing(),
                if (c.finished) _finishedOverlay(context),
                IgnorePointer(
                  ignoring: !c.dim,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 1200),
                    opacity: c.dim ? 0.93 : 0,
                    child: Container(
                      color: Colors.black,
                      alignment: Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 60),
                        child: Text('Tap to wake the screen', style: TextStyle(color: Colors.white.withValues(alpha: 0.25), fontSize: 13)),
                      ),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }

  Widget _centre(BuildContext context) {
    final showRing = c.breathing && !c.finished;
    final text = c.currentText;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showRing) ...[
              const Spacer(flex: 2),
              const BreathingRing(size: 220),
              const SizedBox(height: 28),
            ] else
              const Spacer(flex: 3),
            if (c.subtitles && !c.preparing && !c.finished)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 1100),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: Container(
                  key: ValueKey(text),
                  constraints: const BoxConstraints(minHeight: 90),
                  alignment: Alignment.center,
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: text.length > 90 ? 22 : 27,
                      height: 1.42,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0.2,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 18),
                        Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4, offset: const Offset(0, 1)),
                      ],
                    ),
                  ),
                ),
              ),
            const Spacer(flex: 3),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final remaining = c.stopInSeconds;
    String? sub;
    if (widget.def.rescue) {
      final left = (300 - c.elapsedSeconds).clamp(0, 9999);
      sub = left > 0 ? 'Urges usually peak within ~5 minutes · ${_mmss(left)}' : 'You rode it out';
    } else if (remaining != null) {
      sub = 'Fades out in ${_mmss(remaining)}';
    } else {
      sub = _mmss(c.elapsedSeconds);
    }
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 400),
      opacity: _ui ? 1 : 0,
      child: IgnorePointer(
        ignoring: !_ui,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Row(children: [
              _roundBtn(Icons.keyboard_arrow_down_rounded, () => Navigator.of(context).maybePop(), size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.def.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                  Text(sub, style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.8), shadows: const [Shadow(color: Colors.black54, blurRadius: 6)])),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback? onTap, {double size = 52, bool active = false, Color? color}) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? (color ?? BA.green).withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.5),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 400),
      opacity: _ui ? 1 : 0,
      child: IgnorePointer(
        ignoring: !_ui || c.finished,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: GlassCard(
                      radius: 32,
                      padding: const EdgeInsets.fromLTRB(18, 50, 18, 14),
                      fillOpacity: 0.12,
                      child: _controlsColumn(),
                    ),
                  ),
                  // Play / pause sits ABOVE the controls, docked on the card's top edge.
                  GestureDetector(
                    onTap: () {
                      c.toggle();
                      _armHide();
                    },
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [BA.greenSoft, BA.green]),
                        boxShadow: [BoxShadow(color: BA.green.withValues(alpha: 0.5), blurRadius: 24)],
                        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.5),
                      ),
                      child: Icon(c.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 44),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controlsColumn() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: c.progress,
                      minHeight: 3,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      valueColor: const AlwaysStoppedAnimation(BA.greenSoft),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    _roundBtn(Icons.skip_previous_rounded, c.previous, size: 48),
                    Text(_mmss(c.elapsedSeconds), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85))),
                    _roundBtn(Icons.skip_next_rounded, c.next, size: 48),
                  ]),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    _tool(Icons.music_note_rounded, 'Sound', false, _soundSheet),
                    if (widget.def.voice) _tool(c.voiceOn ? Icons.record_voice_over_rounded : Icons.voice_over_off_rounded, 'Voice', c.voiceOn, () => c.setVoiceOn(!c.voiceOn)),
                    _tool(Icons.air_rounded, 'Breathe', c.breathing, c.toggleBreathing),
                    _tool(Icons.landscape_rounded, 'Scenes', false, _scenesSheet),
                    _tool(Icons.timer_outlined, 'Timer', c.stopInSeconds != null, _timerSheet),
                    _tool(Icons.bedtime_rounded, 'Dim', false, c.toggleDim),
                  ]),
    ]);
  }

  Widget _tool(IconData icon, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        onTap();
        _armHide();
      },
      behavior: HitTestBehavior.opaque,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 24, color: on ? BA.greenSoft : Colors.white.withValues(alpha: 0.85)),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 11, color: on ? BA.greenSoft : Colors.white.withValues(alpha: 0.7))),
      ]),
    );
  }

  Widget _preparing() {
    return Container(
      color: Colors.black.withValues(alpha: 0.35),
      alignment: Alignment.center,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: BA.greenSoft)),
          const SizedBox(height: 14),
          const Text('Preparing your calm space', style: TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text('Building sounds on your device (first time only)', style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }

  Widget _finishedOverlay(BuildContext context) {
    final rescue = widget.def.rescue;
    return Container(
      color: Colors.black.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: GlassCard(
        padding: const EdgeInsets.all(24),
        child: rescue ? _RescueDone(controller: c, onClose: () => Navigator.of(context).maybePop()) : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.spa_rounded, size: 44, color: BA.greenSoft),
            const SizedBox(height: 12),
            Text('Session complete', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Every session teaches your mind a little more freedom.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 20),
            GlassButton(label: 'Done', onPressed: () => Navigator.of(context).maybePop()),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ sheets

  void _soundSheet() {
    _sheet<void>((ctx) => ListenableBuilder(
          listenable: c,
          builder: (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Background sound', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Generated on your device. Nothing is downloaded.', style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 14),
            for (final a in kAmbients)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(a.icon, color: c.ambientId == a.id ? BA.greenSoft : Colors.white70),
                title: Text(a.name),
                subtitle: Text(a.blurb, style: Theme.of(ctx).textTheme.bodySmall),
                trailing: c.ambientId == a.id ? const Icon(Icons.check_circle_rounded, color: BA.greenSoft) : null,
                onTap: () => c.setAmbient(a.id),
              ),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.music_note_rounded, size: 18, color: Colors.white70),
              Expanded(child: Slider(value: c.ambientVolume, onChanged: c.setAmbientVolume, onChangeEnd: (_) => c.saveVolumes())),
              Text('Sound ${(c.ambientVolume * 100).round()}%'),
            ]),
            if (widget.def.voice)
              Row(children: [
                const Icon(Icons.record_voice_over_rounded, size: 18, color: Colors.white70),
                Expanded(child: Slider(value: c.voiceVolume, onChanged: c.setVoiceVolume, onChangeEnd: (_) => c.saveVolumes())),
                Text('Voice ${(c.voiceVolume * 100).round()}%'),
              ]),
            if (widget.def.voice) ...[
              const SizedBox(height: 10),
              Text('Voice pace', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 8),
              PaceStepper(value: c.pace, onChanged: c.setPace),
              const SizedBox(height: 4),
              Text('Takes effect from the next line.', style: Theme.of(ctx).textTheme.bodySmall),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show words on screen'),
              value: c.subtitles,
              onChanged: (_) => c.toggleSubtitles(),
            ),
          ]),
        ));
  }

  void _scenesSheet() {
    final app = context.read<AppState>();
    _sheet<void>((ctx) => StatefulBuilder(builder: (ctx, set) {
          final s = app.settings;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Visuals', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              GlassChip(
                label: 'All scenes',
                selected: s.sceneSet == 'all',
                onTap: () {
                  app.updateSettings((x) => x.sceneSet = 'all');
                  set(() {});
                },
              ),
              for (final sc in kScenes)
                GlassChip(
                  label: sc.name,
                  selected: s.sceneSet == sc.stem,
                  onTap: () {
                    app.updateSettings((x) => x.sceneSet = sc.stem);
                    set(() {});
                  },
                ),
            ]),
            const SizedBox(height: 18),
            Text('Change scene every ${s.sceneSeconds} seconds', style: Theme.of(ctx).textTheme.bodyMedium),
            Slider(
              value: s.sceneSeconds.toDouble(),
              min: 8,
              max: 60,
              divisions: 13,
              onChanged: (v) {
                app.updateSettings((x) => x.sceneSeconds = v.round());
                set(() {});
              },
            ),
          ]);
        }));
  }

  void _timerSheet() {
    _sheet<void>((ctx) => ListenableBuilder(
          listenable: c,
          builder: (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sleep timer', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(c.stopInSeconds == null ? 'Off. Plays until the session ends.' : 'Fades out in ${_mmss(c.stopInSeconds!)}', style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              GlassChip(label: 'Off', selected: c.stopInSeconds == null, onTap: () => c.setStopIn(null)),
              for (final m in [5, 10, 15, 20, 30, 45, 60]) GlassChip(label: '$m min', onTap: () => c.setStopIn(m)),
            ]),
          ]),
        ));
  }
}

String _mmss(int s) {
  final m = s ~/ 60;
  final r = s % 60;
  return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
}

class _RescueDone extends StatefulWidget {
  final SessionController controller;
  final VoidCallback onClose;
  const _RescueDone({required this.controller, required this.onClose});

  @override
  State<_RescueDone> createState() => _RescueDoneState();
}

class _RescueDoneState extends State<_RescueDone> {
  double intensity = 6;
  String? trigger;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.emoji_events_rounded, size: 46, color: BA.greenSoft),
        const SizedBox(height: 10),
        Text('You rode it out.', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text('That craving lost. Each one you outlast weakens the addiction.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 18),
        Align(alignment: Alignment.centerLeft, child: Text('How strong was it at its peak? ${intensity.round()}/10', style: Theme.of(context).textTheme.titleMedium)),
        Slider(value: intensity, min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => intensity = v)),
        Align(alignment: Alignment.centerLeft, child: Text('What set it off?', style: Theme.of(context).textTheme.titleMedium)),
        const SizedBox(height: 8),
        TriggerWrap(options: triggerOptions(app), selected: trigger, onChanged: (v) => setState(() => trigger = v)),
        const SizedBox(height: 20),
        GlassButton(
          label: 'Log this win',
          icon: Icons.check_rounded,
          onPressed: () {
            app.logCraving(intensity: intensity.round(), trigger: trigger, resisted: true, durationSec: widget.controller.elapsedSeconds);
            widget.onClose();
          },
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () async {
            final saved = await showSlipSheet(context);
            if (saved) widget.onClose();
          },
          child: Text('I smoked anyway', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        ),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../audio/ambient_synth.dart';
import '../audio/speech_engine.dart';
import '../content/content.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import 'player_screen.dart';

class TrainScreen extends StatelessWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lib = context.read<ContentLibrary>();
    final engine = context.read<SpeechEngine>();
    final custom = app.settings.customAffirmations;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Train', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(
                'Slow, repeated, calm listening teaches your mind a new truth. Use headphones if you can, and let the visuals hold your focus.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        for (final s in kSessions) _SessionCard(def: s, lib: lib, app: app, custom: custom),
        const SectionTitle('Voice engine'),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            const Icon(Icons.memory_rounded, color: BA.greenSoft),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(engine.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Text becomes speech on this phone, mixed live with ${kAmbients.length - 1} synthesised soundscapes. '
                  'No internet, no servers. Tune the voice in Settings.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
            ),
          ]),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  final SessionDef def;
  final ContentLibrary lib;
  final AppState app;
  final List<String> custom;
  const _SessionCard({required this.def, required this.lib, required this.app, required this.custom});

  @override
  Widget build(BuildContext context) {
    final mins = def.estimateMinutes(lib, custom, rate: app.settings.voiceRate);
    final ambient = kAmbients.firstWhere((a) => a.id == def.ambientId, orElse: () => kAmbients[1]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        radius: 28,
        padding: const EdgeInsets.all(18),
        tint: def.rescue ? BA.crimson : null,
        onTap: () => PlayerScreen.open(context, def),
        child: Row(children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [def.color.withValues(alpha: 0.65), def.color.withValues(alpha: 0.25)]),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: Icon(def.icon, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(def.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 3),
              Text(def.subtitle, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _tag(Icons.schedule_rounded, '~$mins min'),
                if (def.voice) _tag(Icons.record_voice_over_rounded, 'Voice') else _tag(Icons.voice_over_off_rounded, 'Silent'),
                if (def.ambientId != 'none') _tag(ambient.icon, def.ambientId == 'pad' ? 'Your sound' : ambient.name),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.play_circle_fill_rounded, size: 40, color: BA.greenSoft),
        ]),
      ),
    );
  }

  Widget _tag(IconData i, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 13, color: Colors.white60),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
      ]);
}

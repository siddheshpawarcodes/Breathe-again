import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../audio/ambient_synth.dart';
import '../../data/app_state.dart';
import '../../widgets/glass.dart';
import '../../widgets/visuals.dart';
import 'settings_kit.dart';

class SoundPage extends StatelessWidget {
  const SoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    return SettingsPage(
      title: 'Sound & scenes',
      subtitle: 'The soft sound and pictures that keep you focused.',
      children: [
        const SectionTitle('Background sound'),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in kAmbients) GlassChip(label: a.name, icon: a.icon, selected: s.ambientId == a.id, onTap: () => app.updateSettings((x) => x.ambientId = a.id)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              const Expanded(child: Text('Volume', style: TextStyle(fontWeight: FontWeight.w500))),
              Text('${(s.ambientVolume * 100).round()}%', style: const TextStyle(color: Color(0xFFA6D95B), fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
            Slider(value: s.ambientVolume, onChanged: (v) => app.updateSettings((x) => x.ambientVolume = v)),
          ]),
        ),
        const SectionTitle('During a session'),
        SettingsGroup(children: [
          SettingsSwitch(title: 'Show words on screen', subtitle: 'Subtitles as each line is spoken.', value: s.subtitles, onChanged: (v) => app.updateSettings((x) => x.subtitles = v)),
          SettingsSwitch(title: 'Breathing guide', subtitle: 'A slow ring that breathes with you.', value: s.breathingGuide, onChanged: (v) => app.updateSettings((x) => x.breathingGuide = v)),
        ]),
        const SectionTitle('Calming scenes'),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              GlassChip(label: 'All', selected: s.sceneSet == 'all', onTap: () => app.updateSettings((x) => x.sceneSet = 'all')),
              for (final sc in kScenes) GlassChip(label: sc.name, selected: s.sceneSet == sc.stem, onTap: () => app.updateSettings((x) => x.sceneSet = sc.stem)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              const Expanded(child: Text('Scene changes every', style: TextStyle(fontWeight: FontWeight.w500))),
              Text('${s.sceneSeconds}s', style: const TextStyle(color: Color(0xFFA6D95B), fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
            Slider(value: s.sceneSeconds.toDouble().clamp(8, 60).toDouble(), min: 8, max: 60, onChanged: (v) => app.updateSettings((x) => x.sceneSeconds = v.round())),
          ]),
        ),
      ],
    );
  }
}

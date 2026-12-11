import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../audio/neural_speech_engine.dart';
import '../../audio/speech_engine.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/pace_stepper.dart';
import 'settings_kit.dart';

/// Pick a voice, hear it, and tune pace and volume, all in one place.
class VoicePage extends StatefulWidget {
  const VoicePage({super.key});

  /// Friendly display name for a voice (Android ids look like en-us-x-tpc-local).
  static String friendly(VoiceOption v) => _VoicePageState.friendly(v);

  /// The Android Google voice "tpc".
  static bool isTpc(VoiceOption v) => _VoicePageState.isTpc(v);

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> {
  static const _sample =
      'Breathe in slowly... and let it go. With every breath, I am calm, free and in control. I am a non-smoker.';

  late final Future<List<VoiceOption>> _voices;
  String? _playingKey; // which voice is being previewed right now
  late final SpeechEngine _engine;

  @override
  void initState() {
    super.initState();
    _engine = context.read<SpeechEngine>();
    _voices = _engine.voices();
  }

  Timer? _replayTimer;

  /// After the pace changes, play the sample again so the change can be heard.
  void _replaySoon() {
    _replayTimer?.cancel();
    _replayTimer = Timer(const Duration(milliseconds: 800), () async {
      if (!mounted) return;
      await _stop();
      if (mounted) await _preview(_current(context.read<AppState>().settings));
    });
  }

  @override
  void dispose() {
    _replayTimer?.cancel();
    _engine.stop();
    super.dispose();
  }

  static VoiceOption _current(AppSettings s) {
    if (s.voiceName == null || s.voiceLocale == NeuralSpeechEngine.neuralLocale) {
      return const VoiceOption(NeuralSpeechEngine.neuralName, NeuralSpeechEngine.neuralLocale);
    }
    return VoiceOption(s.voiceName!, s.voiceLocale ?? 'en-US');
  }

  /// The Android Google voice "tpc" (en-US) that you asked for.
  static bool isTpc(VoiceOption v) => v.name.toLowerCase().contains('-x-tpc-');
  static bool _isTpc(VoiceOption v) => isTpc(v);

  static String _key(VoiceOption v) => '${v.locale}|${v.name}';

  /// Android voice ids look like "en-us-x-tpf-local"; show something friendlier.
  static String friendly(VoiceOption v) {
    if (v.locale == NeuralSpeechEngine.neuralLocale) return v.name;
    final m = RegExp(r'^[a-z]{2,3}-[a-z]{2}-x-([a-z0-9]+)-(local|network)$', caseSensitive: false).firstMatch(v.name);
    if (m != null) return 'Phone voice ${m.group(1)!.toUpperCase()}';
    return v.name;
  }

  int _token = 0; // newest preview wins; older ones must not touch the engine

  Future<void> _preview(VoiceOption v) async {
    final app = context.read<AppState>();
    final s = app.settings;
    final key = _key(v);
    final prev = _playingKey;
    final mine = ++_token;
    if (prev != null) {
      await _engine.stop();
      if (prev == key) {
        if (mounted) setState(() => _playingKey = null);
        return;
      }
    }
    if (!mounted || mine != _token) return;
    setState(() => _playingKey = key);
    await _engine.setVoice(v);
    await _engine.speak(_sample, rate: s.voiceRate, pitch: s.voicePitch, volume: s.voiceVolume);
    if (mine != _token) return; // a newer preview took over
    // Finished (or stopped): go back to the voice that is actually selected.
    await _engine.setVoice(_current(app.settings));
    if (mounted) setState(() => _playingKey = null);
  }

  Future<void> _stop() async {
    _token++;
    final settings = context.read<AppState>().settings;
    await _engine.stop();
    await _engine.setVoice(_current(settings));
    if (mounted) setState(() => _playingKey = null);
  }

  Future<void> _select(VoiceOption v) async {
    final app = context.read<AppState>();
    app.updateSettings((x) {
      x.voiceName = v.name;
      x.voiceLocale = v.locale;
    });
    await _engine.setVoice(v);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final cur = _current(s);
    final isNeural = cur.locale == NeuralSpeechEngine.neuralLocale;
    final playingCurrent = _playingKey == _key(cur);
    final t = Theme.of(context).textTheme;

    return SettingsPage(
      title: 'Voice',
      subtitle: 'The voice that guides you. It always stays on this phone.',
      children: [
        // ------------------------------------------------ hero + try it
        GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const IconBadge(Icons.record_voice_over_rounded, color: BA.greenSoft, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Selected voice', style: t.bodySmall),
                  const SizedBox(height: 2),
                  Text(friendly(cur), style: t.titleMedium),
                  const SizedBox(height: 2),
                  Text(isNeural ? 'Natural · works offline' : 'Phone voice · works offline', style: t.bodySmall?.copyWith(color: BA.greenSoft)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
              ),
              child: Text('"$_sample"', style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic, height: 1.5)),
            ),
            const SizedBox(height: 16),
            GlassButton(
              label: playingCurrent ? 'Stop' : 'Try this voice',
              icon: playingCurrent ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: playingCurrent ? BA.crimson : BA.green,
              onPressed: () => playingCurrent ? _stop() : _preview(cur),
            ),
            if (playingCurrent) ...[
              const SizedBox(height: 12),
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(8)),
                child: LinearProgressIndicator(minHeight: 4, color: BA.greenSoft, backgroundColor: Colors.white12),
              ),
              const SizedBox(height: 8),
              Text('The first time can take a few seconds while the voice wakes up.', style: t.bodySmall),
            ],
          ]),
        ),

        // ---------------------------------------------------- tuning
        const SectionTitle('Tune it'),
        SettingsGroup(
          padding: const EdgeInsets.only(top: 4, bottom: 12),
          children: [
            SettingsSwitch(
              title: 'Speak affirmations aloud',
              subtitle: 'Turn off to read the words in silence.',
              value: s.voiceOn,
              onChanged: (v) => app.updateSettings((x) => x.voiceOn = v),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Pace', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 10),
                PaceStepper(
                  value: s.voiceRate,
                  onChanged: (v) {
                    app.updateSettings((x) => x.voiceRate = v);
                    _replaySoon();
                  },
                ),
                const SizedBox(height: 6),
                Text('Tap − or + and the sample plays again so you can hear it.', style: t.bodySmall),
              ]),
            ),
            if (!isNeural)
              SettingsSlider(
                label: 'Pitch',
                value: s.voicePitch,
                min: 0.7,
                max: 1.3,
                hint: s.voicePitch < 0.9 ? 'deeper' : s.voicePitch > 1.05 ? 'lighter' : 'neutral',
                onChanged: (v) => app.updateSettings((x) => x.voicePitch = v),
              ),
            SettingsSlider(
              label: 'Voice volume',
              value: s.voiceVolume,
              min: 0.2,
              max: 1,
              hint: '${(s.voiceVolume * 100).round()}%',
              onChanged: (v) => app.updateSettings((x) => x.voiceVolume = v),
            ),
            SettingsSlider(
              label: 'Background sound volume',
              value: s.ambientVolume,
              min: 0,
              max: 1,
              hint: '${(s.ambientVolume * 100).round()}%',
              onChanged: (v) => app.updateSettings((x) => x.ambientVolume = v),
            ),
          ],
        ),
        const SettingsNote('Background sound volume is also on the player: tap Sound during any session.'),

        // ---------------------------------------------------- voices
        const SectionTitle('Choose a voice'),
        FutureBuilder<List<VoiceOption>>(
          future: _voices,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const GlassCard(child: Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: BA.greenSoft))));
            }
            final list = snap.data ?? const <VoiceOption>[];
            final neural = list.where((v) => v.locale == NeuralSpeechEngine.neuralLocale).toList();
            final phone = list.where((v) => v.locale != NeuralSpeechEngine.neuralLocale).toList()
              ..sort((a, b) => (_isTpc(b) ? 1 : 0).compareTo(_isTpc(a) ? 1 : 0));
            Widget row(VoiceOption v, {String? badge}) {
              final selected = _key(v) == _key(cur);
              final playing = _playingKey == _key(v);
              return ListTile(
                contentPadding: const EdgeInsets.only(left: 18, right: 8, top: 2, bottom: 2),
                leading: Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? BA.greenSoft : Colors.white38),
                title: Row(children: [
                  Flexible(child: Text(friendly(v), style: const TextStyle(fontWeight: FontWeight.w500))),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: BA.green.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(20)),
                      child: Text(badge, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
                subtitle: Text(v.locale == NeuralSpeechEngine.neuralLocale ? 'Soft, natural, unhurried' : v.locale, style: t.bodySmall),
                trailing: IconButton(
                  tooltip: playing ? 'Stop' : 'Hear this voice',
                  icon: Icon(playing ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded, size: 32, color: playing ? BA.crimsonSoft : BA.greenSoft),
                  onPressed: () => playing ? _stop() : _preview(v),
                ),
                onTap: () => _select(v),
              );
            }

            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SettingsGroup(children: [for (final v in neural) row(v, badge: 'CALM')]),
              if (phone.isNotEmpty) ...[
                const SectionTitle('Voices already on your phone'),
                SettingsGroup(children: [for (final v in phone) row(v, badge: _isTpc(v) ? 'SUGGESTED' : null)]),
                const SettingsNote('Only voices that work without internet are listed.'),
              ],
            ]);
          },
        ),
      ],
    );
  }
}

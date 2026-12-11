import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../audio/ambient_synth.dart';
import '../audio/speech_engine.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import 'settings/about_page.dart';
import 'settings/affirmations_page.dart';
import 'settings/data_page.dart';
import 'settings/plan_page.dart';
import 'settings/privacy_page.dart';
import 'settings/profile_page.dart';
import 'settings/reminders_page.dart';
import 'settings/settings_kit.dart';
import 'settings/sound_page.dart';
import 'settings/support_page.dart';
import 'settings/voice_page.dart';

/// Settings hub: a calm grid of tiles. Each tile opens its own tidy page.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final p = app.profile;
    final t = Theme.of(context).textTheme;

    final tiles = <_Tile>[
      _Tile(Icons.person_rounded, Icons.person_outline_rounded, 'Profile', p == null ? 'Set your quit date' : 'Quit ${DateFormat('d MMM').format(p.quitAt)}', const ProfilePage()),
      _Tile(Icons.psychology_alt_rounded, Icons.route_rounded, 'My plan', (p?.plans.length ?? 0) == 0 ? 'Trigger plans' : '${p!.plans.length} trigger ${p.plans.length == 1 ? 'plan' : 'plans'}', const PlanPage()),
      _Tile(Icons.volunteer_activism_rounded, Icons.favorite_border_rounded, 'Support', 'Quit aids, helplines', const SupportPage()),
      _Tile(Icons.record_voice_over_rounded, Icons.mic_none_rounded, 'Voice', s.voiceOn ? _voiceLabel(s) : 'Silent mode', const VoicePage()),
      _Tile(Icons.graphic_eq_rounded, Icons.landscape_outlined, 'Sound & scenes', 'Sound · ${_ambientName(s.ambientId)}', const SoundPage()),
      _Tile(Icons.notifications_active_rounded, Icons.notifications_none_rounded, 'Reminders', s.remindersOn ? 'Daily at ${TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute).format(context)}' : 'Off', const RemindersPage()),
      _Tile(Icons.lock_rounded, Icons.shield_outlined, 'Privacy', s.lockOn ? 'PIN lock on' : 'PIN lock off', const PrivacyPage()),
      _Tile(Icons.format_quote_rounded, Icons.edit_note_rounded, 'My words', '${s.customAffirmations.length} of your own', const AffirmationsPage()),
      _Tile(Icons.folder_rounded, Icons.cloud_off_outlined, 'Data', 'Backup or erase', const DataPage()),
      _Tile(Icons.info_rounded, Icons.info_outline_rounded, 'About', 'Breath Again 1.0', const AboutPage()),
    ];

    final days = p == null ? 0 : DateTime.now().difference(p.quitAt).inDays.clamp(0, 100000);
    final goal = days < 7 ? 7 : days < 30 ? 30 : days < 90 ? 90 : 365;
    final progress = (days / goal).clamp(0.0, 1.0).toDouble();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 14),
            child: Text('Settings', style: t.headlineMedium),
          ),
        ),
        // ------------------------------------------------ journey card
        GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.wb_twilight_rounded, color: BA.greenSoft, size: 26),
              const SizedBox(width: 12),
              Text('Your journey', style: t.titleLarge),
            ]),
            const SizedBox(height: 6),
            Text(p == null ? 'Add your quit date to begin.' : '$days ${days == 1 ? 'day' : 'days'} smoke-free · next goal $goal days', style: t.bodyMedium?.copyWith(color: Colors.white70)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(value: progress, minHeight: 10, color: BA.greenSoft, backgroundColor: Colors.white.withValues(alpha: 0.12)),
            ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(p == null ? '' : DateFormat('d MMM yyyy').format(p.quitAt), style: t.bodySmall),
              Text('$goal days', style: t.bodySmall),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        // ------------------------------------------------ tiles
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.4,
          children: [for (final tile in tiles) _HubTile(tile)],
        ),
      ],
    );
  }

  static String _voiceLabel(AppSettings s) {
    if (s.voiceName == null || s.voiceLocale == 'neural') return 'Calm female voice';
    return VoicePage.friendly(VoiceOption(s.voiceName!, s.voiceLocale ?? 'en-US'));
  }

  static String _ambientName(String id) {
    for (final a in kAmbients) {
      if (a.id == id) return a.name;
    }
    return id;
  }
}

class _Tile {
  final IconData icon;
  final IconData watermark;
  final String title;
  final String subtitle;
  final Widget page;
  const _Tile(this.icon, this.watermark, this.title, this.subtitle, this.page);
}

class _HubTile extends StatelessWidget {
  final _Tile tile;
  const _HubTile(this.tile);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GlassCard(
      padding: EdgeInsets.zero,
      onTap: () => openSettingsPage<void>(context, tile.page),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            bottom: -16,
            child: Icon(tile.watermark, size: 104, color: Colors.white.withValues(alpha: 0.07)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconBadge(tile.icon, color: BA.greenSoft),
              const Spacer(),
              Text(tile.title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(tile.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
            ]),
          ),
        ],
      ),
    );
  }
}

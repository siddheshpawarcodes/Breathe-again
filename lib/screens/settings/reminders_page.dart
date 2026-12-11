import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../data/app_state.dart';
import '../../data/risk.dart';
import '../../services/notifier.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lib = context.read<ContentLibrary>();
    final s = app.settings;
    return SettingsPage(
      title: 'Reminders',
      subtitle: 'A gentle nudge, scheduled by your phone. No server involved.',
      children: [
        SettingsGroup(children: [
          SettingsSwitch(
            title: 'Daily reminder',
            subtitle: s.remindersOn ? 'On' : 'Off',
            value: s.remindersOn,
            onChanged: (v) async {
              if (v) {
                final ok = await Notifier.requestPermission();
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notifications are off for this app. Enable them in system settings.')));
                  return;
                }
              }
              app.updateSettings((x) => x.remindersOn = v);
              Notifier.sync(app, lib);
            },
          ),
          if (s.remindersOn)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              leading: const Icon(Icons.schedule_rounded, color: BA.greenSoft),
              title: const Text('Time', style: TextStyle(fontWeight: FontWeight.w500)),
              trailing: Text(TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute).format(context), style: const TextStyle(color: BA.greenSoft, fontWeight: FontWeight.w700, fontSize: 16)),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute));
                if (t != null) {
                  app.updateSettings((x) {
                    x.reminderHour = t.hour;
                    x.reminderMinute = t.minute;
                  });
                  Notifier.sync(app, lib);
                }
              },
            ),
          if (s.remindersOn)
            SettingsSwitch(
              title: 'Discreet wording',
              subtitle: 'Shows a neutral message on your lock screen instead of your affirmation.',
              value: s.discreetNotifications,
              onChanged: (v) {
                app.updateSettings((x) => x.discreetNotifications = v);
                Notifier.sync(app, lib);
              },
            ),
        ]),
        const SectionTitle('Before a hard hour'),
        SettingsGroup(children: [
          SettingsSwitch(
            title: 'Warn me before my risky times',
            subtitle: s.riskReminders
                ? (app.riskHours.isEmpty ? 'On. Waiting to learn your pattern from logged cravings and slips.' : 'On. 10 minutes before ${_hoursText(context, app.riskHours)}')
                : 'Learns when your cravings hit and nudges you just before.',
            value: s.riskReminders,
            onChanged: (v) async {
              if (v) {
                final ok = await Notifier.requestPermission();
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notifications are off for this app. Enable them in system settings.')));
                  return;
                }
              }
              app.updateSettings((x) => x.riskReminders = v);
              Notifier.sync(app, lib);
            },
          ),
        ]),
        SettingsNote(
          app.riskHours.isEmpty
              ? 'Log your cravings and slips (${RiskInsights.minEvents} or more) and the app works out your hardest hours, on this phone only.'
              : 'Learned from your own logs: ${app.cravings.length} cravings and ${app.slips.length} slips. Nothing leaves your phone.',
        ),
      ],
    );
  }

  static String _hoursText(BuildContext context, List<int> hours) =>
      hours.map((h) => TimeOfDay(hour: h, minute: 0).format(context)).join(', ');
}

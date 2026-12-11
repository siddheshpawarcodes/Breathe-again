import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../data/app_state.dart';
import '../../services/notifier.dart';
import '../../theme/app_theme.dart';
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
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../lock_screen.dart';
import 'settings_kit.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    return SettingsPage(
      title: 'Privacy & security',
      subtitle: 'Your journey is yours alone.',
      children: [
        SettingsGroup(children: [
          SettingsSwitch(
            title: 'PIN lock',
            subtitle: 'Locks the app when you leave it and hides the app-switcher preview.',
            value: s.lockOn,
            onChanged: (v) async {
              if (v) {
                final pin = await showCreatePin(context);
                if (pin != null) app.setPin(pin);
              } else {
                app.clearPin();
              }
            },
          ),
          if (s.lockOn)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              leading: const Icon(Icons.timer_outlined, color: BA.greenSoft),
              title: const Text('Lock after', style: TextStyle(fontWeight: FontWeight.w500)),
              trailing: DropdownButton<int>(
                value: s.lockAfterSeconds,
                dropdownColor: BA.slate,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Immediately')),
                  DropdownMenuItem(value: 30, child: Text('30 seconds')),
                  DropdownMenuItem(value: 120, child: Text('2 minutes')),
                  DropdownMenuItem(value: 600, child: Text('10 minutes')),
                ],
                onChanged: (v) => app.updateSettings((x) => x.lockAfterSeconds = v ?? 30),
              ),
            ),
        ]),
        const SectionTitle('How your data is kept'),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final line in const [
              (Icons.wifi_off_rounded, 'Works fully offline. The app asks for no internet permission.'),
              (Icons.person_off_rounded, 'No accounts, no analytics, no ads.'),
              (Icons.lock_rounded, 'Everything lives in this app\'s private storage on this phone.'),
              (Icons.cloud_off_rounded, 'Excluded from Android cloud backup.'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(line.$1, color: BA.greenSoft, size: 22),
                  const SizedBox(width: 14),
                  Expanded(child: Text(line.$2, style: Theme.of(context).textTheme.bodyMedium)),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

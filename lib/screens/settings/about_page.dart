import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.read<ContentLibrary>();
    final t = Theme.of(context).textTheme;
    return SettingsPage(
      title: 'About',
      children: [
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/icon/icon.png', width: 56, height: 56)),
              const SizedBox(width: 14),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Breath Again', style: t.titleLarge),
                Text('Version 1.0', style: t.bodySmall),
              ]),
            ]),
            const SizedBox(height: 16),
            Text('${lib.affirmations.length} affirmations · ${lib.scriptSentences.length} script lines', style: t.bodyMedium),
            const SizedBox(height: 10),
            Text('Your words live in content/affirmations.md and are bundled into the app.', style: t.bodySmall),
          ]),
        ),
        const SectionTitle('Voice'),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Text(
            'The calm voice is the open-source Piper "hfc_female" model (medium, en_US, trained on the Hi-Fi Captain corpus), '
            'running on your phone through sherpa-onnx. Nothing you hear is sent anywhere.',
            style: t.bodySmall?.copyWith(height: 1.5),
          ),
        ),
        const SectionTitle('Please note'),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.favorite_rounded, color: BA.crimsonSoft),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'This app supports your effort to quit but is not medical advice. If cravings or low mood feel unmanageable, talk to a doctor or a quitline.',
                style: t.bodySmall?.copyWith(height: 1.5),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

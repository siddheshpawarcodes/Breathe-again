import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

class AffirmationsPage extends StatefulWidget {
  const AffirmationsPage({super.key});

  @override
  State<AffirmationsPage> createState() => _AffirmationsPageState();
}

class _AffirmationsPageState extends State<AffirmationsPage> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final mine = app.settings.customAffirmations;
    return SettingsPage(
      title: 'My words',
      subtitle: 'Affirmations in your own voice. They join Core Reprogramming, Sleep and the daily affirmation.',
      children: [
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'I am free, calm and in control.'),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: BA.green),
              onPressed: () {
                app.addCustomAffirmation(_ctrl.text);
                _ctrl.clear();
                FocusScope.of(context).unfocus();
              },
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
        ),
        const SectionTitle('Your affirmations'),
        if (mine.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              const IconBadge(Icons.format_quote_rounded, color: BA.greenSoft),
              const SizedBox(width: 14),
              Expanded(child: Text('Nothing here yet. Write one sentence that sounds like you.', style: Theme.of(context).textTheme.bodyMedium)),
            ]),
          )
        else
          SettingsGroup(children: [
            for (var i = 0; i < mine.length; i++)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 18, right: 6, top: 2, bottom: 2),
                title: Text(mine[i], style: const TextStyle(height: 1.4)),
                trailing: IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white54), onPressed: () => app.removeCustomAffirmation(i)),
              ),
          ]),
      ],
    );
  }
}

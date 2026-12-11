import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../data/app_state.dart';
import '../../services/notifier.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

class DataPage extends StatelessWidget {
  const DataPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final lib = context.read<ContentLibrary>();
    return SettingsPage(
      title: 'Your data',
      subtitle: 'Back it up, bring it back, or erase it. Nothing is ever uploaded.',
      children: [
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.upload_rounded,
            title: 'Copy a backup',
            subtitle: 'Copies everything as text. Paste it somewhere safe.',
            onTap: () async {
              final ok = await confirm(context,
                  title: 'Copy backup to clipboard?',
                  message: 'The backup includes your private journal in plain text. Other apps can read the clipboard, so paste it somewhere safe right away, then clear the clipboard.',
                  yes: 'Copy');
              if (ok) {
                await Clipboard.setData(ClipboardData(text: app.exportJson()));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup copied.')));
              }
            },
          ),
          SettingsRow(icon: Icons.download_rounded, title: 'Restore from backup', subtitle: 'Paste a backup you copied earlier', onTap: () => _restore(context)),
        ]),
        const SectionTitle('Danger zone'),
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.delete_forever_rounded,
            title: 'Erase everything',
            subtitle: 'Deletes all data from this phone',
            danger: true,
            onTap: () async {
              final ok = await confirm(context, title: 'Erase everything?', message: 'Your quit clock, journal, tracker and settings will be permanently deleted from this phone. This cannot be undone.', yes: 'Erase', danger: true);
              if (ok) {
                await app.wipeEverything();
                await Notifier.sync(app, lib);
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
              }
            },
          ),
        ]),
      ],
    );
  }

  void _restore(BuildContext context) {
    final app = context.read<AppState>();
    final ctrl = TextEditingController();
    showGlassSheet<void>(
      context,
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Restore from backup', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text('This replaces what is on this phone.', style: Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height: 14),
        TextField(controller: ctrl, minLines: 5, maxLines: 8, decoration: const InputDecoration(hintText: 'Paste your backup here')),
        const SizedBox(height: 14),
        GlassButton(
          label: 'Restore',
          onPressed: () {
            final e = app.importJson(ctrl.text);
            if (e == null) {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup restored.')));
            } else {
              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e)));
            }
          },
        ),
      ]),
    );
  }
}

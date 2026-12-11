import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../data/app_state.dart';
import '../../services/contact.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

/// Quit aids, helplines and one person to call: the support that research
/// shows matters most.
class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _line;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppState>().profile;
    _name = TextEditingController(text: p?.supportName ?? '');
    _phone = TextEditingController(text: p?.supportPhone ?? '');
    _line = TextEditingController(text: p?.quitline ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _line.dispose();
    super.dispose();
  }

  void _save() {
    context.read<AppState>().updateProfile((p) {
      p.supportName = _name.text.trim();
      p.supportPhone = _phone.text.trim();
      p.quitline = _line.text.trim();
    });
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved on this phone.')));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hasPhone = _phone.text.trim().isNotEmpty;
    return SettingsPage(
      title: 'Support',
      subtitle: 'Quit aids and people make quitting far more likely to last.',
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const IconBadge(Icons.medical_services_rounded, color: BA.greenSoft),
              const SizedBox(width: 12),
              Expanded(child: Text('A quit aid can about double your chances', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 12),
            Text(
              'Studies keep finding that people who use a proven quit aid and get support are roughly twice as likely to stay smoke-free as people who go it alone. '
              'Options include nicotine replacement (a patch plus gum or lozenges works better than one alone), varenicline, cytisine where it is available, and bupropion.',
              style: t.bodyMedium?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 10),
            Text(
              'Which one suits you depends on your health and any medicines you take, so ask a doctor or pharmacist. This app cannot prescribe or advise on doses.',
              style: t.bodyMedium?.copyWith(height: 1.5, color: Colors.white70),
            ),
          ]),
        ),
        const SectionTitle('Someone to call in a craving'),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 10),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Phone number'),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: GlassButton(label: 'Call', icon: Icons.call_rounded, height: 46, filled: false, onPressed: hasPhone ? () => Contact.call(context, _phone.text) : null)),
              const SizedBox(width: 10),
              Expanded(
                child: GlassButton(
                  label: 'Message',
                  icon: Icons.sms_rounded,
                  height: 46,
                  filled: false,
                  onPressed: hasPhone ? () => Contact.message(context, _phone.text, body: "I'm having a craving. Can you talk with me for a few minutes?") : null,
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text('Stored only on this phone. The app never sends anything: the call or text is made by you.', style: t.bodySmall),
          ]),
        ),
        const SectionTitle('Free quitlines'),
        SettingsGroup(children: [
          for (final q in kQuitlines)
            SettingsRow(
              icon: Icons.phone_in_talk_rounded,
              title: '${q.$1}: ${q.$3}',
              subtitle: q.$2,
              trailing: const Icon(Icons.call_rounded, color: Colors.white54, size: 20),
              onTap: () => Contact.call(context, q.$3),
            ),
        ]),
        const SettingsNote('Numbers can change and may not cover your country. Check with your doctor or health service, and save yours below.'),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: _line,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'My own helpline number'),
            ),
            if (_line.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              GlassButton(label: 'Call my helpline', icon: Icons.call_rounded, height: 46, filled: false, onPressed: () => Contact.call(context, _line.text)),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        GlassButton(label: 'Save', icon: Icons.check_rounded, onPressed: _save),
        const SizedBox(height: 18),
        GlassCard(
          tint: BA.crimson,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.favorite_rounded, color: BA.crimsonSoft),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'If quitting leaves you feeling very low, anxious or unsafe, tell a doctor or a local crisis line right away. That is part of getting help, not a failure.',
                style: t.bodyMedium?.copyWith(height: 1.45),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

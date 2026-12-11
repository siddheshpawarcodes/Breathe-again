import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart' show kDefaultTriggers;
import '../../data/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import 'settings_kit.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _name, _cigs, _pack, _price, _cur, _reasons;
  late DateTime _quitAt;
  late final Set<String> _triggers;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppState>().profile!;
    _name = TextEditingController(text: p.name);
    _cigs = TextEditingController(text: '${p.cigsPerDay}');
    _pack = TextEditingController(text: '${p.packSize}');
    _price = TextEditingController(text: p.packPrice % 1 == 0 ? '${p.packPrice.toInt()}' : '${p.packPrice}');
    _cur = TextEditingController(text: p.currency);
    _reasons = TextEditingController(text: p.reasons.join('\n'));
    _quitAt = p.quitAt;
    _triggers = {...p.triggers};
  }

  @override
  void dispose() {
    for (final c in [_name, _cigs, _pack, _price, _cur, _reasons]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String label, TextEditingController c, {TextInputType? type, int lines = 1}) => TextField(
        controller: c,
        keyboardType: type,
        minLines: lines,
        maxLines: lines,
        decoration: InputDecoration(labelText: label),
      );

  Future<void> _pickQuit() async {
    final d = await showDatePicker(context: context, initialDate: _quitAt, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 60)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_quitAt));
    if (t == null || !mounted) return;
    setState(() => _quitAt = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  void _save() {
    final app = context.read<AppState>();
    app.updateProfile((x) {
      x.name = _name.text.trim();
      x.cigsPerDay = int.tryParse(_cigs.text) ?? x.cigsPerDay;
      x.packSize = (int.tryParse(_pack.text) ?? x.packSize) < 1 ? 1 : (int.tryParse(_pack.text) ?? x.packSize);
      x.packPrice = double.tryParse(_price.text.replaceAll(',', '.')) ?? x.packPrice;
      x.currency = _cur.text.trim().isEmpty ? x.currency : _cur.text.trim();
      x.reasons = _reasons.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      x.triggers = _triggers.toList();
      if (_quitAt != x.quitAt) {
        x.quitAt = _quitAt;
        if (_quitAt.isBefore(x.firstQuitAt) || app.slips.isEmpty) x.firstQuitAt = _quitAt;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved.')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Profile & quit date',
      subtitle: 'These numbers power your savings and health progress.',
      children: [
        GlassCard(
          padding: const EdgeInsets.all(16),
          onTap: _pickQuit,
          child: Row(children: [
            const IconBadge(Icons.event_rounded, color: BA.greenSoft),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Last cigarette / quit moment', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(DateFormat('d MMM yyyy, HH:mm').format(_quitAt), style: const TextStyle(color: BA.greenSoft, fontWeight: FontWeight.w700, fontSize: 17)),
              ]),
            ),
            const Icon(Icons.edit_rounded, color: Colors.white38, size: 20),
          ]),
        ),
        const SectionTitle('About you'),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            _field('Name (optional)', _name),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _field('Cigarettes / day', _cigs, type: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _field('Pack size', _pack, type: TextInputType.number)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(flex: 2, child: _field('Price per pack', _price, type: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 10),
              Expanded(child: _field('Currency', _cur)),
            ]),
          ]),
        ),
        const SectionTitle('My reasons'),
        GlassCard(padding: const EdgeInsets.all(16), child: _field('One reason per line', _reasons, lines: 4)),
        const SectionTitle('Triggers I know about'),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in kDefaultTriggers) GlassChip(label: t, selected: _triggers.contains(t), onTap: () => setState(() => _triggers.contains(t) ? _triggers.remove(t) : _triggers.add(t))),
          ]),
        ),
        const SizedBox(height: 22),
        GlassButton(label: 'Save', icon: Icons.check_rounded, onPressed: _save),
      ],
    );
  }
}

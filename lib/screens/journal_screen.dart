import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';

const List<String> kJournalTags = ['Craving', 'Win', 'Stress', 'Gratitude', 'Slip', 'Health', 'Dream', 'Idea'];

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _search = TextEditingController();
  String _q = '';
  String? _tag;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final all = [...app.journal]..sort((a, b) => b.created.compareTo(a.created));
    final q = _q.trim().toLowerCase();
    final list = all.where((e) {
      if (_tag != null && !e.tags.contains(_tag)) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) || e.body.toLowerCase().contains(q) || e.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
    final prompt = kJournalPrompts[DateTime.now().difference(DateTime(2024)).inDays % kJournalPrompts.length];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
            child: Row(children: [
              Expanded(child: Text('Journal', style: Theme.of(context).textTheme.headlineMedium)),
              GlassButton(label: 'New', icon: Icons.edit_rounded, expand: false, height: 44, onPressed: () => _open(context, app.newJournalEntry(), isNew: true)),
            ]),
          ),
        ),
        GlassCard(
          padding: const EdgeInsets.all(18),
          onTap: () {
            final e = app.newJournalEntry()..body = '$prompt\n\n';
            _open(context, e, isNew: true);
          },
          child: Row(children: [
            const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFE8B84A)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("TODAY'S PROMPT", style: TextStyle(fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.6))),
                const SizedBox(height: 6),
                Text(prompt, style: Theme.of(context).textTheme.bodyLarge),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _q = v),
          decoration: InputDecoration(
            hintText: 'Search your journal',
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54),
            suffixIcon: _q.isEmpty ? null : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() { _search.clear(); _q = ''; })),
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final t in kJournalTags)
              Padding(padding: const EdgeInsets.only(right: 8), child: GlassChip(label: t, selected: _tag == t, onTap: () => setState(() => _tag = _tag == t ? null : t))),
          ]),
        ),
        const SizedBox(height: 14),
        if (list.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(26),
            child: Column(children: [
              const Icon(Icons.menu_book_rounded, size: 40, color: Colors.white54),
              const SizedBox(height: 12),
              Text(all.isEmpty ? 'Your private journal' : 'Nothing matches', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(all.isEmpty ? 'Write what you feel when cravings hit, what worked, and what you are proud of. It never leaves this phone.' : 'Try a different word or tag.',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ]),
          ),
        for (final e in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              onTap: () => _open(context, e, isNew: false),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kMoods[e.mood - 1], style: const TextStyle(fontSize: 30)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.title.isEmpty ? _firstLine(e.body) : e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(DateFormat('EEE d MMM · HH:mm').format(e.created), style: Theme.of(context).textTheme.bodySmall),
                    if (e.body.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(e.body.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
                    ],
                    if (e.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        for (final t in e.tags)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: BA.green.withValues(alpha: 0.25)),
                            child: Text(t, style: const TextStyle(fontSize: 11)),
                          ),
                      ]),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
      ],
    );
  }

  String _firstLine(String b) {
    final t = b.trim();
    if (t.isEmpty) return 'Untitled';
    return t.split('\n').first;
  }

  void _open(BuildContext context, JournalEntry e, {required bool isNew}) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => JournalEditor(entry: e, isNew: isNew)));
  }
}

class JournalEditor extends StatefulWidget {
  final JournalEntry entry;
  final bool isNew;
  const JournalEditor({super.key, required this.entry, required this.isNew});

  @override
  State<JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<JournalEditor> {
  late final TextEditingController _title = TextEditingController(text: widget.entry.title);
  late final TextEditingController _body = TextEditingController(text: widget.entry.body);
  late int _mood = widget.entry.mood;
  late final Set<String> _tags = {...widget.entry.tags};
  bool _deleted = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    if (_deleted) return;
    final empty = _title.text.trim().isEmpty && _body.text.trim().isEmpty;
    final app = context.read<AppState>();
    if (empty) return; // never store a blank entry; an existing one is left untouched
    final e = widget.entry
      ..title = _title.text.trim()
      ..body = _body.text
      ..mood = _mood
      ..tags = _tags.toList();
    app.upsertJournal(e);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(DateFormat('EEE d MMM · HH:mm').format(widget.entry.created), style: const TextStyle(fontSize: 15)),
            actions: [
              if (!widget.isNew)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    final app = context.read<AppState>();
                    if (await confirm(context, title: 'Delete this entry?', message: 'This cannot be undone.', yes: 'Delete', danger: true)) {
                      _deleted = true;
                      app.deleteJournal(widget.entry.id);
                      nav.pop();
                    }
                  },
                ),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done', style: TextStyle(color: BA.greenSoft, fontWeight: FontWeight.w700, fontSize: 16))),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
            children: [
              GlassCard(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('How are you feeling?', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                MoodPicker(value: _mood, onChanged: (m) => setState(() => _mood = m)),
              ])),
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false),
                ),
              ),
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: TextField(
                  controller: _body,
                  minLines: 10,
                  maxLines: null,
                  autofocus: widget.isNew && widget.entry.body.isEmpty,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 16.5, height: 1.5),
                  decoration: const InputDecoration(hintText: 'Write freely. This stays on your phone.', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in kJournalTags)
                  GlassChip(label: t, selected: _tags.contains(t), onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t))),
              ]),
              const SizedBox(height: 18),
              Text('NEED A PROMPT?', style: TextStyle(fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.6))),
              const SizedBox(height: 8),
              for (final p in kJournalPrompts.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () {
                      final t = _body.text;
                      _body.text = t.isEmpty ? '$p\n\n' : '$t\n\n$p\n\n';
                      _body.selection = TextSelection.collapsed(offset: _body.text.length);
                    },
                    child: Row(children: [const Icon(Icons.add_rounded, size: 18, color: BA.greenSoft), const SizedBox(width: 10), Expanded(child: Text(p, style: Theme.of(context).textTheme.bodyMedium))]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

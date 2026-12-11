import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Parses `content/affirmations.md` (bundled as an asset). Editing that file is
/// the way to change the user's own words in the app.
class ContentLibrary {
  final List<String> affirmations;
  final List<String> scriptParagraphs;
  final List<String> scriptSentences;

  const ContentLibrary({required this.affirmations, required this.scriptParagraphs, required this.scriptSentences});

  static Future<ContentLibrary> load() async {
    try {
      return parse(await rootBundle.loadString('content/affirmations.md'));
    } catch (_) {
      return const ContentLibrary(
        affirmations: ['The urge is temporary. Freedom is permanent.'],
        scriptParagraphs: [],
        scriptSentences: [],
      );
    }
  }

  static ContentLibrary parse(String md) {
    final aff = <String>[];
    final paragraphs = <String>[];
    var section = '';
    final buf = StringBuffer();
    void flush() {
      final t = buf.toString().trim();
      if (t.isNotEmpty) paragraphs.add(t);
      buf.clear();
    }

    final numbered = RegExp(r'^\s*\d+\.\s+(.*\S)\s*$');
    for (final raw in md.split('\n')) {
      final line = raw.trimRight();
      if (line.startsWith('## ')) {
        if (section.contains('script')) flush();
        section = line.substring(3).trim().toLowerCase();
        continue;
      }
      if (line.startsWith('#') || line.startsWith('>')) continue;
      if (section == 'affirmations') {
        final m = numbered.firstMatch(line);
        if (m != null) aff.add(m.group(1)!.trim());
      } else if (section.contains('deceptions script')) {
        if (line.trim().isEmpty) {
          flush();
        } else {
          if (buf.isNotEmpty) buf.write(' ');
          buf.write(line.trim());
        }
      }
    }
    if (section.contains('script')) flush();

    final sentences = <String>[];
    final split = RegExp(r'(?<=[.!?])\s+');
    for (final p in paragraphs) {
      sentences.addAll(p.split(split).map((s) => s.trim()).where((s) => s.isNotEmpty));
    }
    return ContentLibrary(affirmations: aff, scriptParagraphs: paragraphs, scriptSentences: sentences);
  }

  /// Affirmation of the day: stable for a calendar day, changes tomorrow.
  String affirmationOfDay([DateTime? now, int shift = 0, List<String> extra = const []]) {
    final all = [...affirmations, ...extra];
    if (all.isEmpty) return '';
    final d = now ?? DateTime.now();
    final seed = d.year * 1000 + d.month * 40 + d.day;
    return all[(seed + shift) % all.length];
  }

  /// First affirmation containing each needle (case-insensitive), skipping misses.
  List<String> pick(List<String> needles) {
    final out = <String>[];
    for (final n in needles) {
      final i = affirmations.indexWhere((a) => a.toLowerCase().contains(n.toLowerCase()));
      if (i >= 0 && !out.contains(affirmations[i])) out.add(affirmations[i]);
    }
    return out;
  }
}

class SpokenLine {
  final String text;
  final int pauseMs;
  const SpokenLine(this.text, this.pauseMs);
}

class SessionDef {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<SpokenLine> Function(ContentLibrary lib, List<String> custom) build;
  final int repeat;
  final bool voice;
  final double rateFactor; // multiplies the user's voice rate
  final double voiceVolumeFactor;
  final String ambientId;
  final bool breathing;
  final bool rescue; // craving-rescue mode: countdown + logging
  final bool dimByDefault;
  final int? autoStopMinutes;
  final bool shuffle;

  const SessionDef({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.build,
    this.repeat = 1,
    this.voice = true,
    this.rateFactor = 1.0,
    this.voiceVolumeFactor = 1.0,
    this.ambientId = 'pad',
    this.breathing = false,
    this.rescue = false,
    this.dimByDefault = false,
    this.autoStopMinutes,
    this.shuffle = false,
  });

  /// Rough length in minutes (speech ≈ 2.2 words/sec at rate factor 1).
  int estimateMinutes(ContentLibrary lib, List<String> custom, {double rate = 0.4}) {
    if (autoStopMinutes != null) return autoStopMinutes!;
    final lines = build(lib, custom);
    final wps = 2.3 * (rate / 0.4) * rateFactor;
    var secs = 0.0;
    for (final l in lines) {
      secs += voice ? l.text.split(' ').length / wps : 3;
      secs += l.pauseMs / 1000;
    }
    return max(1, (secs * repeat / 60).round());
  }
}

final List<SessionDef> kSessions = [
  SessionDef(
    id: 'rescue',
    title: 'Craving Rescue',
    subtitle: 'A guided 5-minute reset for the moment an urge hits',
    icon: Icons.self_improvement_rounded,
    color: BA.crimson,
    ambientId: 'ocean',
    breathing: true,
    rescue: true,
    repeat: 2,
    rateFactor: 0.95,
    build: (lib, custom) => [
      const SpokenLine('Pause. Breathe in slowly... and let it go. This craving will peak, and it will pass.', 6000),
      ...lib
          .pick([
            'craving is not pleasure',
            'urge is temporary',
            'do not actually want a cigarette',
            'lying to my brain',
            'survived every craving',
            'cravings peak and fade',
            'stronger than a chemical craving',
            'one puff is never',
            'healing signal',
            'choose patience',
            'whether I smoke or not',
          ])
          .map((a) => SpokenLine(a, 7500)),
      const SpokenLine('You are still here. You are still free.', 5000),
    ],
  ),
  SessionDef(
    id: 'core',
    title: 'Core Reprogramming',
    subtitle: 'Every affirmation, in order. Daily subconscious training',
    icon: Icons.psychology_alt_rounded,
    color: BA.green,
    ambientId: 'pad',
    build: (lib, custom) => [
      const SpokenLine('Settle in. Let your shoulders drop. Let your breathing slow down.', 6000),
      ...lib.affirmations.map((a) => SpokenLine(a, 6000)),
      ...custom.map((a) => SpokenLine(a, 6000)),
      const SpokenLine('Breathe in freedom. Breathe out the old belief.', 5000),
    ],
  ),
  SessionDef(
    id: 'deceptions',
    title: 'Smoking Deceptions',
    subtitle: 'The long-form script that dismantles the myth. Three passes',
    icon: Icons.visibility_rounded,
    color: const Color(0xFF2F7FBF),
    ambientId: 'rain',
    repeat: 3,
    rateFactor: 0.95,
    build: (lib, custom) => lib.scriptSentences.map((s) => SpokenLine(s, 3800)).toList(),
  ),
  SessionDef(
    id: 'morning',
    title: 'Morning Intention',
    subtitle: 'Start the day as a free person. A short, bright intention',
    icon: Icons.wb_sunny_rounded,
    color: const Color(0xFFE8B84A),
    ambientId: 'wind',
    build: (lib, custom) => [
      const SpokenLine('Good morning. Take one deep breath. Today, I stay free.', 5000),
      ...lib
          .pick([
            'brain is healing',
            'every smoke-free hour',
            'lungs want air',
            'reclaiming control',
            'choose freedom over',
            'becoming free',
            'deserve a life',
            'no longer a smoker',
          ])
          .map((a) => SpokenLine(a, 6000)),
      ...custom.take(5).map((a) => SpokenLine(a, 6000)),
      const SpokenLine('I carry this calm with me all day.', 4000),
    ],
  ),
  SessionDef(
    id: 'sleep',
    title: 'Sleep Programming',
    subtitle: 'Slow, soft, shuffled. Fades out on its own after 30 minutes',
    icon: Icons.nightlight_round,
    color: const Color(0xFF5B6CCB),
    ambientId: 'theta',
    rateFactor: 0.8,
    voiceVolumeFactor: 0.6,
    dimByDefault: true,
    autoStopMinutes: 30,
    repeat: 4,
    shuffle: true,
    build: (lib, custom) => [
      const SpokenLine('Let your body get heavy. Nothing to do now. Just listen, and drift.', 12000),
      ...[...lib.affirmations, ...custom].map((a) => SpokenLine(a, 13000)),
    ],
  ),
  SessionDef(
    id: 'mine',
    title: 'My Words',
    subtitle: 'Your own affirmations (add them in Settings), shuffled',
    icon: Icons.edit_note_rounded,
    color: BA.greenSoft,
    ambientId: 'pad',
    shuffle: true,
    build: (lib, custom) => [...(custom.isEmpty ? lib.affirmations : custom)].map((a) => SpokenLine(a, 6500)).toList(),
  ),
  SessionDef(
    id: 'focus',
    title: 'Silent Focus',
    subtitle: 'No voice. Just calm visuals, soft sound and your breath',
    icon: Icons.spa_rounded,
    color: const Color(0xFF3FC9D0),
    ambientId: 'ocean',
    voice: false,
    breathing: true,
    autoStopMinutes: 10,
    repeat: 30,
    build: (lib, custom) => const [
      SpokenLine('Breathe in slowly', 5000),
      SpokenLine('And out', 6000),
      SpokenLine('Let thoughts pass like clouds', 14000),
      SpokenLine('Feel your feet, your hands, your breath', 14000),
      SpokenLine('Nothing to chase. Nothing to fix.', 14000),
    ],
  ),
];

class Milestone {
  final double hours;
  final String label;
  final String text;
  const Milestone(this.hours, this.label, this.text);
}

/// General public-health timeline (estimates; individual results vary).
const List<Milestone> kMilestones = [
  Milestone(0.33, '20 minutes', 'Heart rate and blood pressure begin to drop.'),
  Milestone(8, '8 hours', 'Carbon monoxide in your blood falls and oxygen rises toward normal.'),
  Milestone(24, '24 hours', 'Carbon monoxide is cleared from your body.'),
  Milestone(48, '48 hours', 'Nerve endings begin to regrow. Taste and smell sharpen.'),
  Milestone(72, '3 days', 'Nicotine has largely left your body. Breathing feels easier. Cravings often peak around now, then fade.'),
  Milestone(14 * 24, '2 weeks', 'Circulation improves and exercise feels easier.'),
  Milestone(30 * 24, '1 month', 'Coughing and shortness of breath begin to ease as the lungs heal.'),
  Milestone(90 * 24, '3 months', 'Lung function can improve by up to about 30%.'),
  Milestone(270 * 24, '9 months', 'Lungs clear mucus more easily; fewer chest infections.'),
  Milestone(365 * 24, '1 year', 'Risk of coronary heart disease falls to about half that of a smoker.'),
  Milestone(5 * 365 * 24, '5 years', 'Stroke risk drops substantially.'),
  Milestone(10 * 365 * 24, '10 years', 'Risk of dying from lung cancer is about half that of a smoker.'),
  Milestone(15 * 365 * 24, '15 years', 'Risk of heart disease is close to that of someone who never smoked.'),
];

const List<String> kDefaultTriggers = [
  'Stress',
  'After meals',
  'Tea / coffee',
  'Alcohol',
  'Social / friends',
  'Boredom',
  'Driving',
  'Work break',
  'Anger',
  'Phone call',
  'Loneliness',
  'Waking up',
  'Before sleep',
];

const List<String> kJournalPrompts = [
  'What was the strongest urge today, and what did I do instead?',
  'What am I proud of myself for this week?',
  'What did I notice about my breathing, energy or sleep today?',
  'Which situation is hardest right now? What is my plan for it?',
  'What would I tell a friend who is going through this exact craving?',
  'What am I able to do now that smoking used to get in the way of?',
  'How much calmer is this moment than the craving made it seem?',
  'Write a letter to the cigarette: why we are done.',
];

const List<String> kRescueTips = [
  'Delay. Give it five minutes. It will peak and fade.',
  'Drink a full glass of cold water, slowly.',
  'Breathe: in for 4, out for 6. Longer out-breaths calm the body.',
  'Move: walk, stretch, climb a flight of stairs.',
  'Change the room. Wash your face or hands.',
  'Chew something: gum, fennel seeds, a carrot stick.',
  'Name it out loud: "This is withdrawal, not a need."',
];


/// Practical "when this happens, I will..." ideas per trigger. The user picks
/// one (or writes their own) in My quit plan.
const Map<String, List<String>> kTriggerIdeas = {
  'Stress': ['Take 10 slow breaths: in for 4, out for 6', 'Step outside and walk for 5 minutes', 'Stretch my neck and shoulders, then drink water'],
  'After meals': ['Brush my teeth right after eating', 'Get up and wash the dishes or take a short walk', 'Chew gum or fennel seeds'],
  'Tea / coffee': ['Switch to a different drink for now', 'Sit somewhere new and hold the cup in my other hand', 'Drink it while walking'],
  'Alcohol': ['Stick to soft drinks for the first weeks', "Tell my friends I'm not smoking tonight", 'Step away from the group when the urge hits'],
  'Social / friends': ["Tell my friends I've quit so nobody offers", 'Stand away from the smokers', 'Keep a drink in my hand'],
  'Boredom': ['Keep a 5-minute task ready (tidy a drawer, a puzzle)', 'Message a friend', 'Play a short game'],
  'Driving': ['Keep gum or a straw in the car', 'Put on a podcast or music I love', 'Clean the car so it no longer smells of smoke'],
  'Work break': ['Take my break with non-smokers', 'Walk a lap or climb the stairs', 'Drink water or tea'],
  'Anger': ['Count to 10 and breathe out slowly', 'Walk it off before I decide anything', 'Write down what I feel first'],
  'Phone call': ['Keep my hands busy (doodle, squeeze a ball)', 'Walk while I talk'],
  'Loneliness': ['Message someone I trust', 'Play a calming session', 'Step outside for some air'],
  'Waking up': ['Drink a full glass of water first', 'Stretch for 2 minutes', 'Brush my teeth before anything else'],
  'Before sleep': ['Play the Sleep session', 'Write in my journal', 'Brush my teeth and keep water by the bed'],
};

const List<String> kGenericIdeas = [
  'Delay 10 minutes and breathe slowly',
  'Drink a glass of cold water',
  'Walk for 5 minutes',
  'Message someone I trust',
];

/// Quick things to do in the middle of a craving (shown one at a time).
const List<String> kDistractions = [
  'Drink a full glass of cold water, slowly.',
  'Walk for 3 minutes, even just around the room.',
  'Do 10 slow squats or wall push-ups.',
  'Wash your face and hands with cold water.',
  'Chew gum, fennel seeds or a carrot stick.',
  'Text or call someone you trust.',
  'Tidy one small thing: a drawer, your desk.',
  'Name 5 things you can see, 4 you can touch, 3 you can hear.',
  'Hold an ice cube until it melts.',
  'Brush your teeth.',
];

/// Well-known national quitlines. Numbers can change: the Support page tells
/// the user to double-check and lets them save their own.
const List<(String country, String name, String number)> kQuitlines = [
  ('India', 'National Tobacco Quitline', '1800-11-2356'),
  ('United Kingdom', 'NHS Smokefree helpline', '0300 123 1044'),
  ('United States', '1-800-QUIT-NOW', '1-800-784-8669'),
];

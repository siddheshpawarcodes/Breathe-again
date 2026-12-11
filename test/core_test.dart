import 'dart:io';

import 'package:breath_again/content/content.dart';
import 'package:breath_again/data/app_state.dart';
import 'package:breath_again/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('affirmations.md parsing', () {
    final lib = ContentLibrary.parse(File('content/affirmations.md').readAsStringSync());

    test('keeps every affirmation verbatim and in order', () {
      expect(lib.affirmations.length, 36);
      expect(lib.affirmations.first, 'I do not enjoy the taste of smoking.');
      expect(lib.affirmations.last, 'I am no longer a smoker. I am healing from addiction.');
      expect(lib.affirmations[6], 'The urge is temporary. Freedom is permanent.');
    });

    test('parses the long script into paragraphs and sentences', () {
      expect(lib.scriptParagraphs.length, 1);
      expect(lib.scriptSentences.length, greaterThan(20));
      expect(lib.scriptSentences.first, startsWith('Smoking is nothing but Nicotine Addiction'));
      expect(lib.scriptSentences.last, 'I will be free from this slavery.');
    });

    test('every session builds non-empty content', () {
      for (final s in kSessions) {
        expect(s.build(lib, const []).isNotEmpty, true, reason: s.id);
        expect(s.estimateMinutes(lib, const []), greaterThan(0), reason: s.id);
      }
    });

    test('pick finds affirmations by phrase', () {
      expect(lib.pick(['urge is temporary', 'does-not-exist']).length, 1);
    });

    test('affirmation of the day is stable within a day', () {
      final d = DateTime(2026, 1, 5);
      expect(lib.affirmationOfDay(d), lib.affirmationOfDay(d));
      expect(lib.affirmationOfDay(d, 1), isNot(lib.affirmationOfDay(d)));
    });
  });

  group('AppState maths', () {
    AppState build({int days = 10}) {
      final a = AppState();
      final start = DateTime.now().subtract(Duration(days: days));
      a.profile = Profile(quitAt: start, cigsPerDay: 20, packSize: 20, packPrice: 10, currency: r'$');
      return a;
    }

    test('cigarettes, money and life regained', () {
      final a = build();
      expect(a.cigarettesAvoided.round(), 200);
      expect(a.moneySaved.round(), 100);
      expect(a.lifeRegained.inMinutes, 2200);
    });

    test('a slip restarts the clock but keeps the best streak', () {
      final a = build();
      a.logSlip(count: 2, resetClock: true);
      expect(a.elapsed.inMinutes, lessThan(2));
      expect(a.bestStreak.inDays, 10);
      expect(a.cigarettesAvoided.round(), 198);
      expect(a.dayStatus(DateTime.now()), 2);
    });

    test('slip without reset keeps the clock', () {
      final a = build();
      a.logSlip(resetClock: false);
      expect(a.elapsed.inDays, 10);
    });

    test('PIN is hashed and verifies', () {
      final a = build();
      a.setPin('4821');
      expect(a.settings.pinHash, isNot('4821'));
      expect(a.verifyPin('4821'), true);
      expect(a.verifyPin('0000'), false);
    });

    test('export/import round trip excludes the PIN', () {
      final a = build();
      a.setPin('4821');
      a.logCraving(intensity: 7, trigger: 'Stress');
      final json = a.exportJson();
      expect(json.contains('pinHash": null'), true);
      final b = AppState();
      expect(b.importJson(json), isNull);
      expect(b.cravings.length, 1);
      expect(b.importJson('{"nope":1}'), isNotNull);
    });
  });
}

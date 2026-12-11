import 'dart:async';

/// One breath of speech: the words, how long to rest after it, and how much
/// to slow it down. Reading a line phrase by phrase, with real silences
/// between, is what makes a synthetic voice sound unhurried and human.
class Phrase {
  final String text;
  final int pauseMs;
  final double paceFactor; // 1.0 = normal; below 1 = slower, softer
  const Phrase(this.text, this.pauseMs, this.paceFactor);

  @override
  String toString() => 'Phrase("$text", $pauseMs ms, x$paceFactor)';
}

class Phrasing {
  /// Rests, in milliseconds, by punctuation.
  static const _full = 750; // . and !
  static const _question = 800;
  static const _ellipsis = 1100; // ...
  static const _colon = 450; // : ; and dashes
  static const _comma = 300;

  /// Splits [text] into phrases with a pause after each (none after the last,
  /// the caller adds the gap between lines).
  static List<Phrase> split(String text) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').replaceAll('…', '...').trim();
    if (clean.isEmpty) return const [];

    // Cut after sentence punctuation / ellipsis / colon / dash, keeping it.
    final parts = <String>[];
    final re = RegExp(r'[^.!?:;—–]+(?:\.\.\.|[.!?:;—–])+|[^.!?:;—–]+$');
    for (final m in re.allMatches(clean)) {
      final t = m.group(0)!.trim();
      if (t.isNotEmpty) parts.add(t);
    }
    if (parts.isEmpty) parts.add(clean);

    // Very long sentences: also rest at a comma near the middle.
    final expanded = <String>[];
    for (final p in parts) {
      if (p.length > 90 && p.contains(',')) {
        final mid = p.length ~/ 2;
        var best = -1;
        for (var i = 0; i < p.length; i++) {
          if (p[i] == ',' && (best == -1 || (i - mid).abs() < (best - mid).abs())) best = i;
        }
        if (best > 20 && best < p.length - 20) {
          expanded.add(p.substring(0, best + 1).trim());
          expanded.add(p.substring(best + 1).trim());
          continue;
        }
      }
      expanded.add(p);
    }

    final out = <Phrase>[];
    for (var i = 0; i < expanded.length; i++) {
      final t = expanded[i];
      final words = t.split(' ').length;
      var pause = _comma;
      var pace = 1.0;
      if (t.endsWith('...')) {
        pause = _ellipsis;
        pace = 0.86;
      } else if (t.endsWith('?')) {
        pause = _question;
        pace = 0.94;
      } else if (t.endsWith('.') || t.endsWith('!')) {
        pause = _full;
        pace = 0.92; // let a sentence settle as it lands
      } else if (t.endsWith(':') || t.endsWith(';') || t.endsWith('—') || t.endsWith('–')) {
        pause = _colon;
      }
      // Short, simple statements ("I am free.") are read slowly, with weight.
      if (words <= 4 && pace > 0.88) pace = 0.88;
      // A person never says two phrases at exactly the same speed or rests
      // for exactly the same time. Tiny, repeatable variations (same text →
      // same result) remove the metronome feel.
      final h = _h(t);
      pace *= 0.97 + (h % 7) * 0.01; // 0.97 .. 1.03
      pause = (pause * (0.88 + ((h ~/ 7) % 5) * 0.06)).round(); // 0.88 .. 1.12
      final isLast = i == expanded.length - 1;
      out.add(Phrase(t, isLast ? 0 : pause, pace));
    }
    return out;
  }

  static int _h(String t) {
    var h = 7;
    for (final c in t.codeUnits) {
      h = (h * 31 + c) & 0x3fffffff;
    }
    return h;
  }

  /// Waits [ms], waking early (in 80 ms steps) if [cancelled] turns true.
  static Future<void> rest(int ms, bool Function() cancelled) async {
    var left = ms;
    while (left > 0 && !cancelled()) {
      final step = left < 80 ? left : 80;
      await Future<void>.delayed(Duration(milliseconds: step));
      left -= step;
    }
  }
}

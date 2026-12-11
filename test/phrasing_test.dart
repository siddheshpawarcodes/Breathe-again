import 'package:breath_again/audio/phrasing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('splits at ellipsis and full stops with longer rests, none after the last', () {
    final p = Phrasing.split('Breathe in slowly... and let it go. I am calm, free and in control.');
    expect(p.map((e) => e.text).toList(), ['Breathe in slowly...', 'and let it go.', 'I am calm, free and in control.']);
    expect(p[0].pauseMs, greaterThan(p[1].pauseMs)); // ellipsis rests longest
    expect(p[1].pauseMs, greaterThan(300));
    expect(p.last.pauseMs, 0);
  });

  test('short statements are read slower, single sentence stays whole', () {
    final p = Phrasing.split('I am free.');
    expect(p.length, 1);
    expect(p.first.paceFactor, lessThan(0.9));
  });

  test('empty and messy whitespace are safe', () {
    expect(Phrasing.split('   '), isEmpty);
    expect(Phrasing.split('Line one.\n\n  Line two').length, 2);
  });

  test('very long sentence gets a comma rest near the middle', () {
    final p = Phrasing.split('Every single day I feel lighter and stronger than before, and my lungs are healing quietly while I rest and breathe deeply.');
    expect(p.length, 2);
  });
}

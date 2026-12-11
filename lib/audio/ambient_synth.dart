import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

class AmbientSound {
  final String id;
  final String name;
  final String blurb;
  final IconData icon;
  const AmbientSound(this.id, this.name, this.blurb, this.icon);
}

const List<AmbientSound> kAmbients = [
  AmbientSound('none', 'Silence', 'Voice only', Icons.volume_off_rounded),
  AmbientSound('pad', 'Calm Pad', 'Warm, slow-breathing tones', Icons.graphic_eq_rounded),
  AmbientSound('ocean', 'Ocean Waves', 'Slow tide rolling in and out', Icons.waves_rounded),
  AmbientSound('rain', 'Soft Rain', 'Steady rain with a low rumble', Icons.grain_rounded),
  AmbientSound('wind', 'Gentle Wind', 'Breeze moving through open air', Icons.air_rounded),
  AmbientSound('theta', 'Deep Drift', 'Pad + soft binaural tone (headphones)', Icons.headphones_rounded),
];

/// Procedural, 100% offline ambient sound. Each sound is synthesised once on the
/// device (in a background isolate), cached as a seamless-loop WAV, and played
/// with just_audio. No audio files are bundled and nothing is downloaded.
class AmbientSynth {
  static const _version = 3;
  static const loopSeconds = 48;

  static final Map<String, Future<String?>> _inflight = {};

  static Future<String?> ensure(String id) {
    if (id == 'none') return Future.value(null);
    return _inflight.putIfAbsent(id, () => _ensure(id));
  }

  static Future<String?> _ensure(String id) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final folder = Directory('${dir.path}/ambient');
      if (!await folder.exists()) await folder.create(recursive: true);
      final file = File('${folder.path}/${id}_v$_version.wav');
      if (await file.exists() && await file.length() > 100000) return file.path;
      final bytes = await compute(_render, id);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
      return file.path;
    } catch (e) {
      debugPrint('Ambient synth failed for $id: $e');
      _inflight.remove(id);
      return null;
    }
  }

  /// Pre-build every sound quietly in the background (one after another).
  static Future<void> warmUp() async {
    for (final a in kAmbients) {
      if (a.id == 'none') continue;
      await ensure(a.id);
    }
  }
}

// ---------------------------------------------------------------------------
// DSP (runs inside an isolate)
// ---------------------------------------------------------------------------

const double _twoPi = 2 * pi;

class _Stereo {
  final Float64List l;
  final Float64List r;
  _Stereo(this.l, this.r);
}

Uint8List _render(String id) {
  const loop = AmbientSynth.loopSeconds;
  switch (id) {
    case 'pad':
      return _wav(_pad(11025, loop, level: 1.0), 11025);
    case 'ocean':
      return _wav(_ocean(22050, loop), 22050);
    case 'rain':
      return _wav(_rain(22050, loop), 22050);
    case 'wind':
      return _wav(_wind(11025, loop), 11025);
    case 'theta':
      return _wav(_theta(11025, loop), 11025);
  }
  return _wav(_pad(11025, loop, level: 1.0), 11025);
}

/// Frequency snapped so it completes a whole number of cycles per loop => seamless.
double _q(double f, int loop) => (f * loop).round() / loop;

double _lfo(double t, int loop, int cycles, double phase) => 0.5 + 0.5 * sin(_twoPi * cycles * t / loop + phase);

/// Crossfade the tail of [x] (length n+f) into its head so playback loops without a click.
Float64List _loopify(Float64List x, int n) {
  final f = x.length - n;
  final out = Float64List(n);
  for (var i = n - 1; i >= f; i--) {
    out[i] = x[i];
  }
  for (var i = 0; i < f; i++) {
    final t = i / f;
    // equal-power
    out[i] = x[i] * sin(t * pi / 2) + x[n + i] * cos(t * pi / 2);
  }
  return out;
}

void _normalise(_Stereo s, double peak) {
  var m = 1e-9;
  for (var i = 0; i < s.l.length; i++) {
    m = max(m, max(s.l[i].abs(), s.r[i].abs()));
  }
  final g = peak / m;
  for (var i = 0; i < s.l.length; i++) {
    s.l[i] *= g;
    s.r[i] *= g;
  }
}

_Stereo _pad(int sr, int loop, {double level = 1.0}) {
  final n = sr * loop;
  final l = Float64List(n);
  final r = Float64List(n);
  // A major add9 voicing; each voice gets 2 gently detuned sines, its own slow swell, and a pan.
  final voices = <List<double>>[
    // freq, amp, lfoCycles, phase, pan(-1..1)
    [110.0, 0.55, 1, 0.0, 0.0],
    [164.81, 0.42, 2, 1.3, -0.4],
    [220.0, 0.40, 3, 2.1, 0.4],
    [277.18, 0.30, 2, 0.7, -0.6],
    [329.63, 0.26, 4, 3.4, 0.6],
    [493.88, 0.12, 3, 4.2, 0.0],
  ];
  final detune = 1.0 / loop * 6; // ~0.125 Hz beating
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    var sl = 0.0, sr_ = 0.0;
    for (final v in voices) {
      final f = _q(v[0], loop);
      final amp = v[1] * (0.35 + 0.65 * _lfo(t, loop, v[2].toInt(), v[3]));
      final s = (sin(_twoPi * f * t) + sin(_twoPi * (f + detune) * t) * 0.8) * amp;
      final pan = v[4];
      sl += s * (0.5 - pan * 0.35);
      sr_ += s * (0.5 + pan * 0.35);
    }
    // deep sub for warmth
    final sub = sin(_twoPi * _q(55.0, loop) * t) * 0.35 * (0.6 + 0.4 * _lfo(t, loop, 1, 0));
    l[i] = (sl + sub) * level;
    r[i] = (sr_ + sub) * level;
  }
  final s = _Stereo(l, r);
  _normalise(s, 0.55);
  return s;
}

_Stereo _theta(int sr, int loop) {
  final base = _pad(sr, loop, level: 0.55);
  final n = sr * loop;
  final rng = Random(77);
  var b1 = 0.0, b2 = 0.0;
  // binaural pair: 200 Hz left / 206 Hz right (6 Hz difference) + very soft brown noise
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    final swell = 0.6 + 0.4 * _lfo(t, loop, 2, 0.5);
    b1 += 0.02 * ((rng.nextDouble() * 2 - 1) - b1);
    b2 += 0.02 * ((rng.nextDouble() * 2 - 1) - b2);
    base.l[i] += sin(_twoPi * _q(200, loop) * t) * 0.22 * swell + b1 * 0.9;
    base.r[i] += sin(_twoPi * _q(206, loop) * t) * 0.22 * swell + b2 * 0.9;
  }
  _normalise(base, 0.55);
  return base;
}

_Stereo _ocean(int sr, int loop) {
  final n = sr * loop;
  final f = sr * 3; // 3 s of overlap for the crossfade loop
  final total = n + f;
  final rng = Random(11);
  final l = Float64List(total);
  final r = Float64List(total);
  final waves = <List<double>>[
    // cycles per loop, phase L, phase R, weight
    [5, 0.0, 0.9, 1.0],
    [7, 2.2, 3.0, 0.6],
    [11, 4.1, 4.9, 0.35],
  ];
  double env(double t, int ch) {
    var e = 0.0, w = 0.0;
    for (final x in waves) {
      final ph = ch == 0 ? x[1] : x[2];
      final s = 0.5 + 0.5 * sin(_twoPi * x[0] * t / loop + ph);
      e += pow(s, 2.4).toDouble() * x[3];
      w += x[3];
    }
    return e / w;
  }

  for (var ch = 0; ch < 2; ch++) {
    final out = ch == 0 ? l : r;
    var lp1 = 0.0, lp2 = 0.0, rumble = 0.0, hiss = 0.0;
    for (var i = 0; i < total; i++) {
      final t = (i % (sr * loop)) / sr;
      final e = env(t, ch);
      final w = rng.nextDouble() * 2 - 1;
      // body of the wave: cutoff opens as the wave builds
      final fc1 = 180 + 1700 * e;
      final a1 = min(0.9, _twoPi * fc1 / sr);
      lp1 += a1 * (w - lp1);
      lp2 += a1 * (lp1 - lp2);
      // deep rumble
      rumble += 0.006 * (w - rumble);
      // foam hiss rides slightly behind the swell crest
      final eFoam = env((t - 0.9 + loop) % loop, ch);
      hiss += 0.45 * (w - hiss);
      final foam = (w - hiss) * 0.5 + (w * 0.35);
      out[i] = lp2 * (0.35 + 2.2 * e) + rumble * 6.0 + foam * (eFoam * eFoam * eFoam) * 0.28;
    }
  }
  final s = _Stereo(_loopify(l, n), _loopify(r, n));
  _normalise(s, 0.6);
  return s;
}

_Stereo _rain(int sr, int loop) {
  final n = sr * loop;
  final f = sr * 3;
  final total = n + f;
  final rng = Random(23);
  final l = Float64List(total);
  final r = Float64List(total);
  for (var ch = 0; ch < 2; ch++) {
    final out = ch == 0 ? l : r;
    var hp = 0.0, lp = 0.0, drop = 0.0, drop2 = 0.0, rumble = 0.0;
    for (var i = 0; i < total; i++) {
      final w = rng.nextDouble() * 2 - 1;
      hp += 0.08 * (w - hp); // low-pass at ~280 Hz, subtracted => high-pass
      final hi = w - hp;
      lp += 0.55 * (hi - lp); // soften the very top end
      // droplets: sparse, randomly sized impulses ringing through a soft filter
      double d = 0;
      if (rng.nextDouble() < 0.0016) d = (rng.nextDouble() * 2 - 1) * (0.6 + rng.nextDouble());
      drop += 0.35 * (d - drop);
      drop2 += 0.35 * (drop - drop2);
      rumble += 0.004 * (w - rumble);
      out[i] = lp * 0.32 + drop2 * 3.2 + rumble * 5.0;
    }
  }
  final s = _Stereo(_loopify(l, n), _loopify(r, n));
  _normalise(s, 0.55);
  return s;
}

_Stereo _wind(int sr, int loop) {
  final n = sr * loop;
  final f = sr * 3;
  final total = n + f;
  final rng = Random(41);
  final l = Float64List(total);
  final r = Float64List(total);
  for (var ch = 0; ch < 2; ch++) {
    final out = ch == 0 ? l : r;
    final ph = ch * 1.7;
    var lp1 = 0.0, lp2 = 0.0, lp3 = 0.0;
    for (var i = 0; i < total; i++) {
      final t = (i % (sr * loop)) / sr;
      final gust = 0.5 * _lfo(t, loop, 3, ph) + 0.3 * _lfo(t, loop, 5, ph + 1.1) + 0.2 * _lfo(t, loop, 8, ph + 2.3);
      final w = rng.nextDouble() * 2 - 1;
      final fc = 140 + 620 * gust;
      final a = min(0.9, _twoPi * fc / sr);
      lp1 += a * (w - lp1);
      lp2 += a * (lp1 - lp2);
      lp3 += a * 0.6 * (lp2 - lp3);
      out[i] = lp3 * (0.5 + 3.4 * gust);
    }
  }
  final s = _Stereo(_loopify(l, n), _loopify(r, n));
  _normalise(s, 0.55);
  return s;
}

Uint8List _wav(_Stereo s, int sampleRate) {
  final n = s.l.length;
  final dataLen = n * 4;
  final b = ByteData(44 + dataLen);
  void str(int o, String t) {
    for (var i = 0; i < t.length; i++) {
      b.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  b.setUint32(4, 36 + dataLen, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 2, Endian.little);
  b.setUint32(24, sampleRate, Endian.little);
  b.setUint32(28, sampleRate * 4, Endian.little);
  b.setUint16(32, 4, Endian.little);
  b.setUint16(34, 16, Endian.little);
  str(36, 'data');
  b.setUint32(40, dataLen, Endian.little);
  var o = 44;
  for (var i = 0; i < n; i++) {
    b.setInt16(o, (s.l[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    b.setInt16(o + 2, (s.r[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    o += 4;
  }
  return b.buffer.asUint8List();
}

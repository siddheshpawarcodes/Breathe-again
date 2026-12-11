import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'phrasing.dart';
import 'speech_engine.dart';

/// A calm female neural voice that runs entirely on the phone.
///
/// Model: Piper "hfc_female" (medium, en_US) run through sherpa-onnx. The
/// model files ship inside the app (assets/voice), are unpacked once into the
/// private app folder, and every spoken line is rendered to a soft WAV that is
/// cached, so repeat listening is instant and fully offline.
///
/// If anything goes wrong (low memory, unsupported chip) the engine quietly
/// falls back to the phone's own voice so a session never goes silent.
class NeuralSpeechEngine implements SpeechEngine {
  NeuralSpeechEngine({required this.fallback});

  final SpeechEngine fallback;

  static const neuralLocale = 'neural';
  static const neuralName = 'Calm female (on-device)';
  static const _clipVersion = 'v4';

  bool _useNeural = true;
  bool _failed = false;
  int _gen = 0; // bumped by stop() so a line still being rendered is dropped
  Future<bool>? _preparing;
  Isolate? _isolate;
  SendPort? _worker;
  AudioPlayer? _player;
  Directory? _clipDir;
  final Map<String, Future<String?>> _inflight = {};

  @override
  String get name => _useNeural && !_failed ? 'Calm female voice (on-device)' : fallback.name;

  bool get usingNeural => _useNeural && !_failed;

  @override
  Future<void> init() => fallback.init();

  @override
  Future<void> warmUp() async {
    if (!_useNeural) return;
    await _ensureReady();
  }

  // ---------------------------------------------------------------- setup

  Future<bool> _ensureReady() => _preparing ??= _prepare();

  Future<bool> _prepare() async {
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/voice');
      final marker = File('${dir.path}/ready_v1');
      if (!await marker.exists()) {
        await dir.create(recursive: true);
        await _unpack(dir);
        await marker.writeAsString('ok');
      }
      _clipDir = Directory('${dir.path}/clips');
      await _clipDir!.create(recursive: true);
      unawaited(_pruneClips());

      final ready = ReceivePort();
      _isolate = await Isolate.spawn(_voiceWorker, [
        ready.sendPort,
        '${dir.path}/voice.onnx',
        '${dir.path}/tokens.txt',
        '${dir.path}/espeak-ng-data',
      ]);
      final first = await ready.first.timeout(const Duration(seconds: 60));
      if (first is SendPort) {
        _worker = first;
        return true;
      }
      debugPrint('Neural voice failed to start: $first');
    } catch (e) {
      debugPrint('Neural voice prepare failed: $e');
    }
    _failed = true;
    return false;
  }

  Future<void> _unpack(Directory dir) async {
    Future<void> copyAsset(String asset, String name) async {
      final data = await rootBundle.load(asset);
      final f = File('${dir.path}/$name');
      await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }

    await copyAsset('assets/voice/voice.onnx', 'voice.onnx');
    await copyAsset('assets/voice/tokens.txt', 'tokens.txt');
    final zipData = await rootBundle.load('assets/voice/espeak-ng-data.zip');
    final bytes = zipData.buffer.asUint8List(zipData.offsetInBytes, zipData.lengthInBytes);
    final root = dir.path;
    await Isolate.run(() {
      final archive = ZipDecoder().decodeBytes(bytes);
      for (final entry in archive) {
        final out = '$root/${entry.name}';
        if (entry.isFile) {
          final f = File(out)..createSync(recursive: true);
          f.writeAsBytesSync(entry.content as List<int>);
        } else {
          Directory(out).createSync(recursive: true);
        }
      }
    });
  }

  Future<void> _pruneClips() async {
    try {
      final dir = _clipDir;
      if (dir == null) return;
      final files = <File>[];
      var total = 0;
      await for (final e in dir.list()) {
        if (e is File) {
          files.add(e);
          total += await e.length();
        }
      }
      const cap = 220 * 1024 * 1024;
      if (total <= cap) return;
      files.sort((a, b) => a.statSync().accessed.compareTo(b.statSync().accessed));
      for (final f in files) {
        if (total <= cap * 0.7) break;
        total -= await f.length();
        await f.delete();
      }
    } catch (_) {}
  }

  // ------------------------------------------------------------ synthesis

  /// flutter_tts-style rate (0.15..0.7) → neural speed (1.0 = normal).
  static double speedFor(double rate) => (0.50 + rate * 0.95).clamp(0.62, 1.18).toDouble();

  Future<String?> _clip(String text, double speed) {
    final key = sha256.convert('$_clipVersion|${speed.toStringAsFixed(2)}|$text'.codeUnits).toString();
    return _inflight.putIfAbsent(key, () async {
      try {
        final out = '${_clipDir!.path}/$key.wav';
        final f = File(out);
        if (await f.exists() && await f.length() > 1000) return out;
        final reply = ReceivePort();
        _worker!.send([reply.sendPort, text, speed, out]);
        final res = await reply.first.timeout(const Duration(seconds: 90));
        return res is String ? res : null;
      } catch (e) {
        debugPrint('Neural synth failed: $e');
        return null;
      } finally {
        // Keep the in-flight entry only while running.
        Future.microtask(() => _inflight.remove(key));
      }
    });
  }

  @override
  Future<void> setLiveVolume(double v) async {
    try {
      await _player?.setVolume(v.clamp(0.0, 1.0).toDouble());
    } catch (_) {}
    await fallback.setLiveVolume(v);
  }

  @override
  Future<void> prefetch(String text, {required double rate}) async {
    if (!usingNeural || _worker == null) return;
    for (final ph in Phrasing.split(text)) {
      unawaited(_clip(ph.text, speedFor(rate * ph.paceFactor)));
    }
  }

  @override
  Future<void> speak(String text, {required double rate, required double pitch, required double volume}) async {
    final gen = _gen;
    if (_useNeural && !_failed && await _ensureReady()) {
      final phrases = Phrasing.split(text);
      if (phrases.isEmpty) return;
      Future<String?> render(int i) => _clip(phrases[i].text, speedFor(rate * phrases[i].paceFactor));
      var next = render(0);
      for (var i = 0; i < phrases.length; i++) {
        final path = await next;
        if (gen != _gen) return; // stopped while the phrase was being prepared
        // Warm up the next phrase while this one is being heard.
        next = i + 1 < phrases.length ? render(i + 1) : Future<String?>.value(null);
        var ok = path != null;
        if (ok) {
          try {
            final p = _player ??= AudioPlayer();
            await p.setFilePath(path);
            await p.setVolume(volume.clamp(0.0, 1.0).toDouble());
            await p.play();
          } catch (e) {
            debugPrint('Neural playback failed: $e');
            ok = false;
          }
        }
        if (!ok) {
          // Never go silent: read the rest with the phone's voice.
          final rest = phrases.skip(i).map((p) => p.text).join(' ');
          await fallback.speak(rest, rate: rate, pitch: pitch, volume: volume);
          return;
        }
        if (gen != _gen) return;
        // The clip already ends with a soft room tail, so rest a little less.
        if (phrases[i].pauseMs > 0) await Phrasing.rest((phrases[i].pauseMs - 220).clamp(120, 4000).toInt(), () => gen != _gen);
      }
      return;
    }
    await fallback.speak(text, rate: rate, pitch: pitch, volume: volume);
  }

  @override
  Future<void> stop() async {
    _gen++;
    try {
      await _player?.stop();
    } catch (_) {}
    await fallback.stop();
  }

  @override
  Future<List<VoiceOption>> voices() async {
    final sys = await fallback.voices();
    return [const VoiceOption(neuralName, neuralLocale), ...sys];
  }

  @override
  Future<void> setVoice(VoiceOption? voice) async {
    if (voice == null || voice.locale == neuralLocale) {
      _useNeural = true;
      return;
    }
    _useNeural = false;
    await fallback.setVoice(voice);
  }

  @override
  Future<File?> synthesizeToFile(String text, String path, {required double rate, required double pitch}) async {
    if (_useNeural && !_failed && await _ensureReady()) {
      final p = await _clip(text, speedFor(rate));
      if (p != null) return File(p).copy(path);
    }
    return fallback.synthesizeToFile(text, path, rate: rate, pitch: pitch);
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player?.dispose();
    _isolate?.kill(priority: Isolate.immediate);
    await fallback.dispose();
  }
}

// -------------------------------------------------------------- worker isolate

void _voiceWorker(List<Object?> args) {
  final main = args[0]! as SendPort;
  final model = args[1]! as String;
  final tokens = args[2]! as String;
  final dataDir = args[3]! as String;
  final inbox = ReceivePort();
  try {
    sherpa.initBindings();
    final tts = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          vits: sherpa.OfflineTtsVitsModelConfig(
            model: model,
            tokens: tokens,
            dataDir: dataDir,
            // Piper's own defaults: the most natural rise and fall of pitch
            // and rhythm (lower values sound flat and robotic).
            noiseScale: 0.667,
            noiseScaleW: 0.8,
          ),
          numThreads: 2,
          debug: false,
          provider: 'cpu',
        ),
        silenceScale: 0.5,
      ),
    );
    main.send(inbox.sendPort);
    inbox.listen((dynamic msg) {
      final m = msg as List<Object?>;
      final reply = m[0]! as SendPort;
      try {
        final audio = tts.generate(text: _spoken(m[1]! as String), sid: 0, speed: m[2]! as double);
        if (audio.samples.isEmpty) throw StateError('model produced no audio');
        final out = m[3]! as String;
        _writeSoftWav('$out.tmp', audio.samples, audio.sampleRate);
        File('$out.tmp').renameSync(out);
        reply.send(out);
      } catch (e) {
        reply.send('error: $e');
      }
    });
  } catch (e) {
    main.send('error: $e');
  }
}

/// Text as the voice model should hear it: dots and dashes become gentle
/// commas so they are never read out or spoken with a hard stop.
String _spoken(String t) => t
    .replaceAll('...', ', ')
    .replaceAll('…', ', ')
    .replaceAll(RegExp(r'\s*[—–]\s*'), ', ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// A small, quiet room: four parallel combs plus two all-passes (Schroeder).
/// Mixed in lightly it removes the "dry, inside the computer" feel of a
/// synthetic voice without blurring the words.
Float32List _room(Float32List x, int sr, {required int tailSamples}) {
  final n = x.length + tailSamples;
  final dry = Float32List(n)..setRange(0, x.length, x);
  final wet = Float32List(n);
  const combMs = [29.7, 37.1, 41.1, 43.7];
  const fb = 0.66;
  for (final ms in combMs) {
    final d = (sr * ms / 1000).round();
    final buf = Float32List(d);
    var idx = 0;
    for (var i = 0; i < n; i++) {
      final out = buf[idx];
      buf[idx] = dry[i] + out * fb;
      wet[i] += out * 0.25;
      idx = idx + 1 == d ? 0 : idx + 1;
    }
  }
  for (final ms in const [5.0, 1.7]) {
    final d = (sr * ms / 1000).round();
    final buf = Float32List(d);
    var idx = 0;
    for (var i = 0; i < n; i++) {
      final bufOut = buf[idx];
      final inp = wet[i];
      final v = inp + bufOut * 0.7;
      buf[idx] = v;
      wet[i] = bufOut - v * 0.7;
      idx = idx + 1 == d ? 0 : idx + 1;
    }
  }
  // Soften the reverb itself (darker than the voice) and mix it in.
  var lp = 0.0;
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    lp += 0.35 * (wet[i] - lp);
    out[i] = dry[i] + lp * 0.55;
  }
  return out;
}

/// Writes 16-bit mono WAV: light de-harshing, a hint of room, loudness
/// matched between lines, soft fades and a short tail so lines breathe.
void _writeSoftWav(String path, Float32List samples, int sampleRate) {
  final lead = (sampleRate * 0.06).round();
  final tail = (sampleRate * 0.30).round();
  final voiced = _room(samples, sampleRate, tailSamples: tail);
  // Gentle one-pole low-pass: takes the edge off sibilance but keeps air.
  var y = 0.0;
  const a = 0.80;
  var peak = 0.0001;
  for (var i = 0; i < voiced.length; i++) {
    y += a * (voiced[i] - y);
    voiced[i] = y;
    if (y.abs() > peak) peak = y.abs();
  }
  final norm = (0.80 / peak).clamp(0.4, 2.5).toDouble(); // same loudness every line
  final n = voiced.length + lead;
  final pcm = Int16List(n);
  final fadeIn = (sampleRate * 0.04).round();
  final fadeOut = (sampleRate * 0.20).round();
  for (var i = 0; i < voiced.length; i++) {
    var g = norm;
    if (i < fadeIn) g *= i / fadeIn;
    final rem = voiced.length - i;
    if (rem < fadeOut) g *= rem / fadeOut;
    pcm[i + lead] = (voiced[i] * g * 32767).clamp(-32768, 32767).round();
  }
  final bytes = BytesBuilder();
  void w32(int v) => bytes.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void w16(int v) => bytes.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  final dataLen = pcm.lengthInBytes;
  bytes.add('RIFF'.codeUnits);
  w32(36 + dataLen);
  bytes.add('WAVEfmt '.codeUnits);
  w32(16);
  w16(1);
  w16(1);
  w32(sampleRate);
  w32(sampleRate * 2);
  w16(2);
  w16(16);
  bytes.add('data'.codeUnits);
  w32(dataLen);
  bytes.add(pcm.buffer.asUint8List());
  File(path).writeAsBytesSync(bytes.takeBytes(), flush: true);
}

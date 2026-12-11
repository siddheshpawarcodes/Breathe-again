import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'neural_speech_engine.dart';
import 'phrasing.dart';

class VoiceOption {
  final String name;
  final String locale;
  const VoiceOption(this.name, this.locale);
  String get label => '$name · $locale';
  @override
  bool operator ==(Object other) => other is VoiceOption && other.name == name && other.locale == locale;
  @override
  int get hashCode => Object.hash(name, locale);
}

/// The "local text-to-audio engine" seam.
///
/// Anything that can turn text into speech ON THE DEVICE can implement this and
/// be plugged in at [SpeechEngines.create] (for example a bundled Piper or
/// Sherpa-ONNX neural voice). The default [SystemSpeechEngine] uses the phone's
/// own offline TTS (Siri / Android system voices) so nothing leaves the device.
abstract class SpeechEngine {
  String get name;
  Future<void> init();

  /// Optional: get ready in the background (unpack models, load voices).
  Future<void> warmUp() async {}

  /// Optional: change the volume of speech that is already playing.
  Future<void> setLiveVolume(double v) async {}

  /// Optional: render [text] ahead of time so the next line starts instantly.
  Future<void> prefetch(String text, {required double rate}) async {}

  /// Speaks [text] and completes when speech has finished or has been stopped.
  Future<void> speak(String text, {required double rate, required double pitch, required double volume});
  Future<void> stop();
  Future<List<VoiceOption>> voices();
  Future<void> setVoice(VoiceOption? voice);

  /// Optional: render to an audio file instead of playing (for engines that can).
  Future<File?> synthesizeToFile(String text, String path, {required double rate, required double pitch}) async => null;

  Future<void> dispose() async {}
}

class SpeechEngines {
  /// Swap this factory to attach a different local engine.
  static SpeechEngine create() => NeuralSpeechEngine(fallback: SystemSpeechEngine());
}

class SystemSpeechEngine implements SpeechEngine {
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  int _gen = 0; // bumped by stop() so a phrased line ends right away

  @override
  String get name => 'Device voice (offline)';

  @override
  Future<void> warmUp() async {}

  @override
  Future<void> prefetch(String text, {required double rate}) async {}

  @override
  Future<void> setLiveVolume(double v) async {
    try {
      await _tts.setVolume(v);
    } catch (_) {}
  }

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      await _tts.awaitSpeakCompletion(true);
      if (!kIsWeb && Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          ],
          IosTextToSpeechAudioMode.defaultMode,
        );
      }
      await _tts.setLanguage('en-US');
      _ready = true;
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
  }

  @override
  Future<void> speak(String text, {required double rate, required double pitch, required double volume}) async {
    await init();
    final gen = _gen;
    try {
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);
      // Read phrase by phrase with real rests between, slowing as each
      // sentence lands: unhurried and soulful instead of one flat run.
      for (final ph in Phrasing.split(text)) {
        if (gen != _gen) return;
        await _tts.setSpeechRate((rate * ph.paceFactor).clamp(0.1, 1.0).toDouble());
        // Safety net: never hang if the platform forgets to call back.
        final maxWait = Duration(seconds: 12 + (ph.text.length * 0.35).round());
        await _tts.speak(ph.text).timeout(maxWait, onTimeout: () async {
          await _tts.stop();
          return null;
        });
        if (gen != _gen) return;
        if (ph.pauseMs > 0) await Phrasing.rest(ph.pauseMs, () => gen != _gen);
      }
    } catch (e) {
      debugPrint('TTS speak failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    _gen++;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  Future<List<VoiceOption>> voices() async {
    await init();
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return const [];
      final out = <VoiceOption>[];
      for (final v in raw) {
        if (v is! Map) continue;
        final name = '${v['name'] ?? ''}';
        final locale = '${v['locale'] ?? ''}';
        if (name.isEmpty || !locale.toLowerCase().startsWith('en')) continue;
        // Offline-first: skip voices that need the network (Android reports this).
        final net = '${v['network_required'] ?? v['networkRequired'] ?? '0'}';
        if (net == '1' || net == 'true') continue;
        out.add(VoiceOption(name, locale));
      }
      out.sort((a, b) => a.label.compareTo(b.label));
      return out;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> setVoice(VoiceOption? voice) async {
    await init();
    if (voice == null) return;
    try {
      await _tts.setVoice({'name': voice.name, 'locale': voice.locale});
    } catch (e) {
      debugPrint('setVoice failed: $e');
    }
  }

  @override
  Future<File?> synthesizeToFile(String text, String path, {required double rate, required double pitch}) async {
    await init();
    try {
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(pitch);
      await _tts.synthesizeToFile(text, path);
      final f = File(path);
      return await f.exists() ? f : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() async => stop();
}

import 'dart:async';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../content/content.dart';
import '../data/app_state.dart';
import 'ambient_synth.dart';
import 'speech_engine.dart';

/// Runs one audio session: ambient bed (looping, synthesised locally) + spoken
/// affirmations (on-device TTS) + a text timeline that the visuals follow.
class SessionController extends ChangeNotifier {
  final AppState app;
  final ContentLibrary lib;
  final SessionDef def;
  final SpeechEngine engine;

  SessionController({required this.app, required this.lib, required this.def, required this.engine}) {
    final s = app.settings;
    voiceOn = def.voice && s.voiceOn;
    // Sessions that ask for the generic 'pad' follow the user's preferred sound.
    ambientId = def.ambientId == 'pad' ? s.ambientId : def.ambientId;
    ambientVolume = s.ambientVolume;
    voiceVolume = s.voiceVolume;
    subtitles = s.subtitles;
    breathing = def.breathing || s.breathingGuide;
    dim = def.dimByDefault;
    stopAtSeconds = def.autoStopMinutes == null ? null : def.autoStopMinutes! * 60;
    _buildTimeline();
  }

  // ---- state exposed to the UI
  bool voiceOn = true;
  String ambientId = 'pad';
  double ambientVolume = 0.55;
  double voiceVolume = 1.0;
  bool subtitles = true;
  bool breathing = false;
  bool dim = false;
  int? stopAtSeconds; // auto stop (elapsed-seconds mark)
  int? get stopInSeconds => stopAtSeconds == null ? null : max(0, stopAtSeconds! - elapsedSeconds);

  bool preparing = true;
  bool playing = false;
  bool finished = false;
  String currentText = '';
  int lineIndex = 0;
  int elapsedSeconds = 0;

  List<SpokenLine> _timeline = [];
  int get totalLines => _timeline.length;
  double get progress => _timeline.isEmpty ? 0 : (lineIndex / _timeline.length).clamp(0, 1).toDouble();

  // ---- internals
  final AudioPlayer _ambient = AudioPlayer();
  int _gen = 0;
  Timer? _tick;
  Timer? _wait;
  Completer<void>? _waitC;
  Timer? _fade;
  bool _disposed = false;
  bool _started = false;
  bool _logged = false;

  void _buildTimeline() {
    final custom = app.settings.customAffirmations;
    final base = def.build(lib, custom);
    final out = <SpokenLine>[];
    final rng = Random(DateTime.now().day * 31 + DateTime.now().month);
    for (var i = 0; i < def.repeat; i++) {
      final pass = [...base];
      if (def.shuffle && pass.length > 2) {
        final head = pass.removeAt(0);
        pass.shuffle(rng);
        if (i == 0) pass.insert(0, head);
      }
      out.addAll(pass);
    }
    _timeline = out;
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
    } catch (e) {
      debugPrint('audio session: $e');
    }
    try {
      await WakelockPlus.enable();
    } catch (_) {}
    await engine.init();
    final voice = app.settings.voiceName;
    if (voice != null) {
      await engine.setVoice(VoiceOption(voice, app.settings.voiceLocale ?? 'en-US'));
    }
    await _startAmbient(initial: true);
    preparing = false;
    if (_disposed) return;
    notifyListeners();
    play();
  }

  Future<void> _startAmbient({bool initial = false}) async {
    try {
      await _ambient.stop();
      if (ambientId == 'none') return;
      final path = await AmbientSynth.ensure(ambientId);
      if (path == null || _disposed) return;
      await _ambient.setFilePath(path);
      await _ambient.setLoopMode(LoopMode.one);
      await _ambient.setVolume(0);
      unawaited(_ambient.play());
      _fadeAmbient(ambientVolume, seconds: initial ? 4 : 2);
    } catch (e) {
      debugPrint('ambient start failed: $e');
    }
  }

  void _fadeAmbient(double to, {double seconds = 2, VoidCallback? done}) {
    _fade?.cancel();
    final from = _ambient.volume;
    const stepMs = 100;
    final steps = max(1, (seconds * 1000 / stepMs).round());
    var i = 0;
    _fade = Timer.periodic(const Duration(milliseconds: stepMs), (t) {
      i++;
      final v = from + (to - from) * (i / steps);
      _ambient.setVolume(v.clamp(0.0, 1.0));
      if (i >= steps) {
        t.cancel();
        done?.call();
      }
    });
  }

  // ------------------------------------------------------------- transport

  void play() {
    if (playing || finished || _disposed) return;
    playing = true;
    _gen++;
    _startTick();
    if (_ambient.processingState != ProcessingState.idle && ambientId != 'none') {
      _ambient.play();
      _fadeAmbient(ambientVolume, seconds: 1.2);
    }
    notifyListeners();
    unawaited(_run(_gen));
  }

  void pause() {
    if (!playing) return;
    playing = false;
    _gen++;
    _cancelWait();
    engine.stop();
    _tick?.cancel();
    _fadeAmbient(0, seconds: 0.8, done: () => _ambient.pause());
    notifyListeners();
  }

  void toggle() => playing ? pause() : play();

  void next() => _seek(lineIndex + 1);
  void previous() => _seek(max(0, lineIndex - 1));

  void _seek(int to) {
    if (finished) return;
    if (to >= _timeline.length) {
      _finish();
      return;
    }
    final wasPlaying = playing;
    _gen++;
    _cancelWait();
    engine.stop();
    lineIndex = to.clamp(0, _timeline.length - 1);
    currentText = _timeline[lineIndex].text;
    notifyListeners();
    if (wasPlaying) {
      playing = false;
      play();
    }
  }

  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds++;
      final limit = stopAtSeconds;
      if (limit != null && elapsedSeconds >= limit && !finished) {
        _finish();
        return;
      }
      notifyListeners();
    });
  }

  Future<void> _run(int gen) async {
    while (gen == _gen && !_disposed && lineIndex < _timeline.length) {
      final line = _timeline[lineIndex];
      currentText = line.text;
      notifyListeners();
      if (voiceOn) {
        final rate = (app.settings.voiceRate * def.rateFactor).clamp(0.15, 0.7).toDouble();
        if (lineIndex + 1 < _timeline.length) {
          unawaited(engine.prefetch(_timeline[lineIndex + 1].text, rate: rate));
        }
        await engine.speak(
          line.text,
          rate: rate,
          pitch: app.settings.voicePitch,
          volume: (voiceVolume * def.voiceVolumeFactor).clamp(0.0, 1.0).toDouble(),
        );
      } else {
        await _delay(_readMs(line.text), gen);
      }
      if (gen != _gen || _disposed) return;
      await _delay(line.pauseMs, gen);
      if (gen != _gen || _disposed) return;
      lineIndex++;
    }
    if (gen == _gen && !_disposed && lineIndex >= _timeline.length) _finish();
  }

  int _readMs(String t) => max(2500, t.split(' ').length * 420);

  Future<void> _delay(int ms, int gen) {
    _cancelWait();
    final c = Completer<void>();
    _waitC = c;
    _wait = Timer(Duration(milliseconds: ms), () {
      if (!c.isCompleted) c.complete();
    });
    return c.future;
  }

  void _cancelWait() {
    _wait?.cancel();
    final c = _waitC;
    if (c != null && !c.isCompleted) c.complete();
    _waitC = null;
  }

  void _finish() {
    if (finished) return;
    finished = true;
    playing = false;
    _gen++;
    _cancelWait();
    engine.stop();
    _tick?.cancel();
    _fadeAmbient(0, seconds: 5, done: () => _ambient.pause());
    _logOnce();
    notifyListeners();
  }

  void _logOnce() {
    if (_logged) return;
    _logged = true;
    final secs = elapsedSeconds;
    Future.microtask(() => app.logSession(def.id, secs));
  }

  // ------------------------------------------------------- live adjustments

  Future<void> setAmbient(String id) async {
    ambientId = id;
    notifyListeners();
    await _startAmbient();
    if (!playing) _ambient.pause();
  }

  void setAmbientVolume(double v) {
    ambientVolume = v;
    _fade?.cancel();
    _ambient.setVolume(v);
    notifyListeners();
  }

  void setVoiceVolume(double v) {
    voiceVolume = v;
    engine.setLiveVolume((v * def.voiceVolumeFactor).clamp(0.0, 1.0).toDouble());
    notifyListeners();
  }

  /// Pace applies from the next line and is remembered for next time.
  double get pace => app.settings.voiceRate;
  void setPace(double v) {
    app.updateSettings((x) => x.voiceRate = v);
    notifyListeners();
  }

  /// Remember the volumes the user settled on (call when a slider is released).
  void saveVolumes() {
    app.updateSettings((x) {
      x.ambientVolume = ambientVolume;
      x.voiceVolume = voiceVolume;
    });
  }

  void setVoiceOn(bool v) {
    if (!def.voice) return;
    voiceOn = v;
    if (!v) engine.stop();
    // restart current line in the new mode
    if (playing) _seek(lineIndex);
    notifyListeners();
  }

  /// Stop (with a gentle fade) [minutes] from now. null clears the timer.
  void setStopIn(int? minutes) {
    stopAtSeconds = minutes == null ? null : elapsedSeconds + minutes * 60;
    notifyListeners();
  }

  void toggleBreathing() {
    breathing = !breathing;
    notifyListeners();
  }

  void toggleSubtitles() {
    subtitles = !subtitles;
    notifyListeners();
  }

  void toggleDim() {
    dim = !dim;
    notifyListeners();
  }

  Future<void> shutdown() async {
    _gen++;
    _cancelWait();
    _tick?.cancel();
    _fade?.cancel();
    try {
      await engine.stop();
    } catch (_) {}
    try {
      await _ambient.stop();
    } catch (_) {}
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _logOnce();
    shutdown().then((_) => _ambient.dispose());
    super.dispose();
  }
}

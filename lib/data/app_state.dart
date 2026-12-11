import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'risk.dart';

/// Single source of truth. Persists to ONE JSON file inside the app's private
/// sandbox (no network, no cloud, no analytics). Writes are atomic and keep a
/// `.bak` of the previous good copy.
class AppState extends ChangeNotifier {
  static const _fileName = 'breath_again_data.json';
  static const minutesPerCigarette = 11; // widely quoted estimate; shown as "≈"

  File? _file;
  Timer? _saveTimer;

  /// Called after anything that changes the learned risky hours or the plans
  /// (a craving, a slip, a plan edit) so reminders can be re-planned.
  VoidCallback? onRiskDataChanged;

  Profile? profile;
  AppSettings settings = AppSettings();
  final List<Craving> cravings = [];
  final List<Slip> slips = [];
  final Map<String, CheckIn> checkIns = {};
  final List<JournalEntry> journal = [];
  final List<SessionLog> sessionLogs = [];

  bool get ready => _file != null;
  bool get hasProfile => profile != null && settings.onboarded;

  // ------------------------------------------------------------ persistence

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File('${dir.path}/$_fileName');
    for (final f in [_file!, File('${_file!.path}.bak')]) {
      try {
        if (await f.exists()) {
          _fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
          break;
        }
      } catch (e) {
        debugPrint('Could not read ${f.path}: $e');
      }
    }
    notifyListeners();
  }

  void _fromJson(Map<String, dynamic> j) {
    profile = j['profile'] is Map ? Profile.fromJson(Map<String, dynamic>.from(j['profile'])) : null;
    settings = j['settings'] is Map ? AppSettings.fromJson(Map<String, dynamic>.from(j['settings'])) : AppSettings();
    cravings
      ..clear()
      ..addAll((j['cravings'] as List? ?? []).map((e) => Craving.fromJson(Map<String, dynamic>.from(e))));
    slips
      ..clear()
      ..addAll((j['slips'] as List? ?? []).map((e) => Slip.fromJson(Map<String, dynamic>.from(e))));
    checkIns
      ..clear()
      ..addEntries((j['checkIns'] as List? ?? []).map((e) {
        final c = CheckIn.fromJson(Map<String, dynamic>.from(e));
        return MapEntry(c.day, c);
      }));
    journal
      ..clear()
      ..addAll((j['journal'] as List? ?? []).map((e) => JournalEntry.fromJson(Map<String, dynamic>.from(e))));
    sessionLogs
      ..clear()
      ..addAll((j['sessionLogs'] as List? ?? []).map((e) => SessionLog.fromJson(Map<String, dynamic>.from(e))));
  }

  Map<String, dynamic> toJson({bool includeSecrets = true}) {
    final s = settings.toJson();
    if (!includeSecrets) {
      s['pinHash'] = null;
      s['pinSalt'] = null;
      s['lockOn'] = false;
    }
    return {
      'app': 'breath_again',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': profile?.toJson(),
      'settings': s,
      'cravings': cravings.map((e) => e.toJson()).toList(),
      'slips': slips.map((e) => e.toJson()).toList(),
      'checkIns': checkIns.values.map((e) => e.toJson()).toList(),
      'journal': journal.map((e) => e.toJson()).toList(),
      'sessionLogs': sessionLogs.map((e) => e.toJson()).toList(),
    };
  }

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), saveNow);
  }

  Future<void> saveNow() async {
    final f = _file;
    if (f == null) return;
    try {
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(toJson()), flush: true);
      if (await f.exists()) {
        await f.copy('${f.path}.bak');
      }
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('Save failed: $e');
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  // --------------------------------------------------------------- profile

  Future<void> completeOnboarding(Profile p) async {
    profile = p;
    settings.onboarded = true;
    _changed();
    await saveNow();
  }

  void updateProfile(void Function(Profile p) edit) {
    final p = profile;
    if (p == null) return;
    edit(p);
    _changed();
    onRiskDataChanged?.call();
  }

  void updateSettings(void Function(AppSettings s) edit) {
    edit(settings);
    _changed();
  }

  // ----------------------------------------------------------- derived stats

  Duration get elapsed {
    final p = profile;
    if (p == null) return Duration.zero;
    final d = DateTime.now().difference(p.quitAt);
    return d.isNegative ? Duration.zero : d;
  }

  /// True if the user set a quit moment in the future (quit "tomorrow").
  bool get quitInFuture => profile != null && profile!.quitAt.isAfter(DateTime.now());

  Duration get untilQuit => quitInFuture ? profile!.quitAt.difference(DateTime.now()) : Duration.zero;

  Duration get bestStreak {
    final p = profile;
    if (p == null) return Duration.zero;
    return Duration(milliseconds: max(p.bestStreakMs, elapsed.inMilliseconds));
  }

  int get totalSlipCigarettes => slips.fold(0, (a, s) => a + s.count);

  double get cigarettesAvoided {
    final p = profile;
    if (p == null) return 0;
    final since = DateTime.now().difference(p.firstQuitAt);
    if (since.isNegative) return 0;
    final raw = since.inSeconds / 86400 * p.cigsPerDay - totalSlipCigarettes;
    return max(0, raw);
  }

  double get moneySaved {
    final p = profile;
    if (p == null || p.packSize <= 0) return 0;
    return cigarettesAvoided / p.packSize * p.packPrice;
  }

  Duration get lifeRegained => Duration(minutes: (cigarettesAvoided * minutesPerCigarette).round());

  int get cravingsDefeated => cravings.where((c) => c.resisted).length;

  int get focusMinutes => sessionLogs.fold(0, (a, s) => a + s.seconds) ~/ 60;

  int get sessionsToday {
    final k = dayKey(DateTime.now());
    return sessionLogs.where((s) => dayKey(s.at) == k).length;
  }

  CheckIn? get todayCheckIn => checkIns[dayKey(DateTime.now())];

  // --------------------------------------------------------------- actions

  String _id() => '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';

  void logCraving({required int intensity, String? trigger, bool resisted = true, int durationSec = 0, String? note, DateTime? at}) {
    cravings.add(Craving(
      id: _id(),
      at: at ?? DateTime.now(),
      intensity: intensity,
      trigger: trigger,
      resisted: resisted,
      durationSec: durationSec,
      note: note,
    ));
    _changed();
    onRiskDataChanged?.call();
  }

  void deleteCraving(String id) {
    cravings.removeWhere((c) => c.id == id);
    _changed();
  }

  /// Records a slip. [resetClock] restarts the smoke-free timer (honest default),
  /// the longest streak is kept.
  void logSlip({int count = 1, String? trigger, String? note, bool resetClock = true}) {
    final now = DateTime.now();
    final p = profile;
    slips.add(Slip(id: _id(), at: now, count: count, trigger: trigger, note: note));
    if (p != null && resetClock) {
      p.bestStreakMs = max(p.bestStreakMs, elapsed.inMilliseconds);
      p.quitAt = now;
    }
    checkIns[dayKey(now)] = CheckIn(day: dayKey(now), smokeFree: false, mood: checkIns[dayKey(now)]?.mood, note: note);
    _changed();
    onRiskDataChanged?.call();
  }

  void deleteSlip(String id) {
    slips.removeWhere((s) => s.id == id);
    _changed();
  }

  void setCheckIn({required bool smokeFree, int? mood, String? note}) {
    final k = dayKey(DateTime.now());
    final old = checkIns[k];
    checkIns[k] = CheckIn(day: k, smokeFree: smokeFree, mood: mood ?? old?.mood, note: note ?? old?.note);
    _changed();
  }

  void upsertJournal(JournalEntry e) {
    final i = journal.indexWhere((x) => x.id == e.id);
    e.updated = DateTime.now();
    if (i >= 0) {
      journal[i] = e;
    } else {
      journal.add(e);
    }
    _changed();
  }

  void deleteJournal(String id) {
    journal.removeWhere((e) => e.id == id);
    _changed();
  }

  JournalEntry newJournalEntry() => JournalEntry(id: _id(), created: DateTime.now());

  void logSession(String sessionId, int seconds) {
    if (seconds < 20) return;
    sessionLogs.add(SessionLog(at: DateTime.now(), sessionId: sessionId, seconds: seconds));
    _changed();
  }

  void addCustomAffirmation(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    settings.customAffirmations.add(t);
    _changed();
  }

  void removeCustomAffirmation(int index) {
    if (index >= 0 && index < settings.customAffirmations.length) {
      settings.customAffirmations.removeAt(index);
      _changed();
    }
  }

  // ----------------------------------------------------------------- PIN

  static String _hash(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < 20000; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  void setPin(String pin) {
    final r = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    settings.pinSalt = salt;
    settings.pinHash = _hash(pin, salt);
    settings.lockOn = true;
    _changed();
  }

  bool verifyPin(String pin) {
    final s = settings;
    if (s.pinHash == null || s.pinSalt == null) return true;
    return _hash(pin, s.pinSalt!) == s.pinHash;
  }

  void clearPin() {
    settings
      ..lockOn = false
      ..pinHash = null
      ..pinSalt = null;
    _changed();
  }

  // ------------------------------------------------------ backup / restore

  String exportJson() => const JsonEncoder.withIndent('  ').convert(toJson(includeSecrets: false));

  /// Returns null on success or an error message.
  String? importJson(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map<String, dynamic> || j['app'] != 'breath_again') return 'This does not look like a Breath Again backup.';
      final keepPin = (settings.pinHash, settings.pinSalt, settings.lockOn);
      _fromJson(j);
      settings.pinHash = keepPin.$1;
      settings.pinSalt = keepPin.$2;
      settings.lockOn = keepPin.$3;
      _changed();
      return null;
    } catch (e) {
      return 'Could not read backup: $e';
    }
  }

  Future<void> wipeEverything() async {
    profile = null;
    settings = AppSettings();
    cravings.clear();
    slips.clear();
    checkIns.clear();
    journal.clear();
    sessionLogs.clear();
    _saveTimer?.cancel();
    final f = _file;
    if (f != null) {
      for (final x in [f, File('${f.path}.bak'), File('${f.path}.tmp')]) {
        try {
          if (await x.exists()) await x.delete();
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  // -------------------------------------------------- analytics for tracker

  /// Craving counts for the last [days] days, oldest first.
  List<MapEntry<DateTime, List<Craving>>> cravingsByDay(int days) {
    final today = DateTime.now();
    final out = <MapEntry<DateTime, List<Craving>>>[];
    for (var i = days - 1; i >= 0; i--) {
      final d = DateTime(today.year, today.month, today.day).subtract(Duration(days: i));
      final k = dayKey(d);
      out.add(MapEntry(d, cravings.where((c) => dayKey(c.at) == k).toList()));
    }
    return out;
  }

  Map<String, int> get triggerCounts {
    final m = <String, int>{};
    for (final c in cravings) {
      if (c.trigger != null && c.trigger!.isNotEmpty) m[c.trigger!] = (m[c.trigger!] ?? 0) + 1;
    }
    for (final s in slips) {
      if (s.trigger != null && s.trigger!.isNotEmpty) m[s.trigger!] = (m[s.trigger!] ?? 0) + 1;
    }
    return m;
  }

  /// The hours of day when cravings and slips cluster (empty until enough data).
  List<int> get riskHours => RiskInsights.riskHours(cravings, slips);

  List<int> get cravingsByHour {
    final h = List<int>.filled(24, 0);
    for (final c in cravings) {
      h[c.at.hour]++;
    }
    return h;
  }

  /// Status per calendar day: 0 = nothing, 1 = smoke-free, 2 = slip.
  int dayStatus(DateTime d) {
    final p = profile;
    if (p == null) return 0;
    final k = dayKey(d);
    if (slips.any((s) => dayKey(s.at) == k)) return 2;
    final c = checkIns[k];
    if (c != null) return c.smokeFree ? 1 : 2;
    final day = DateTime(d.year, d.month, d.day);
    final start = DateTime(p.firstQuitAt.year, p.firstQuitAt.month, p.firstQuitAt.day);
    final today = DateTime.now();
    if (!day.isBefore(start) && !day.isAfter(DateTime(today.year, today.month, today.day))) return 1;
    return 0;
  }
}

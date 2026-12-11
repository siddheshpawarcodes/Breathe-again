// Plain data classes. Everything serialises to JSON and is stored ONLY in the
// app's private sandbox on the device. Nothing here is ever sent anywhere.

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _dt(dynamic v, [DateTime? fallback]) =>
    v is String ? (DateTime.tryParse(v) ?? fallback ?? DateTime.now()) : (fallback ?? DateTime.now());

List<String> _strs(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];

class Profile {
  String name;
  DateTime quitAt; // start of the CURRENT smoke-free clock
  DateTime firstQuitAt; // very first quit moment (never changes)
  int cigsPerDay;
  int packSize;
  double packPrice;
  String currency;
  int yearsSmoked;
  List<String> reasons;
  List<String> triggers;
  int bestStreakMs; // longest finished streak, in ms
  Map<String, String> plans; // trigger -> "when this happens, I will..."
  String supportName; // someone to call in a craving
  String supportPhone;
  String quitline; // the user's own helpline number

  Profile({
    this.name = '',
    required this.quitAt,
    DateTime? firstQuitAt,
    this.cigsPerDay = 15,
    this.packSize = 20,
    this.packPrice = 10,
    this.currency = '₹',
    this.yearsSmoked = 5,
    List<String>? reasons,
    List<String>? triggers,
    this.bestStreakMs = 0,
    Map<String, String>? plans,
    this.supportName = '',
    this.supportPhone = '',
    this.quitline = '',
  })  : firstQuitAt = firstQuitAt ?? quitAt,
        reasons = reasons ?? [],
        triggers = triggers ?? [],
        plans = plans ?? {};

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        name: (j['name'] ?? '') as String,
        quitAt: _dt(j['quitAt']),
        firstQuitAt: _dt(j['firstQuitAt'], _dt(j['quitAt'])),
        cigsPerDay: (j['cigsPerDay'] ?? 15) as int,
        packSize: (j['packSize'] ?? 20) as int,
        packPrice: ((j['packPrice'] ?? 10) as num).toDouble(),
        currency: (j['currency'] ?? '₹') as String,
        yearsSmoked: (j['yearsSmoked'] ?? 5) as int,
        reasons: _strs(j['reasons']),
        triggers: _strs(j['triggers']),
        bestStreakMs: (j['bestStreakMs'] ?? 0) as int,
        plans: j['plans'] is Map ? {for (final e in (j['plans'] as Map).entries) e.key.toString(): e.value.toString()} : <String, String>{},
        supportName: (j['supportName'] ?? '') as String,
        supportPhone: (j['supportPhone'] ?? '') as String,
        quitline: (j['quitline'] ?? '') as String,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'quitAt': quitAt.toIso8601String(),
        'firstQuitAt': firstQuitAt.toIso8601String(),
        'cigsPerDay': cigsPerDay,
        'packSize': packSize,
        'packPrice': packPrice,
        'currency': currency,
        'yearsSmoked': yearsSmoked,
        'reasons': reasons,
        'triggers': triggers,
        'bestStreakMs': bestStreakMs,
        'plans': plans,
        'supportName': supportName,
        'supportPhone': supportPhone,
        'quitline': quitline,
      };
}

class Craving {
  final String id;
  final DateTime at;
  final int intensity; // 1-10
  final String? trigger;
  final bool resisted;
  final int durationSec;
  final String? note;
  Craving({required this.id, required this.at, required this.intensity, this.trigger, this.resisted = true, this.durationSec = 0, this.note});

  factory Craving.fromJson(Map<String, dynamic> j) => Craving(
        id: j['id'] as String,
        at: _dt(j['at']),
        intensity: (j['intensity'] ?? 5) as int,
        trigger: j['trigger'] as String?,
        resisted: (j['resisted'] ?? true) as bool,
        durationSec: (j['durationSec'] ?? 0) as int,
        note: j['note'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'intensity': intensity,
        'trigger': trigger,
        'resisted': resisted,
        'durationSec': durationSec,
        'note': note,
      };
}

class Slip {
  final String id;
  final DateTime at;
  final int count;
  final String? trigger;
  final String? note;
  Slip({required this.id, required this.at, this.count = 1, this.trigger, this.note});

  factory Slip.fromJson(Map<String, dynamic> j) => Slip(
        id: j['id'] as String,
        at: _dt(j['at']),
        count: (j['count'] ?? 1) as int,
        trigger: j['trigger'] as String?,
        note: j['note'] as String?,
      );

  Map<String, dynamic> toJson() => {'id': id, 'at': at.toIso8601String(), 'count': count, 'trigger': trigger, 'note': note};
}

class CheckIn {
  final String day;
  final bool smokeFree;
  final int? mood; // 1-5
  final String? note;
  CheckIn({required this.day, required this.smokeFree, this.mood, this.note});

  factory CheckIn.fromJson(Map<String, dynamic> j) => CheckIn(
        day: j['day'] as String,
        smokeFree: (j['smokeFree'] ?? true) as bool,
        mood: j['mood'] as int?,
        note: j['note'] as String?,
      );

  Map<String, dynamic> toJson() => {'day': day, 'smokeFree': smokeFree, 'mood': mood, 'note': note};
}

class JournalEntry {
  final String id;
  final DateTime created;
  DateTime updated;
  int mood; // 1-5
  String title;
  String body;
  List<String> tags;
  JournalEntry({
    required this.id,
    required this.created,
    DateTime? updated,
    this.mood = 3,
    this.title = '',
    this.body = '',
    List<String>? tags,
  })  : updated = updated ?? created,
        tags = tags ?? [];

  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
        id: j['id'] as String,
        created: _dt(j['created']),
        updated: _dt(j['updated'], _dt(j['created'])),
        mood: (j['mood'] ?? 3) as int,
        title: (j['title'] ?? '') as String,
        body: (j['body'] ?? '') as String,
        tags: _strs(j['tags']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'created': created.toIso8601String(),
        'updated': updated.toIso8601String(),
        'mood': mood,
        'title': title,
        'body': body,
        'tags': tags,
      };
}

class SessionLog {
  final DateTime at;
  final String sessionId;
  final int seconds;
  SessionLog({required this.at, required this.sessionId, required this.seconds});

  factory SessionLog.fromJson(Map<String, dynamic> j) =>
      SessionLog(at: _dt(j['at']), sessionId: (j['sessionId'] ?? '') as String, seconds: (j['seconds'] ?? 0) as int);

  Map<String, dynamic> toJson() => {'at': at.toIso8601String(), 'sessionId': sessionId, 'seconds': seconds};
}

class AppSettings {
  // audio
  bool voiceOn;
  double voiceRate; // 0.2 .. 0.7 (flutter_tts normalised)
  double voicePitch; // 0.7 .. 1.2
  double voiceVolume; // 0..1
  double ambientVolume; // 0..1
  String ambientId;
  String? voiceName;
  String? voiceLocale;
  bool subtitles;
  bool breathingGuide;
  int sceneSeconds;
  String sceneSet; // 'all' or a scene file stem

  // reminders
  bool remindersOn;
  int reminderHour;
  int reminderMinute;
  bool discreetNotifications;
  bool riskReminders; // nudge shortly before the user's learned risky hours

  // privacy
  bool lockOn;
  String? pinHash;
  String? pinSalt;
  int lockAfterSeconds;

  List<String> customAffirmations;
  bool onboarded;

  AppSettings({
    this.voiceOn = true,
    this.voiceRate = 0.40,
    this.voicePitch = 0.95,
    this.voiceVolume = 1.0,
    this.ambientVolume = 0.55,
    this.ambientId = 'pad',
    this.voiceName,
    this.voiceLocale,
    this.subtitles = true,
    this.breathingGuide = false,
    this.sceneSeconds = 16,
    this.sceneSet = 'all',
    this.remindersOn = false,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.discreetNotifications = true,
    this.riskReminders = false,
    this.lockOn = false,
    this.pinHash,
    this.pinSalt,
    this.lockAfterSeconds = 30,
    List<String>? customAffirmations,
    this.onboarded = false,
  }) : customAffirmations = customAffirmations ?? [];

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final d = AppSettings();
    double dbl(String k, double def) => (j[k] is num) ? (j[k] as num).toDouble() : def;
    return AppSettings(
      voiceOn: (j['voiceOn'] ?? d.voiceOn) as bool,
      voiceRate: dbl('voiceRate', d.voiceRate),
      voicePitch: dbl('voicePitch', d.voicePitch),
      voiceVolume: dbl('voiceVolume', d.voiceVolume),
      ambientVolume: dbl('ambientVolume', d.ambientVolume),
      ambientId: (j['ambientId'] ?? d.ambientId) as String,
      voiceName: j['voiceName'] as String?,
      voiceLocale: j['voiceLocale'] as String?,
      subtitles: (j['subtitles'] ?? d.subtitles) as bool,
      breathingGuide: (j['breathingGuide'] ?? d.breathingGuide) as bool,
      sceneSeconds: (j['sceneSeconds'] ?? d.sceneSeconds) as int,
      sceneSet: (j['sceneSet'] ?? d.sceneSet) as String,
      remindersOn: (j['remindersOn'] ?? false) as bool,
      reminderHour: (j['reminderHour'] ?? 9) as int,
      reminderMinute: (j['reminderMinute'] ?? 0) as int,
      discreetNotifications: (j['discreetNotifications'] ?? true) as bool,
      riskReminders: (j['riskReminders'] ?? false) as bool,
      lockOn: (j['lockOn'] ?? false) as bool,
      pinHash: j['pinHash'] as String?,
      pinSalt: j['pinSalt'] as String?,
      lockAfterSeconds: (j['lockAfterSeconds'] ?? 30) as int,
      customAffirmations: _strs(j['customAffirmations']),
      onboarded: (j['onboarded'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toJson() => {
        'voiceOn': voiceOn,
        'voiceRate': voiceRate,
        'voicePitch': voicePitch,
        'voiceVolume': voiceVolume,
        'ambientVolume': ambientVolume,
        'ambientId': ambientId,
        'voiceName': voiceName,
        'voiceLocale': voiceLocale,
        'subtitles': subtitles,
        'breathingGuide': breathingGuide,
        'sceneSeconds': sceneSeconds,
        'sceneSet': sceneSet,
        'remindersOn': remindersOn,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'discreetNotifications': discreetNotifications,
        'riskReminders': riskReminders,
        'lockOn': lockOn,
        'pinHash': pinHash,
        'pinSalt': pinSalt,
        'lockAfterSeconds': lockAfterSeconds,
        'customAffirmations': customAffirmations,
        'onboarded': onboarded,
      };
}

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'audio/ambient_synth.dart';
import 'audio/speech_engine.dart';
import 'content/content.dart';
import 'data/app_state.dart';
import 'screens/lock_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings/voice_page.dart';
import 'screens/shell.dart';
import 'services/notifier.dart';
import 'services/quick_launch.dart';
import 'theme/app_theme.dart';
import 'widgets/glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);

  final app = AppState();
  await app.load();
  final lib = await ContentLibrary.load();
  final engine = SpeechEngines.create();

  // Re-plan the "before a hard hour" reminders whenever a craving, slip or plan changes.
  app.onRiskDataChanged = () => unawaited(Notifier.sync(app, lib));
  unawaited(QuickLaunch.init());

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider<AppState>.value(value: app),
      Provider<ContentLibrary>.value(value: lib),
      Provider<SpeechEngine>.value(value: engine),
    ],
    child: const BreathAgainApp(),
  ));

  // Quiet background work after the first frame: build sounds, refresh reminders.
  unawaited(Future<void>.delayed(const Duration(seconds: 2), () async {
    await _preferTpcVoice(app, engine);
    if (app.hasProfile) {
      await Notifier.sync(app, lib);
      await AmbientSynth.warmUp();
      await engine.warmUp();
    }
  }));
}

class BreathAgainApp extends StatelessWidget {
  const BreathAgainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Breath Again',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      darkTheme: buildTheme(),
      builder: (context, child) => AppBackground(child: child ?? const SizedBox()),
      home: const _Root(),
    );
  }
}

/// Chooses onboarding / lock / app, and hides the screen contents in the app
/// switcher whenever the app is not in the foreground.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> with WidgetsBindingObserver {
  bool _locked = false;
  bool _cover = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final s = context.read<AppState>().settings;
    _locked = s.lockOn && s.pinHash != null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final app = context.read<AppState>();
    final lockOn = app.settings.lockOn && app.settings.pinHash != null;
    switch (state) {
      case AppLifecycleState.inactive:
        if (lockOn) setState(() => _cover = true);
        break;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
        if (lockOn) setState(() => _cover = true);
        app.saveNow();
        break;
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (lockOn && left != null && DateTime.now().difference(left).inSeconds >= app.settings.lockAfterSeconds) {
          _locked = true;
        }
        setState(() => _cover = false);
        break;
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget body;
    if (!app.ready) {
      body = const SizedBox();
    } else if (!app.hasProfile) {
      body = const OnboardingScreen();
    } else if (_locked && app.settings.lockOn) {
      body = LockScreen(app: app, onUnlocked: () => setState(() => _locked = false));
    } else {
      body = const Shell();
    }
    return Stack(fit: StackFit.expand, children: [
      body,
      if (_cover)
        Container(
          color: BA.navy,
          alignment: Alignment.center,
          child: Image.asset('assets/icon/icon.png', width: 96, height: 96, cacheWidth: 288),
        ),
    ]);
  }
}

/// On Android, start with the Google "tpc" voice if the phone has it and the
/// user has not chosen a voice yet. They can change it any time in Settings.
Future<void> _preferTpcVoice(AppState app, SpeechEngine engine) async {
  if (kIsWeb || !Platform.isAndroid) return;
  if (app.settings.voiceName != null) return;
  try {
    final voices = await engine.voices();
    final tpc = voices.where(VoicePage.isTpc).toList();
    if (tpc.isEmpty) return;
    final pick = tpc.firstWhere((v) => v.locale.toLowerCase().replaceAll('_', '-') == 'en-us', orElse: () => tpc.first);
    app.updateSettings((x) {
      x.voiceName = pick.name;
      x.voiceLocale = pick.locale;
    });
    await engine.setVoice(pick);
  } catch (_) {}
}

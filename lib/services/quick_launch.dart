import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

/// Long-press the app icon -> "Craving rescue". The request waits here until
/// the app is unlocked and the main screen is showing, then opens the rescue.
class QuickLaunch {
  static final ValueNotifier<bool> rescueRequested = ValueNotifier(false);
  static bool _started = false;

  static Future<void> init() async {
    if (_started || kIsWeb) return;
    _started = true;
    try {
      const qa = QuickActions();
      await qa.initialize((type) {
        if (type == 'rescue') rescueRequested.value = true;
      });
      await qa.setShortcutItems(const [ShortcutItem(type: 'rescue', localizedTitle: 'Craving rescue')]);
    } catch (e) {
      debugPrint('quick actions unavailable: $e');
    }
  }
}

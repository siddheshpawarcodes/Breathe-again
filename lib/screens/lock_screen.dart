import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';

/// PIN pad used both to unlock the app and to create a PIN.
class LockScreen extends StatefulWidget {
  final AppState app;
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.app, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _wrong = false;
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _digit(String d) {
    if (_pin.length >= 8) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += d;
      _wrong = false;
    });
    if (_pin.length >= 4) _check();
  }

  void _check() {
    if (widget.app.verifyPin(_pin)) {
      widget.onUnlocked();
      return;
    }
    if (_pin.length >= 8) _fail();
  }

  void _fail() {
    HapticFeedback.heavyImpact();
    _shake.forward(from: 0);
    setState(() {
      _wrong = true;
      _pin = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(children: [
            const Spacer(flex: 2),
            ClipRRect(borderRadius: BorderRadius.circular(22), child: Image.asset('assets/icon/icon.png', width: 84, height: 84, cacheWidth: 252)),
            const SizedBox(height: 18),
            Text('Breath Again', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(_wrong ? 'Not quite. Try again.' : 'Enter your PIN', style: TextStyle(color: _wrong ? BA.crimsonSoft : Colors.white70)),
            const SizedBox(height: 26),
            AnimatedBuilder(
              animation: _shake,
              builder: (_, child) => Transform.translate(offset: Offset(sin(_shake.value * pi * 6) * 16 * (1 - _shake.value), 0), child: child),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < (_pin.length < 4 ? 4 : _pin.length); i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? BA.greenSoft : Colors.transparent,
                      border: Border.all(color: _wrong ? BA.crimsonSoft : Colors.white54, width: 1.6),
                    ),
                  ),
              ]),
            ),
            const Spacer(),
            for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _key(d)]),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(
                  width: 96,
                  child: TextButton(
                    onPressed: _forgot,
                    child: const Text('Forgot?', style: TextStyle(color: Colors.white60, fontSize: 13)),
                  ),
                ),
                _key('0'),
                SizedBox(
                  width: 96,
                  child: IconButton(
                    onPressed: _pin.isEmpty ? null : () => setState(() => _pin = _pin.substring(0, _pin.length - 1)),
                    icon: const Icon(Icons.backspace_outlined, color: Colors.white70),
                  ),
                ),
              ]),
            ),
            const Spacer(),
          ]),
        ),
      ),
    );
  }

  Widget _key(String d) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GestureDetector(
        onTap: () => _digit(d),
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.10), border: Border.all(color: Colors.white.withValues(alpha: 0.22))),
              child: Text(d, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w300)),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _forgot() async {
    final ok = await confirm(
      context,
      title: 'Forgot your PIN?',
      message: 'There is no recovery, because nothing is stored anywhere except this phone. The only way back in is to erase all app data and start fresh.',
      yes: 'Erase everything',
      danger: true,
    );
    if (ok) {
      await widget.app.wipeEverything();
      widget.onUnlocked();
    }
  }
}

/// Two-step PIN creation dialog. Returns the new PIN or null.
Future<String?> showCreatePin(BuildContext context) async {
  String first = '';
  String entry = '';
  String? error;
  return showGlassSheet<String>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final confirming = first.isNotEmpty;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(confirming ? 'Confirm your PIN' : 'Create a PIN', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text('4 to 8 digits. It is stored only as a salted hash on this phone.', style: Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height: 16),
        TextField(
          key: ValueKey(confirming),
          autofocus: true,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => entry = v,
          decoration: InputDecoration(hintText: confirming ? 'Repeat PIN' : 'PIN', errorText: error, counterText: ''),
        ),
        const SizedBox(height: 16),
        GlassButton(
          label: confirming ? 'Save PIN' : 'Next',
          onPressed: () {
            if (entry.length < 4) {
              set(() => error = 'Use at least 4 digits');
              return;
            }
            if (!confirming) {
              set(() {
                first = entry;
                entry = '';
                error = null;
              });
            } else if (entry == first) {
              Navigator.pop(ctx, entry);
            } else {
              set(() {
                error = 'PINs did not match';
                first = '';
                entry = '';
              });
            }
          },
        ),
      ]);
    }),
  );
}

import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/quick_launch.dart';
import '../theme/app_theme.dart';
import 'rescue_screen.dart';
import 'home_screen.dart';
import 'journal_screen.dart';
import 'settings_screen.dart';
import 'tracker_screen.dart';
import 'train_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;

  @override
  void initState() {
    super.initState();
    QuickLaunch.rescueRequested.addListener(_openRescueIfAsked);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openRescueIfAsked());
  }

  @override
  void dispose() {
    QuickLaunch.rescueRequested.removeListener(_openRescueIfAsked);
    super.dispose();
  }

  void _openRescueIfAsked() {
    if (!mounted || !QuickLaunch.rescueRequested.value) return;
    QuickLaunch.rescueRequested.value = false;
    RescueScreen.open(context);
  }

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.graphic_eq_rounded, Icons.graphic_eq_rounded, 'Train'),
    (Icons.insights_rounded, Icons.insights_outlined, 'Track'),
    (Icons.menu_book_rounded, Icons.menu_book_outlined, 'Journal'),
    (Icons.tune_rounded, Icons.tune_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenTrain: () => setState(() => _i = 1)),
      const TrainScreen(),
      const TrackerScreen(),
      const JournalScreen(),
      const SettingsScreen(),
    ];
    // The bar sits BELOW the page (not floating over it), so cards and tiles
    // always end above it and never slide underneath.
    return Scaffold(
      body: IndexedStack(index: _i, children: pages),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
              child: Container(
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0.17), Colors.white.withValues(alpha: 0.07)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                ),
                child: Row(
                  children: [
                    for (var k = 0; k < _items.length; k++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _i = k),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(26),
                              color: _i == k ? BA.green.withValues(alpha: 0.42) : Colors.transparent,
                              border: _i == k ? Border.all(color: Colors.white.withValues(alpha: 0.3)) : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(_i == k ? _items[k].$1 : _items[k].$2, size: 23, color: _i == k ? Colors.white : Colors.white60),
                                const SizedBox(height: 2),
                                Text(_items[k].$3, style: TextStyle(fontSize: 10.5, fontWeight: _i == k ? FontWeight.w700 : FontWeight.w400, color: _i == k ? Colors.white : Colors.white60)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

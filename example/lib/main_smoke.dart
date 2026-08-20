// A scripted run for checking the native backends against a real window.
//
// The widget tests cover the resolution logic, but they cannot tell you whether
// the title actually reached the window manager. This one drives every path on
// a timer so the window title can be watched from outside the process:
//
//     flutter run -d linux -t lib/main_smoke.dart   # or macos, windows
//
// On Linux, with no display attached:
//
//     Xvfb :99 -screen 0 1280x900x24 &
//     flutter build linux --debug -t lib/main_smoke.dart
//     DISPLAY=:99 ./build/linux/x64/debug/bundle/window_title_example &
//     DISPLAY=:99 watch -n1 'xdotool search --name . | \
//         xargs -I{} xdotool getwindowname {}'
//
// Expected sequence:
//
//     Items · Demo
//     Item 7 · Demo                 (push)
//     00:00:00 · Item 7 · Demo      (timer starts)
//     00:00:04 · Items · Demo         (pop; the timer survives it)
//     Items · Demo                    (timer stops)
//     Overridden                            (hard override)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:window_title/window_title.dart';

final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();

void main() {
  WindowTitle.base = 'Demo';
  runApp(const SmokeApp());

  final ticker = WindowTitleTicker();

  Timer(const Duration(seconds: 3), () {
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const WindowTitle(
          title: 'Item 7',
          child: Scaffold(body: Center(child: Text('detail'))),
        ),
      ),
    );
  });
  Timer(const Duration(seconds: 6), ticker.start);
  Timer(const Duration(seconds: 10), () => nav.currentState!.pop());
  Timer(const Duration(seconds: 13), ticker.stop);
  Timer(const Duration(seconds: 16), () => WindowTitle.overrideTitle = 'Overridden');
}

class SmokeApp extends StatelessWidget {
  const SmokeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    // Deliberately null: MaterialApp's non-router constructor otherwise
    // defaults it to '' and blanks the title once at startup on the web.
    title: null,
    navigatorKey: nav,
    home: const WindowTitle(
      title: 'Items',
      child: Scaffold(body: Center(child: Text('list'))),
    ),
  );
}

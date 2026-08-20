import 'dart:async';

import 'package:flutter/widgets.dart';

import 'title_decoration.dart';
import 'window_title_controller.dart';

/// Formats [elapsed] as `hh:mm:ss` followed by the default separator.
///
/// Hours are not capped, so a nine-hour session reads `09:00:00`, and a
/// forty-hour one reads `40:00:00`.
String defaultElapsedTitle(Duration elapsed) {
  String two(int value) => value.toString().padLeft(2, '0');
  final Duration clamped = elapsed.isNegative ? Duration.zero : elapsed;
  return '${two(clamped.inHours)}:${two(clamped.inMinutes % 60)}'
      ':${two(clamped.inSeconds % 60)}$kDefaultTitleSeparator';
}

/// Keeps a value that changes over time in front of the window title.
///
/// This is the shape a stopwatch, an elapsed-time readout or a session clock
/// wants: something app-wide that stays visible no matter which screen is on
/// top, and that the user can still read from another browser tab.
///
/// ```dart
/// final ticker = WindowTitleTicker();
///
/// ticker.start();
/// ticker.stop();
/// ```
///
/// `My App` becomes `00:12:34 · Items · My App`, and the screen part keeps
/// updating underneath.
///
/// The details it takes care of:
///
/// * **Elapsed time comes from the clock, not from counting ticks.** Browsers
///   throttle timers in a background tab — to once a minute after five minutes
///   hidden — so ticks get skipped. A skipped tick here makes the display
///   coarser, never wrong.
/// * **Nothing rebuilds.** Each tick recomposes a few strings, and the platform
///   only hears about it when the composed title actually changed.
/// * **It slows down for assistive technology.** A title that changes every
///   second is auto-updating content under WCAG SC 2.2.2, and some screen
///   readers speak the document title when it changes. While the platform
///   reports accessible navigation — TalkBack, VoiceOver, Narrator, Orca — the
///   cadence drops to [accessibleInterval]. Pass null to opt out.
/// * **It is a prefix, not a replacement.** The title still has to say what
///   the page is; a bare `00:12:34` fails WCAG 2.4.2. Time trackers that ship
///   this feature all put the clock first and keep the app and page names
///   behind it.
class WindowTitleTicker {
  /// Creates a ticker. Nothing happens until [start] is called.
  WindowTitleTicker({
    this.builder = defaultElapsedTitle,
    this.interval = const Duration(seconds: 1),
    this.accessibleInterval = const Duration(minutes: 1),
    this.priority = 0,
    this.now = DateTime.now,
    WindowTitleController? controller,
  }) : assert(interval > Duration.zero, 'interval must be positive'),
       _controller = controller ?? WindowTitleController.instance;

  /// Turns the elapsed time into the text put in front of the title.
  ///
  /// Return null to contribute nothing for this tick. Defaults to
  /// [defaultElapsedTitle], which produces `'01:23:45 · '`.
  final String? Function(Duration elapsed) builder;

  /// How often [builder] is consulted. Defaults to one second.
  final Duration interval;

  /// The cadence used instead of [interval] while a screen reader is driving.
  ///
  /// Defaults to one minute. Set to null to always use [interval].
  final Duration? accessibleInterval;

  /// The priority of the decoration this ticker contributes.
  final int priority;

  /// Where the current time comes from.
  ///
  /// Defaults to [DateTime.now]. Override it to use `package:clock`, or to
  /// drive the ticker from a test's clock:
  ///
  /// ```dart
  /// WindowTitleTicker(now: tester.binding.clock.now)
  /// ```
  final DateTime Function() now;

  final WindowTitleController _controller;

  Timer? _timer;
  DateTime? _origin;
  WindowTitleDecorationEntry? _entry;
  _TickerObserver? _observer;

  /// Whether the ticker is running.
  bool get isRunning => _timer != null;

  /// Time since [start], including any `initialElapsed` it was given.
  ///
  /// [Duration.zero] while stopped.
  Duration get elapsed {
    final DateTime? origin = _origin;
    return origin == null ? Duration.zero : now().difference(origin);
  }

  /// The cadence currently in use.
  Duration get effectiveInterval {
    final Duration? accessible = accessibleInterval;
    if (accessible == null || !_accessibleNavigation) {
      return interval;
    }
    return accessible > interval ? accessible : interval;
  }

  /// Whether the user is navigating with a screen reader.
  ///
  /// Deliberately *not* `semanticsEnabled`, which only means something asked
  /// for the semantics tree. That is true on any Linux desktop with AT-SPI
  /// running, on Android with any accessibility service installed, and inside
  /// every `flutter_test` widget test — none of which imply a screen reader.
  /// Using it here would silently drop a one-second clock to one minute for a
  /// large share of users.
  bool get _accessibleNavigation => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .accessibleNavigation;

  /// Starts ticking, or restarts an already running ticker.
  ///
  /// Pass [initialElapsed] to resume a session that began earlier — after a
  /// restart, say — so the displayed time picks up where it left off.
  void start({Duration initialElapsed = Duration.zero}) {
    _origin = now().subtract(initialElapsed);
    _entry ??= _controller.addDecoration(
      WindowTitleDecoration(priority: priority),
    );
    if (_observer == null) {
      final observer = _TickerObserver(_handleAccessibilityChanged);
      _observer = observer;
      WidgetsBinding.instance.addObserver(observer);
    }
    _restartTimer();
    _tick();
  }

  /// Stops ticking and removes the decoration.
  ///
  /// The ticker can be started again afterwards.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _origin = null;
    _entry?.remove();
    _entry = null;
  }

  /// Stops the ticker and releases everything it holds.
  void dispose() {
    stop();
    final _TickerObserver? observer = _observer;
    if (observer != null) {
      _observer = null;
      WidgetsBinding.instance.removeObserver(observer);
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(effectiveInterval, (_) => _tick());
  }

  void _handleAccessibilityChanged() {
    if (isRunning) {
      _restartTimer();
      _tick();
    }
  }

  void _tick() {
    final WindowTitleDecorationEntry? entry = _entry;
    if (entry == null) {
      return;
    }
    entry.decoration = WindowTitleDecoration(
      prefix: builder(elapsed),
      priority: priority,
    );
  }
}


/// Relays [WidgetsBindingObserver.didChangeAccessibilityFeatures] to a ticker.
class _TickerObserver extends WidgetsBindingObserver {
  _TickerObserver(this._onChanged);

  final VoidCallback _onChanged;

  @override
  void didChangeAccessibilityFeatures() => _onChanged();
}

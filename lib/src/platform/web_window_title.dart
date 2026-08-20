import 'dart:async';

import 'package:web/web.dart' as web;

import 'window_title_platform.dart';

/// Sets `document.title`.
///
/// This deliberately does *not* go through
/// `SystemChrome.setApplicationSwitcherDescription`, which Flutter's built-in
/// `Title` widget uses. On the web that engine handler also rewrites the
/// `<meta name="theme-color">` tag — defaulting it to opaque black when no
/// colour is supplied — which is a surprising side effect for something that
/// only means to change the tab title.
class WebWindowTitle extends WindowTitlePlatform {
  /// Creates the web implementation.
  ///
  /// [deferUntilAfterNavigation] exists because of how browsers assign titles
  /// to session-history entries; see [setTitle]. Turn it off only if you write
  /// the title from somewhere that is already correctly ordered.
  WebWindowTitle({this.deferUntilAfterNavigation = true});

  /// Whether the write waits for the current event-loop task to finish.
  final bool deferUntilAfterNavigation;

  String? _pending;
  bool _scheduled = false;

  /// Writes [title] to `document.title`, one task late by default.
  ///
  /// The delay matters. `history.pushState()` takes a title argument that every
  /// browser ignores — the spec IDL calls it `unused` — and instead the new
  /// history entry is born carrying whatever `document.title` was at the moment
  /// of the push. Blink, Gecko and WebKit all behave this way.
  ///
  /// Flutter reports a route change to the browser from a post-frame callback,
  /// and the engine then hops through a few microtasks before actually calling
  /// `pushState`, all within one event-loop task. Writing the new title
  /// straight away therefore renames *the entry the user is leaving*, and the
  /// new entry inherits that same wrong title — the back-button's long-press
  /// menu ends up showing the destination twice.
  ///
  /// Waiting for the next task puts the write after the push, where it belongs.
  /// The lag is well under a millisecond, and repeated writes within one task
  /// collapse into a single DOM assignment.
  @override
  void setTitle(String title) {
    if (!deferUntilAfterNavigation) {
      web.document.title = title;
      return;
    }
    _pending = title;
    if (_scheduled) {
      return;
    }
    _scheduled = true;
    Timer.run(() {
      _scheduled = false;
      final String? pending = _pending;
      _pending = null;
      if (pending != null) {
        web.document.title = pending;
      }
    });
  }
}

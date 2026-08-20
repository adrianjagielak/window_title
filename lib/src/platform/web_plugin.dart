import 'package:flutter_web_plugins/flutter_web_plugins.dart';

import 'web_window_title.dart';
import 'window_title_platform.dart';

/// Web plugin registrant.
///
/// `window_title` picks its web implementation through a conditional import,
/// so it works even when plugin registration has not run (for example under
/// `flutter test --platform chrome`). This class exists so that the Flutter
/// tool and pub.dev both see the package as supporting the web, and it simply
/// re-asserts the same implementation.
class WindowTitleWeb {
  /// Registers the web implementation.
  static void registerWith(Registrar registrar) {
    WindowTitlePlatform.instance = WebWindowTitle();
  }
}

import 'web_window_title.dart';
import 'window_title_platform.dart';

/// Used on the web: the title is written directly to `document.title`.
WindowTitlePlatform createDefaultPlatform() => WebWindowTitle();

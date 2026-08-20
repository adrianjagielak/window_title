import 'window_title_platform.dart';

/// Fallback used on platforms that have neither `dart:io` nor `dart:js_interop`.
WindowTitlePlatform createDefaultPlatform() => const NoopWindowTitlePlatform();

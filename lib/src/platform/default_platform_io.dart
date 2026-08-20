import 'method_channel_window_title.dart';
import 'window_title_platform.dart';

/// Used on every non-web target: the work happens in the plugin's native code.
WindowTitlePlatform createDefaultPlatform() => MethodChannelWindowTitle();

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'window_title_platform.dart';

/// The [MethodChannel] `window_title` talks to its native code over.
@visibleForTesting
const MethodChannel windowTitleMethodChannel = MethodChannel('window_title');

/// Forwards the title to the plugin's Android, iOS, macOS, Windows or Linux
/// implementation.
class MethodChannelWindowTitle extends WindowTitlePlatform {
  /// Creates the default native implementation.
  MethodChannelWindowTitle({MethodChannel? channel})
    : _channel = channel ?? windowTitleMethodChannel;

  final MethodChannel _channel;

  bool _warnedAboutMissingPlugin = false;

  @override
  void setTitle(String title) {
    // Deliberately not awaited: setting a window title is fire-and-forget, and
    // callers (including the per-frame resolver) must never be blocked on it.
    _channel.invokeMethod<void>('setTitle', <String, Object?>{'title': title}).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      if (error is MissingPluginException) {
        // The plugin is not registered. This happens in unit tests and on
        // embedders that do not bundle the native side. Warn once, then stay
        // quiet: a missing title must never take an app down.
        if (!_warnedAboutMissingPlugin) {
          _warnedAboutMissingPlugin = true;
          assert(() {
            debugPrint(
              'window_title: the native plugin is not registered, so window '
              'titles will not be applied. If you see this in a test this is '
              'expected; assign WindowTitlePlatform.instance to a fake to '
              'observe titles instead.',
            );
            return true;
          }());
        }
        return;
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'window_title',
          context: ErrorDescription('while setting the window title'),
        ),
      );
    });
  }
}

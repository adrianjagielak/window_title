// Copyright (c) 2026 window_title authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

import 'default_platform_stub.dart'
    if (dart.library.io) 'default_platform_io.dart'
    if (dart.library.js_interop) 'default_platform_web.dart' as impl;

/// The interface that platform implementations of `window_title` must
/// implement.
///
/// The correct implementation is selected automatically:
///
/// * on the web, the title is written straight to `document.title`;
/// * on Android, iOS, macOS, Windows and Linux, the title is forwarded to the
///   plugin's native code over a [MethodChannel];
/// * everywhere else (for example in a plain Dart VM unit test) a no-op
///   implementation is used.
///
/// Tests can substitute their own implementation by assigning to [instance].
abstract class WindowTitlePlatform {
  /// Allows subclasses to be `const`.
  const WindowTitlePlatform();

  /// The implementation currently in use.
  ///
  /// Assign to it to substitute your own, which is mostly useful in tests:
  ///
  /// ```dart
  /// WindowTitlePlatform.instance = FakeWindowTitlePlatform();
  /// addTearDown(WindowTitlePlatform.resetInstance);
  /// ```
  static WindowTitlePlatform instance = impl.createDefaultPlatform();

  /// Restores the implementation that is selected automatically for the
  /// current platform.
  @visibleForTesting
  static void resetInstance() => instance = impl.createDefaultPlatform();

  /// Pushes [title] to the operating system.
  ///
  /// Implementations must be cheap and must not throw; `window_title` calls
  /// this at most once per frame and only when the title actually changed.
  void setTitle(String title);
}

/// A [WindowTitlePlatform] that does nothing.
///
/// Used on platforms without any notion of a window or app title.
class NoopWindowTitlePlatform extends WindowTitlePlatform {
  /// Creates a no-op implementation.
  const NoopWindowTitlePlatform();

  @override
  void setTitle(String title) {}
}

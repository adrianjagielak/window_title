import 'package:flutter/foundation.dart';

/// A global modification applied on top of the title composed from the widget
/// tree.
///
/// Decorations are the right tool for app-wide, transient state that should be
/// visible no matter which screen the user is on — an unread badge, a
/// "recording" marker, an offline indicator, an elapsed clock.
///
/// ```dart
/// final handle = WindowTitle.addDecoration(
///   const WindowTitleDecoration(prefix: '(1) '),
/// );
///
/// // Updating is cheap — no widget rebuilds are involved:
/// handle.decoration = WindowTitleDecoration(prefix: '($unread) ');
///
/// // And when it no longer applies:
/// handle.remove();
/// ```
@immutable
class WindowTitleDecoration {
  /// Creates a decoration.
  const WindowTitleDecoration({
    this.prefix,
    this.suffix,
    this.overrideTitle,
    this.priority = 0,
  });

  /// Text prepended to the composed title.
  final String? prefix;

  /// Text appended to the composed title.
  final String? suffix;

  /// Replaces the title composed from the widget tree entirely.
  ///
  /// [prefix] and [suffix] of *all* decorations still apply on top, so a
  /// running timer stays visible even while something else overrides the body.
  final String? overrideTitle;

  /// Decorations are applied from highest to lowest priority.
  ///
  /// Prefixes and suffixes of equal priority are applied in the order the
  /// decorations were added. The highest-priority non-null [overrideTitle] wins.
  final int priority;

  /// Returns a copy of this decoration with the given fields replaced.
  WindowTitleDecoration copyWith({
    String? prefix,
    String? suffix,
    String? overrideTitle,
    int? priority,
  }) => WindowTitleDecoration(
    prefix: prefix ?? this.prefix,
    suffix: suffix ?? this.suffix,
    overrideTitle: overrideTitle ?? this.overrideTitle,
    priority: priority ?? this.priority,
  );

  @override
  bool operator ==(Object other) =>
      other is WindowTitleDecoration &&
      other.prefix == prefix &&
      other.suffix == suffix &&
      other.overrideTitle == overrideTitle &&
      other.priority == priority;

  @override
  int get hashCode => Object.hash(prefix, suffix, overrideTitle, priority);

  @override
  String toString() =>
      'WindowTitleDecoration(prefix: $prefix, suffix: $suffix, '
      'overrideTitle: $overrideTitle, priority: $priority)';
}

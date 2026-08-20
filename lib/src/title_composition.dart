import 'package:flutter/foundation.dart';

/// Builds the body of the window title from an ordered list of segments.
///
/// Assign one to `WindowTitle.composer` to replace the default
/// "join the segments with a separator" behaviour.
typedef TitleComposer = String Function(TitleComposition composition);

/// A snapshot of everything that went into the current window title.
///
/// Obtained from `WindowTitle.debugComposition()`, and handed to a custom
/// [TitleComposer].
@immutable
class TitleComposition {
  /// Creates a composition snapshot.
  const TitleComposition({
    required this.segments,
    required this.separator,
    this.overrideTitle,
    this.prefix = '',
    this.suffix = '',
  });

  /// The title segments, most specific first.
  ///
  /// For an app whose root declares `WindowTitle(title: 'My App')`, whose
  /// list screen declares `WindowTitle(title: 'Items')` and whose open dialog
  /// declares `WindowTitle(title: 'Item 7')`, this is
  /// `['Item 7', 'Items', 'My App']`.
  ///
  /// Empty when nothing contributes a title at all.
  final List<String> segments;

  /// The string used to join [segments].
  final String separator;

  /// A hard override; when non-null the [segments] are ignored entirely.
  final String? overrideTitle;

  /// Text prepended to the composed body.
  final String prefix;

  /// Text appended to the composed body.
  final String suffix;

  /// [segments] joined by [separator], or [overrideTitle] when one is set.
  ///
  /// Does not include [prefix] or [suffix]; see [title] for the final value.
  String get body => overrideTitle ?? segments.join(separator);

  /// The final title, exactly as handed to the platform.
  String get title => '$prefix$body$suffix';

  @override
  String toString() =>
      'TitleComposition(title: "$title", segments: $segments, '
      'separator: "$separator", overrideTitle: $overrideTitle, prefix: "$prefix", '
      'suffix: "$suffix")';
}

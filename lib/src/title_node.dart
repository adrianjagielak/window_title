import 'package:flutter/foundation.dart';

/// One title contribution from the widget tree.
///
/// A [TitleNode] is created by every mounted `WindowTitle` widget and used as
/// the annotation value of an `AnnotatedRegion<TitleNode>`, which is how
/// `window_title` learns the paint order — and therefore the visibility and
/// stacking — of the title widgets in the tree.
///
/// The object identity is stable for the lifetime of the widget's [State], so
/// changing [title] never dirties paint.
@internal
class TitleNode {
  /// Creates a node below [parent].
  TitleNode({required this.parent, required this.sequence})
    : depth = (parent?.depth ?? 0) + 1;

  /// The nearest enclosing node in the *widget tree*.
  ///
  /// Note that a route (a dialog, a pushed page) is a child of the [Navigator],
  /// not of the widget that pushed it, so a dialog's parent is whatever node
  /// encloses the [Navigator] — usually the app-level one.
  final TitleNode? parent;

  /// Registration order; later registrations win ties.
  final int sequence;

  /// The number of nodes from the root of the chain down to this one.
  final int depth;

  /// The title contributed by this node. May be empty.
  String title = '';

  /// Whether the widget wraps content of its own.
  ///
  /// A node with content is exactly as visible as that content. A node without
  /// content paints nothing to be seen, so it borrows the visibility of the
  /// node enclosing it — which is what lets a bare `WindowTitle(title: …)`
  /// keep working inside a list that has scrolled it out of view.
  bool hasContent = false;

  /// Whether ancestors of this node contribute segments.
  bool standalone = false;

  @override
  String toString() =>
      'TitleNode("$title", depth: $depth, seq: $sequence'
      '${hasContent ? '' : ', childless'}'
      '${standalone ? ', standalone' : ''})';
}

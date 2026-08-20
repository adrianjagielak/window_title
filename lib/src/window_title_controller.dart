import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'platform/window_title_platform.dart';
import 'title_composition.dart';
import 'title_decoration.dart';
import 'title_node.dart';

/// The default string used to join title segments.
///
/// A middle dot reads well in a narrow browser tab, survives every font we are
/// likely to meet, and — unlike a hyphen — is unlikely to appear inside the
/// segments themselves.
const String kDefaultTitleSeparator = ' · ';

/// The engine behind `WindowTitle`.
///
/// Everything here is internal; the public surface is the `WindowTitle` class.
@internal
class WindowTitleController {
  /// Creates an independent controller. Useful in tests.
  WindowTitleController();

  /// The controller used by the static `WindowTitle` API.
  static final WindowTitleController instance = WindowTitleController();

  // ── Registry ──────────────────────────────────────────────────────────────

  final Set<TitleNode> _nodes = <TitleNode>{};
  int _nextSequence = 0;

  /// All currently mounted nodes, in registration order.
  Iterable<TitleNode> get nodes => _nodes;

  /// Creates and registers a node below [parent].
  ///
  /// Only ever called from a mounted widget, so the bindings are guaranteed to
  /// be initialised by the time this runs.
  TitleNode registerNode({required TitleNode? parent}) {
    final node = TitleNode(parent: parent, sequence: _nextSequence++);
    _nodes.add(node);
    _ensureFrameHook();
    scheduleFlush();
    return node;
  }

  /// Removes a node registered with [registerNode].
  void unregisterNode(TitleNode node) {
    if (_nodes.remove(node)) {
      scheduleFlush();
    }
  }

  // ── Imperative state ──────────────────────────────────────────────────────

  String _base = '';

  /// The app-level title, always the last segment.
  String get base => _base;
  set base(String value) {
    if (_base == value) {
      return;
    }
    _base = value;
    scheduleFlush();
  }

  String _prefix = '';

  /// Text prepended to every title, outside any decoration.
  String get prefix => _prefix;
  set prefix(String value) {
    if (_prefix == value) {
      return;
    }
    _prefix = value;
    scheduleFlush();
  }

  String _suffix = '';

  /// Text appended to every title, outside any decoration.
  String get suffix => _suffix;
  set suffix(String value) {
    if (_suffix == value) {
      return;
    }
    _suffix = value;
    scheduleFlush();
  }

  String? _override;

  /// Replaces the composed body outright. Decorations still wrap it.
  String? get overrideTitle => _override;
  set overrideTitle(String? value) {
    if (_override == value) {
      return;
    }
    _override = value;
    scheduleFlush();
  }

  String _separator = kDefaultTitleSeparator;

  /// The string used to join segments.
  String get separator => _separator;
  set separator(String value) {
    if (_separator == value) {
      return;
    }
    _separator = value;
    scheduleFlush();
  }

  int? _maxSegments;

  /// The maximum number of segments to keep, counted from the most specific.
  int? get maxSegments => _maxSegments;
  set maxSegments(int? value) {
    assert(value == null || value > 0, 'maxSegments must be positive or null');
    if (_maxSegments == value) {
      return;
    }
    _maxSegments = value;
    scheduleFlush();
  }

  TitleComposer? _composer;

  /// Replaces the default segment-joining logic.
  TitleComposer? get composer => _composer;
  set composer(TitleComposer? value) {
    if (_composer == value) {
      return;
    }
    _composer = value;
    scheduleFlush();
  }

  // ── Decorations ───────────────────────────────────────────────────────────

  final List<WindowTitleDecorationEntry> _decorations =
      <WindowTitleDecorationEntry>[];

  /// Adds a decoration and returns the entry that owns it.
  WindowTitleDecorationEntry addDecoration(WindowTitleDecoration decoration) {
    final entry = WindowTitleDecorationEntry._(
      this,
      decoration,
      _nextSequence++,
    );
    _decorations.add(entry);
    scheduleFlush();
    return entry;
  }

  void _removeDecoration(WindowTitleDecorationEntry entry) {
    if (_decorations.remove(entry)) {
      scheduleFlush();
    }
  }

  // ── Output ────────────────────────────────────────────────────────────────

  final ValueNotifier<String> _current = ValueNotifier<String>('');

  /// The value most recently handed to the platform.
  ValueListenable<String> get current => _current;

  bool _hasPushed = false;

  /// Whether a title has ever been handed to the platform.
  bool get hasPushed => _hasPushed;

  // ── Scheduling ────────────────────────────────────────────────────────────

  bool _frameHookInstalled = false;
  bool _flushScheduled = false;

  void _ensureFrameHook() {
    if (_frameHookInstalled) {
      return;
    }
    _frameHookInstalled = true;
    // Persistent frame callbacks run right after the rendering pipeline has
    // been flushed, so the layer tree — and therefore the paint order the
    // resolver depends on — is up to date. This does *not* schedule frames of
    // its own; it only observes the ones the app already produces. Resolving
    // costs a few microseconds, well under a thousandth of a frame budget.
    SchedulerBinding.instance.addPersistentFrameCallback((_) => flush());
  }

  /// Recomputes the title after the current microtask completes.
  ///
  /// Coalesces any number of changes made in the same turn of the event loop
  /// into a single platform call, and — importantly for a ticking clock —
  /// updates the title even while the app is idle and producing no frames.
  void scheduleFlush() {
    if (_flushScheduled) {
      return;
    }
    _flushScheduled = true;
    scheduleMicrotask(() {
      _flushScheduled = false;
      flush();
    });
  }

  /// Recomputes the title immediately and pushes it if it changed.
  void flush() {
    final String title = compose().title;
    if (title.isEmpty && !_hasPushed) {
      // Stay inert until the app actually asks for a title, so that merely
      // depending on this package never wipes the title baked into index.html
      // or into the desktop runner.
      return;
    }
    if (_hasPushed && title == _current.value) {
      return;
    }
    _hasPushed = true;
    _current.value = title;
    WindowTitlePlatform.instance.setTitle(title);
  }

  // ── Composition ───────────────────────────────────────────────────────────

  /// Builds the current composition without touching the platform.
  TitleComposition compose() {
    final List<String> segments = resolveSegments();

    var prefix = _prefix;
    var suffix = _suffix;
    String? overrideTitle = _override;
    if (_decorations.isNotEmpty) {
      final sorted = List<WindowTitleDecorationEntry>.of(_decorations)
        ..sort(
          (a, b) => a.decoration.priority != b.decoration.priority
              ? b.decoration.priority.compareTo(a.decoration.priority)
              : a._sequence.compareTo(b._sequence),
        );
      for (final entry in sorted) {
        final WindowTitleDecoration decoration = entry.decoration;
        if (decoration.prefix != null) {
          prefix += decoration.prefix!;
        }
        if (decoration.suffix != null) {
          suffix = decoration.suffix! + suffix;
        }
        overrideTitle ??= decoration.overrideTitle;
      }
    }

    final composition = TitleComposition(
      segments: List<String>.unmodifiable(segments),
      separator: _separator,
      overrideTitle: overrideTitle,
      prefix: prefix,
      suffix: suffix,
    );

    final TitleComposer? composer = _composer;
    if (composer == null) {
      return composition;
    }
    // A custom composer produces the body; decorations still wrap it.
    return TitleComposition(
      segments: composition.segments,
      separator: composition.separator,
      overrideTitle: composer(composition),
      prefix: prefix,
      suffix: suffix,
    );
  }

  /// The ordered, de-duplicated title segments, most specific first.
  List<String> resolveSegments() {
    final TitleNode? winner = resolveWinner();

    final segments = <String>[];
    for (TitleNode? node = winner; node != null; node = node.parent) {
      if (node.title.isNotEmpty) {
        segments.add(node.title);
      }
      if (node.standalone) {
        break;
      }
    }
    if (_base.isNotEmpty) {
      segments.add(_base);
    }

    // Collapse repeats, which show up naturally when an app sets both `base`
    // and a root `WindowTitle` with the same text.
    for (var i = segments.length - 1; i > 0; i--) {
      if (segments[i] == segments[i - 1]) {
        segments.removeAt(i);
      }
    }

    final int? max = _maxSegments;
    if (max != null && segments.length > max) {
      segments.removeRange(max, segments.length);
    }
    return segments;
  }

  /// Picks the node whose chain describes what the user is currently looking
  /// at.
  ///
  /// The ranking is, in order:
  ///
  /// 1. **Visibility and stacking.** Every node painted in the last frame gets
  ///    a rank, front to back, taken straight from the layer tree. A node that
  ///    was not painted inherits the rank of its nearest painted ancestor, so a
  ///    node hidden only because a viewport culled it still counts, while a
  ///    node inside an off-stage branch — an inactive `StatefulShellRoute`
  ///    branch, or a route covered by an opaque one — does not compete at all.
  /// 2. **Depth.** Among equally ranked nodes the deepest wins, so a dialog
  ///    that refines its screen's title beats the screen.
  /// 3. **Registration order.** Later wins, breaking ties between siblings.
  ///
  /// Returns null when nothing is registered.
  TitleNode? resolveWinner() {
    if (_nodes.isEmpty) {
      return null;
    }

    final Map<TitleNode, int> paintRank = _paintRanks();

    TitleNode? best;
    var bestRank = 0;
    var bestDepth = 0;
    var bestSequence = 0;

    for (final TitleNode node in _nodes) {
      final int? rank = _visibilityRank(node, paintRank);
      if (rank == null) {
        continue;
      }
      if (best == null ||
          rank < bestRank ||
          (rank == bestRank &&
              (node.depth > bestDepth ||
                  (node.depth == bestDepth && node.sequence > bestSequence)))) {
        best = node;
        bestRank = rank;
        bestDepth = node.depth;
        bestSequence = node.sequence;
      }
    }
    return best;
  }

  /// How far forward [node] is, or null when it is not on screen at all.
  ///
  /// A node that was painted has its own rank. A node that was not painted is
  /// on screen only if it has no content of its own — a bare
  /// `WindowTitle(title: …)` marker — in which case it takes the rank of the
  /// nearest enclosing node that is. That is what separates the two ways a
  /// node can go unpainted: a marker culled by a viewport still belongs to the
  /// screen around it, while a `WindowTitle` wrapping a route that has gone
  /// off-stage is simply not being looked at.
  ///
  /// Before the first frame nothing has a rank, so everything ties at zero and
  /// depth decides.
  int? _visibilityRank(TitleNode node, Map<TitleNode, int> paintRank) {
    if (paintRank.isEmpty) {
      return 0;
    }
    for (TitleNode? current = node; current != null; current = current.parent) {
      final int? rank = paintRank[current];
      if (rank != null) {
        return rank;
      }
      if (current.hasContent) {
        return null;
      }
    }
    return null;
  }

  /// Front-to-back paint order of the nodes drawn in the most recent frame.
  ///
  /// Empty before the first frame, which is exactly when the depth-based
  /// fallback in [resolveWinner] takes over.
  Map<TitleNode, int> _paintRanks() {
    final ranks = <TitleNode, int>{};
    var index = 0;
    for (final RenderView view in RendererBinding.instance.renderViews) {
      // Reading the root layer is exactly how the framework resolves
      // AnnotatedRegions itself: RenderView._updateSystemChrome calls
      // `layer!.find<SystemUiOverlayStyle>(...)` on every composited frame.
      // `RenderObject.debugLayer` is null in release builds, so a package has
      // no other way to do the same thing.
      // ignore: invalid_use_of_protected_member
      final ContainerLayer? layer = view.layer;
      if (layer == null) {
        continue;
      }
      final AnnotationResult<TitleNode> result = layer
          .findAllAnnotations<TitleNode>(Offset.zero);
      for (final AnnotationEntry<TitleNode> entry in result.entries) {
        ranks.putIfAbsent(entry.annotation, () => index++);
      }
    }
    return ranks;
  }

  // ── Testing ───────────────────────────────────────────────────────────────

  /// Restores this controller to its initial state.
  ///
  /// The per-frame hook, once installed, stays installed; it is inert while no
  /// nodes are registered.
  void reset() {
    _nodes.clear();
    for (final entry in List<WindowTitleDecorationEntry>.of(_decorations)) {
      entry._attached = false;
    }
    _decorations.clear();
    _base = '';
    _prefix = '';
    _suffix = '';
    _override = null;
    _separator = kDefaultTitleSeparator;
    _maxSegments = null;
    _composer = null;
    _hasPushed = false;
    _current.value = '';
  }
}

/// A live handle to a decoration added with `WindowTitle.addDecoration`.
class WindowTitleDecorationEntry {
  WindowTitleDecorationEntry._(
    this._controller,
    this._decoration,
    this._sequence,
  );

  final WindowTitleController _controller;
  final int _sequence;
  WindowTitleDecoration _decoration;
  bool _attached = true;

  /// The decoration this entry currently contributes.
  WindowTitleDecoration get decoration => _decoration;

  /// Replaces the decoration.
  ///
  /// This is the cheap path used by ticking clocks: no widget rebuilds, no
  /// layout and no paint — just a recomposition of a handful of strings.
  set decoration(WindowTitleDecoration value) {
    if (_decoration == value) {
      return;
    }
    _decoration = value;
    if (_attached) {
      _controller.scheduleFlush();
    }
  }

  /// Whether this decoration is still applied.
  bool get isAttached => _attached;

  /// Removes the decoration. Calling this more than once is harmless.
  void remove() {
    if (!_attached) {
      return;
    }
    _attached = false;
    _controller._removeDecoration(this);
  }

  @override
  String toString() => 'WindowTitleDecorationEntry($_decoration)';
}

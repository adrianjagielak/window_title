import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../title_composition.dart';
import '../title_decoration.dart';
import '../title_node.dart';
import '../window_title_controller.dart';

/// Sets the window, tab or app-switcher title while it is in the tree, and
/// gives access to the package's global title state.
///
/// ## As a widget
///
/// Wrap a screen — or anything else — and the title follows the tree:
///
/// ```dart
/// WindowTitle(
///   title: 'Settings',
///   child: SettingsScreen(),
/// )
/// ```
///
/// Unlike Flutter's built-in `Title` widget, several of these may be alive at
/// once. The one the user is actually looking at wins, and the titles of its
/// ancestors become the segments behind it, most specific first:
///
/// ```dart
/// WindowTitle(                     // 'My App'
///   title: 'My App',
///   child: MaterialApp(
///     home: WindowTitle(           // 'Items · My App'
///       title: 'Items',
///       child: ItemsScreen(),      // pushes a details route:
///     ),                           // 'Item 7 · My App'
///   ),
/// )
/// ```
///
/// Pushing a route updates the title; popping it puts the previous one back.
/// Nothing needs to be wired up: the winner is derived from what was actually
/// painted in the last frame, so off-stage routes, inactive
/// `StatefulShellRoute` branches and hidden tabs never fight for the title.
///
/// It also works deep inside a subtree, which is how a screen refines its own
/// title once its data arrives:
///
/// ```dart
/// // Deeper in the screen, once the data has arrived.
/// WindowTitle(title: item.name)
/// ```
///
/// With no [child] the widget takes up no space, so it can be dropped into a
/// [Column], a [Stack] or a builder without disturbing the layout.
///
/// ## Without widgets
///
/// The same title can be driven imperatively, which is all some apps need:
///
/// ```dart
/// setWindowTitle('My App');
/// ```
///
/// See also:
///
///  * [WindowTitle.base], the app-level title used as the final segment.
///  * [WindowTitle.prefix], for an unread badge or any app-wide marker.
///  * [WindowTitle.overrideTitle], to bypass composition entirely.
class WindowTitle extends StatefulWidget {
  /// Creates a widget that contributes [title] while it is mounted.
  const WindowTitle({
    super.key,
    required this.title,
    this.child,
    this.standalone = false,
  });

  /// The title contributed by this widget.
  ///
  /// An empty string contributes nothing, which is a convenient way to say
  /// "not known yet" while data loads: the enclosing titles keep showing.
  final String title;

  /// The widget below this one in the tree.
  ///
  /// May be null, in which case this widget occupies no space.
  final Widget? child;

  /// Whether the titles of enclosing [WindowTitle] widgets are dropped.
  ///
  /// With the default of false the title composes into a breadcrumb —
  /// `'Item 7 · Items · My App'`. With true, only this title and
  /// [WindowTitle.base] survive — `'Item 7 · My App'`.
  final bool standalone;

  // ───────────────────────────────────────────────────────────── static API ──

  static WindowTitleController get _controller => WindowTitleController.instance;

  /// The app-level title.
  ///
  /// It is always the last segment, so it reads as the app's name:
  /// `'Items · My App'`. When nothing else contributes, it is the whole
  /// title. Setting it is the cheapest possible way to name a window.
  ///
  /// Prefer setting this once, in `main()`:
  ///
  /// ```dart
  /// void main() {
  ///   WindowTitle.base = 'My App';
  ///   runApp(const MyApp());
  /// }
  /// ```
  static String get base => _controller.base;
  static set base(String value) => _controller.base = value;

  /// Text put in front of every title.
  ///
  /// This is the right place for app-wide, transient state — an unread count,
  /// a recording indicator, an offline marker — because it survives every
  /// navigation:
  ///
  /// ```dart
  /// WindowTitle.prefix = unread > 0 ? '($unread) ' : '';
  /// ```
  ///
  /// Assigning the same value again costs nothing, and a change never rebuilds
  /// a single widget. For elapsed time specifically, [WindowTitleTicker] does
  /// this and handles the timing and accessibility details.
  static String get prefix => _controller.prefix;
  static set prefix(String value) => _controller.prefix = value;

  /// Text put after every title.
  static String get suffix => _controller.suffix;
  static set suffix(String value) => _controller.suffix = value;

  /// Replaces the composed title outright, ignoring the widget tree.
  ///
  /// [prefix] and [suffix] still apply, so a running timer stays visible. Set
  /// it back to null to hand control back to the widgets.
  static String? get overrideTitle => _controller.overrideTitle;
  static set overrideTitle(String? value) => _controller.overrideTitle = value;

  /// The string used to join segments. Defaults to `' · '`.
  static String get separator => _controller.separator;
  static set separator(String value) => _controller.separator = value;

  /// The maximum number of segments to keep, counted from the most specific.
  ///
  /// Null, the default, keeps all of them. Setting it to 2 turns
  /// `'Item 7 · Items · My App'` into `'Item 7 · Items'`.
  static int? get maxSegments => _controller.maxSegments;
  static set maxSegments(int? value) => _controller.maxSegments = value;

  /// Replaces the default "join the segments" logic.
  ///
  /// ```dart
  /// WindowTitle.composer = (c) =>
  ///     c.segments.isEmpty ? 'My App' : '${c.segments.first} — My App';
  /// ```
  static TitleComposer? get composer => _controller.composer;
  static set composer(TitleComposer? value) => _controller.composer = value;

  /// The title most recently handed to the platform.
  ///
  /// This is a [ValueListenable], so it can be shown in-app — handy for an
  /// in-app window chrome, or for asserting in tests.
  static ValueListenable<String> get current => _controller.current;

  /// Adds a decoration and returns a handle that can update or remove it.
  ///
  /// Use this instead of [prefix] when several independent parts of the app
  /// need to decorate the title at once.
  static WindowTitleDecorationEntry addDecoration(
    WindowTitleDecoration decoration,
  ) => _controller.addDecoration(decoration);

  /// Recomputes and pushes the title right now.
  ///
  /// Never needed in normal use: changes are flushed automatically at the end
  /// of the current microtask, and again after every frame.
  static void flush() => _controller.flush();

  /// A snapshot of everything that goes into the current title.
  ///
  /// Useful in tests and when debugging a title that is not what you expected.
  static TitleComposition debugComposition() => _controller.compose();

  /// Clears all global title state.
  ///
  /// Call from a test's `tearDown` to keep tests independent.
  @visibleForTesting
  static void debugReset() {
    _controller.reset();
    _debugWarnedAboutTitleWidget = false;
  }

  /// Whether to point out, once, in debug builds, that Flutter's own `Title`
  /// widget is also driving the title.
  static bool debugWarnAboutConflicts = true;

  static bool _debugWarnedAboutTitleWidget = false;

  @override
  State<WindowTitle> createState() => _WindowTitleState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('title', title));
    properties.add(
      FlagProperty(
        'standalone',
        value: standalone,
        ifTrue: 'ignores enclosing titles',
      ),
    );
  }
}

class _WindowTitleState extends State<WindowTitle> {
  TitleNode? _node;
  TitleNode? _parent;

  WindowTitleController get _controller => WindowTitleController.instance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    assert(_debugCheckForTitleWidget(), '');
    final TitleNode? parent = _TitleNodeScope.maybeOf(context);
    if (_node == null || !identical(parent, _parent)) {
      final TitleNode? old = _node;
      _parent = parent;
      _node = _controller.registerNode(parent: parent);
      if (old != null) {
        _controller.unregisterNode(old);
      }
    }
    _syncNode();
  }

  @override
  void didUpdateWidget(WindowTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNode();
  }

  /// Warns about `WidgetsApp.title`, which quietly fights this package on the
  /// web: the engine's handler for it writes `document.title` *and* rewrites
  /// the `theme-color` meta tag, and `MaterialApp`'s non-router constructor
  /// defaults that title to the empty string.
  bool _debugCheckForTitleWidget() {
    if (!kIsWeb ||
        !WindowTitle.debugWarnAboutConflicts ||
        WindowTitle._debugWarnedAboutTitleWidget) {
      return true;
    }
    if (context.findAncestorWidgetOfExactType<Title>() == null) {
      return true;
    }
    WindowTitle._debugWarnedAboutTitleWidget = true;
    debugPrint(
      'window_title: a Flutter Title widget sits above this WindowTitle, which '
      'means WidgetsApp.title (MaterialApp.title, CupertinoApp.title) is also '
      'writing document.title. MaterialApp() defaults it to the empty string, '
      'which blanks the <title> from index.html at startup, and the engine '
      'additionally overwrites <meta name="theme-color">. Pass title: null (or '
      'use MaterialApp.router) and let window_title own the title. Silence this '
      'with WindowTitle.debugWarnAboutConflicts = false.',
    );
    return true;
  }

  /// Copies the widget's configuration onto the node.
  ///
  /// The node keeps its identity, so this never dirties layout or paint — the
  /// annotation already in the layer tree simply reads differently.
  void _syncNode() {
    final TitleNode node = _node!;
    final bool hasContent = widget.child != null;
    if (node.title == widget.title &&
        node.standalone == widget.standalone &&
        node.hasContent == hasContent) {
      return;
    }
    node.title = widget.title;
    node.standalone = widget.standalone;
    node.hasContent = hasContent;
    _controller.scheduleFlush();
  }

  @override
  void dispose() {
    _controller.unregisterNode(_node!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TitleNode node = _node!;
    return _TitleNodeScope(
      node: node,
      child: AnnotatedRegion<TitleNode>(
        sized: false,
        value: node,
        child: widget.child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Publishes the enclosing [TitleNode] so nested [WindowTitle]s can chain onto
/// it.
class _TitleNodeScope extends InheritedWidget {
  const _TitleNodeScope({required this.node, required super.child});

  final TitleNode node;

  static TitleNode? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_TitleNodeScope>()
      ?.node;

  @override
  bool updateShouldNotify(_TitleNodeScope oldWidget) =>
      !identical(oldWidget.node, node);
}

/// Applies a [WindowTitleDecoration] while it is in the tree.
///
/// The declarative counterpart of [WindowTitle.addDecoration]:
///
/// ```dart
/// WindowTitleDecorator(
///   prefix: hasUnsavedChanges ? '• ' : null,
///   child: editor,
/// )
/// ```
///
/// For something that changes every second, prefer [WindowTitle.prefix] or a
/// handle from [WindowTitle.addDecoration]: neither rebuilds any widgets.
class WindowTitleDecorator extends StatefulWidget {
  /// Creates a decorator.
  const WindowTitleDecorator({
    super.key,
    this.prefix,
    this.suffix,
    this.overrideTitle,
    this.priority = 0,
    this.child,
  });

  /// Text prepended to the composed title.
  final String? prefix;

  /// Text appended to the composed title.
  final String? suffix;

  /// Replaces the body of the composed title.
  final String? overrideTitle;

  /// Decorations are applied from highest to lowest priority.
  final int priority;

  /// The widget below this one in the tree.
  final Widget? child;

  @override
  State<WindowTitleDecorator> createState() => _WindowTitleDecoratorState();
}

class _WindowTitleDecoratorState extends State<WindowTitleDecorator> {
  WindowTitleDecorationEntry? _entry;

  WindowTitleDecoration get _decoration => WindowTitleDecoration(
    prefix: widget.prefix,
    suffix: widget.suffix,
    overrideTitle: widget.overrideTitle,
    priority: widget.priority,
  );

  @override
  void initState() {
    super.initState();
    _entry = WindowTitleController.instance.addDecoration(_decoration);
  }

  @override
  void didUpdateWidget(WindowTitleDecorator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry?.decoration = _decoration;
  }

  @override
  void dispose() {
    _entry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}

/// Sets the app-level window title.
///
/// A shorthand for assigning [WindowTitle.base]; see there for how it composes
/// with [WindowTitle] widgets.
///
/// ```dart
/// setWindowTitle('My App');
/// ```
void setWindowTitle(String title) => WindowTitle.base = title;

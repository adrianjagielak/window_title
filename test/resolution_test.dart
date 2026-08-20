import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:window_title/window_title.dart';

import 'fake_platform.dart';

void main() {
  late FakeWindowTitlePlatform platform;

  setUp(() {
    WindowTitle.debugReset();
    platform = FakeWindowTitlePlatform();
    WindowTitlePlatform.instance = platform;
  });

  tearDown(() {
    WindowTitle.debugReset();
    WindowTitlePlatform.resetInstance();
  });

  testWidgets('between painted siblings the later-painted one wins', (
    tester,
  ) async {
    await tester.pumpWidget(
      const WindowTitle(
        title: 'App',
        child: MaterialApp(
          home: Stack(
            children: [
              WindowTitle(title: 'Below', child: SizedBox.expand()),
              WindowTitle(title: 'Above', child: SizedBox.expand()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(platform.last, 'Above · App');
  });

  testWidgets('a nested navigator behaves like the root one', (tester) async {
    final GlobalKey<NavigatorState> inner = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WindowTitle(
        title: 'App',
        child: MaterialApp(
          home: WindowTitle(
            title: 'Shell',
            child: Navigator(
              key: inner,
              onGenerateRoute: (RouteSettings settings) =>
                  MaterialPageRoute<void>(
                    builder: (_) => const WindowTitle(
                      title: 'Branch',
                      child: Scaffold(body: Text('branch')),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(platform.last, 'Branch · Shell · App');

    inner.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const WindowTitle(
          title: 'Deeper',
          child: Scaffold(body: Text('deeper')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(platform.last, 'Deeper · Shell · App');

    inner.currentState!.pop();
    await tester.pumpAndSettle();
    expect(platform.last, 'Branch · Shell · App');
  });

  testWidgets('inserting an ancestor re-chains the descendant', (tester) async {
    Widget build({required bool withSection}) => WindowTitle(
      title: 'App',
      child: MaterialApp(
        home: withSection
            ? const WindowTitle(
                title: 'Section',
                child: WindowTitle(title: 'Leaf', child: Text('x')),
              )
            : const WindowTitle(title: 'Leaf', child: Text('x')),
      ),
    );

    await tester.pumpWidget(build(withSection: false));
    await tester.pump();
    expect(platform.last, 'Leaf · App');

    await tester.pumpWidget(build(withSection: true));
    await tester.pump();
    expect(platform.last, 'Leaf · Section · App');

    await tester.pumpWidget(build(withSection: false));
    await tester.pump();
    expect(platform.last, 'Leaf · App');
  });

  testWidgets('the title settles: repeated frames push nothing new', (
    tester,
  ) async {
    await tester.pumpWidget(
      const WindowTitle(
        title: 'App',
        child: MaterialApp(home: WindowTitle(title: 'Screen', child: Text('x'))),
      ),
    );
    await tester.pumpAndSettle();
    final int pushes = platform.titles.length;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(platform.titles.length, pushes);
  });

  testWidgets('current notifies its listeners', (tester) async {
    final List<String> seen = <String>[];
    void listener() => seen.add(WindowTitle.current.value);
    WindowTitle.current.addListener(listener);
    addTearDown(() => WindowTitle.current.removeListener(listener));

    await tester.pumpWidget(
      const WindowTitle(title: 'One', child: MaterialApp(home: Text('x'))),
    );
    await tester.pump();
    await tester.pumpWidget(
      const WindowTitle(title: 'Two', child: MaterialApp(home: Text('x'))),
    );
    await tester.pump();
    expect(seen, <String>['One', 'Two']);
  });

  testWidgets('the composer sees the resolved segments', (tester) async {
    List<String>? seen;
    WindowTitle.composer = (TitleComposition c) {
      seen = c.segments;
      return c.segments.reversed.join(' > ');
    };
    await tester.pumpWidget(
      const WindowTitle(
        title: 'App',
        child: MaterialApp(
          home: WindowTitle(title: 'Screen', child: Text('x')),
        ),
      ),
    );
    await tester.pump();
    expect(seen, <String>['Screen', 'App']);
    expect(platform.last, 'App > Screen');
  });

  testWidgets('decorations from widgets and from the API stack up', (
    tester,
  ) async {
    WindowTitle.prefix = 'A';
    await tester.pumpWidget(
      const WindowTitleDecorator(
        prefix: 'B',
        child: WindowTitle(title: 'Screen', child: MaterialApp(home: Text('x'))),
      ),
    );
    await tester.pump();
    // The ambient prefix is outermost; decorations sit inside it.
    expect(platform.last, 'ABScreen');
  });

  testWidgets('an off-stage route below an opaque one does not contribute', (
    tester,
  ) async {
    final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WindowTitle(
        title: 'App',
        child: MaterialApp(
          navigatorKey: nav,
          home: const WindowTitle(
            title: 'First',
            child: Scaffold(body: Text('a')),
          ),
        ),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('b')),
      ),
    );
    await tester.pumpAndSettle();
    // The covered route is off-stage, so its title is gone even though the
    // route on top contributes none of its own.
    expect(platform.last, 'App');
  });

  test('resolution falls back to depth when nothing has been painted', () {
    // No binding-driven frame at all: the registry order decides.
    expect(WindowTitle.debugComposition().segments, isEmpty);
  });

  testWidgets('debugWarnAboutConflicts is settable', (tester) async {
    final bool previous = WindowTitle.debugWarnAboutConflicts;
    WindowTitle.debugWarnAboutConflicts = false;
    addTearDown(() => WindowTitle.debugWarnAboutConflicts = previous);
    await tester.pumpWidget(
      const MaterialApp(home: WindowTitle(title: 'x', child: Text('y'))),
    );
    await tester.pump();
    expect(platform.last, 'x');
  });

  test('kDefaultTitleSeparator is the documented default', () {
    expect(kDefaultTitleSeparator, ' · ');
    expect(WindowTitle.separator, kDefaultTitleSeparator);
    expect(kDebugMode, isTrue);
  });
}

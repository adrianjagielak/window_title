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

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(child);
    await tester.pump();
  }

  testWidgets('a single widget sets the title', (tester) async {
    await pumpApp(
      tester,
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    expect(platform.last, 'My App');
  });

  testWidgets('nested widgets compose most-specific-first', (tester) async {
    await pumpApp(
      tester,
      const WindowTitle(
        title: 'My App',
        child: MaterialApp(
          home: WindowTitle(title: 'Items', child: Text('list')),
        ),
      ),
    );
    expect(platform.last, 'Items · My App');
    expect(WindowTitle.debugComposition().segments, <String>[
      'Items',
      'My App',
    ]);
  });

  testWidgets('base is appended as the last segment', (tester) async {
    WindowTitle.base = 'My App';
    await pumpApp(
      tester,
      const MaterialApp(home: WindowTitle(title: 'Items', child: Text('x'))),
    );
    expect(platform.last, 'Items · My App');
  });

  testWidgets('a repeated segment is collapsed', (tester) async {
    WindowTitle.base = 'My App';
    await pumpApp(
      tester,
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    expect(platform.last, 'My App');
  });

  testWidgets('an empty title contributes nothing', (tester) async {
    await pumpApp(
      tester,
      const WindowTitle(
        title: 'My App',
        child: MaterialApp(home: WindowTitle(title: '', child: Text('x'))),
      ),
    );
    expect(platform.last, 'My App');
  });

  testWidgets('the title follows a change to the widget', (tester) async {
    Widget build(String title) => WindowTitle(
      title: 'My App',
      child: MaterialApp(home: WindowTitle(title: title, child: const Text('x'))),
    );

    await pumpApp(tester, build('Loading…'));
    expect(platform.last, 'Loading… · My App');

    await pumpApp(tester, build('Item 7'));
    expect(platform.last, 'Item 7 · My App');
  });

  testWidgets('standalone drops enclosing widget titles but keeps base', (
    tester,
  ) async {
    WindowTitle.base = 'My App';
    await pumpApp(
      tester,
      const MaterialApp(
        home: WindowTitle(
          title: 'Items',
          child: WindowTitle(
            title: 'Item 7',
            standalone: true,
            child: Text('x'),
          ),
        ),
      ),
    );
    expect(platform.last, 'Item 7 · My App');
  });

  testWidgets('maxSegments trims from the least specific end', (tester) async {
    WindowTitle.base = 'My App';
    WindowTitle.maxSegments = 2;
    await pumpApp(
      tester,
      const MaterialApp(
        home: WindowTitle(
          title: 'Items',
          child: WindowTitle(title: 'Item 7', child: Text('x')),
        ),
      ),
    );
    expect(platform.last, 'Item 7 · Items');
  });

  testWidgets('separator is configurable', (tester) async {
    WindowTitle.separator = ' — ';
    WindowTitle.base = 'My App';
    await pumpApp(
      tester,
      const MaterialApp(home: WindowTitle(title: 'Items', child: Text('x'))),
    );
    expect(platform.last, 'Items — My App');
  });

  group('navigation', () {
    testWidgets('pushing updates the title and popping reverts it', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      await pumpApp(
        tester,
        WindowTitle(
          title: 'My App',
          child: MaterialApp(
            navigatorKey: nav,
            home: const WindowTitle(
              title: 'Items',
              child: Scaffold(body: Text('list')),
            ),
          ),
        ),
      );
      expect(platform.last, 'Items · My App');

      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const WindowTitle(
              title: 'Item 7',
              child: Scaffold(body: Text('detail')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(platform.last, 'Item 7 · My App');

      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(platform.last, 'Items · My App');
    });

    testWidgets('a dialog wins over the screen behind it', (tester) async {
      final nav = GlobalKey<NavigatorState>();
      await pumpApp(
        tester,
        WindowTitle(
          title: 'My App',
          child: MaterialApp(
            navigatorKey: nav,
            home: const WindowTitle(
              title: 'Items',
              child: Scaffold(body: Text('list')),
            ),
          ),
        ),
      );

      unawaited(
        showDialog<void>(
          context: nav.currentContext!,
          builder: (_) => const WindowTitle(
            title: 'Item 7',
            child: AlertDialog(content: Text('preview')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(platform.last, 'Item 7 · My App');

      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(platform.last, 'Items · My App');
    });

    testWidgets('a title deep in a screen refines the screen title', (
      tester,
    ) async {
      await pumpApp(
        tester,
        const WindowTitle(
          title: 'My App',
          child: MaterialApp(
            home: WindowTitle(
              title: 'Items',
              child: Scaffold(
                body: Column(
                  children: [
                    Text('header'),
                    WindowTitle(title: 'Item 7'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(platform.last, 'Item 7 · Items · My App');
    });

    testWidgets('a title culled by a viewport still refines its screen', (
      tester,
    ) async {
      await pumpApp(
        tester,
        WindowTitle(
          title: 'My App',
          child: MaterialApp(
            home: WindowTitle(
              title: 'Items',
              child: SizedBox(
                height: 100,
                child: ListView(
                  children: const [
                    WindowTitle(title: 'Item 7'),
                    SizedBox(height: 900),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(platform.last, 'Item 7 · Items · My App');
    });

    testWidgets('an off-stage shell branch never hijacks the title', (
      tester,
    ) async {
      Widget build(int index) => WindowTitle(
        title: 'My App',
        child: MaterialApp(
          home: IndexedStack(
            index: index,
            children: const [
              WindowTitle(title: 'Inbox', child: Text('a')),
              WindowTitle(
                title: 'Settings',
                child: WindowTitle(title: 'Profile', child: Text('b')),
              ),
            ],
          ),
        ),
      );

      await pumpApp(tester, build(0));
      expect(platform.last, 'Inbox · My App');

      await pumpApp(tester, build(1));
      await tester.pumpAndSettle();
      expect(platform.last, 'Profile · Settings · My App');
    });

    testWidgets('removing the winning widget falls back to what is left', (
      tester,
    ) async {
      Widget build({required bool showDetail}) => WindowTitle(
        title: 'My App',
        child: MaterialApp(
          home: WindowTitle(
            title: 'Items',
            child: Column(
              children: [
                const Text('header'),
                if (showDetail) const WindowTitle(title: 'Item 7'),
              ],
            ),
          ),
        ),
      );

      await pumpApp(tester, build(showDetail: true));
      expect(platform.last, 'Item 7 · Items · My App');

      await pumpApp(tester, build(showDetail: false));
      expect(platform.last, 'Items · My App');
    });

    testWidgets('unmounting every widget falls back to base', (tester) async {
      WindowTitle.base = 'My App';
      await pumpApp(
        tester,
        const MaterialApp(
          home: WindowTitle(title: 'Items', child: Text('x')),
        ),
      );
      expect(platform.last, 'Items · My App');

      await pumpApp(tester, const MaterialApp(home: Text('x')));
      expect(platform.last, 'My App');
    });
  });

  group('WindowTitleDecorator', () {
    testWidgets('decorates while mounted', (tester) async {
      Widget build({required bool dirty}) => WindowTitle(
        title: 'My App',
        child: MaterialApp(
          home: WindowTitleDecorator(
            prefix: dirty ? '• ' : null,
            child: const WindowTitle(title: 'Editor', child: Text('x')),
          ),
        ),
      );

      await pumpApp(tester, build(dirty: false));
      expect(platform.last, 'Editor · My App');

      await pumpApp(tester, build(dirty: true));
      expect(platform.last, '• Editor · My App');

      await pumpApp(tester, const MaterialApp(home: Text('x')));
      expect(platform.last, isNot(startsWith('•')));
    });
  });

  testWidgets('the widget adds no layout of its own when childless', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const MaterialApp(
        home: Center(child: WindowTitle(title: 'My App')),
      ),
    );
    expect(tester.getSize(find.byType(WindowTitle)), Size.zero);
  });

  testWidgets('debugFillProperties describes the widget', (tester) async {
    const widget = WindowTitle(title: 'My App', standalone: true);
    final builder = DiagnosticPropertiesBuilder();
    widget.debugFillProperties(builder);
    final description = builder.properties
        .map((DiagnosticsNode n) => n.toString())
        .toList();
    expect(description, contains('title: "My App"'));
    expect(description, contains('ignores enclosing titles'));
  });
}

void unawaited(Future<void> future) {}

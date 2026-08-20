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

  test('stays inert until something asks for a title', () async {
    WindowTitle.flush();
    expect(platform.titles, isEmpty);
  });

  test('setWindowTitle pushes the title', () async {
    setWindowTitle('My App');
    await pumpEventQueue();
    expect(platform.titles, <String>['My App']);
    expect(WindowTitle.current.value, 'My App');
  });

  test('identical values are not pushed twice', () async {
    setWindowTitle('My App');
    await pumpEventQueue();
    setWindowTitle('My App');
    await pumpEventQueue();
    expect(platform.titles, <String>['My App']);
  });

  test('changes in one turn of the event loop coalesce into one push', () async {
    setWindowTitle('One');
    setWindowTitle('Two');
    setWindowTitle('Three');
    await pumpEventQueue();
    expect(platform.titles, <String>['Three']);
  });

  test('prefix and suffix wrap the base', () async {
    WindowTitle.base = 'My App';
    WindowTitle.prefix = '00:00:12 · ';
    WindowTitle.suffix = ' [beta]';
    await pumpEventQueue();
    expect(platform.last, '00:00:12 · My App [beta]');
  });

  test('overrideTitle replaces the body but keeps prefix and suffix', () async {
    WindowTitle.base = 'My App';
    WindowTitle.prefix = '● ';
    WindowTitle.overrideTitle = 'Saving…';
    await pumpEventQueue();
    expect(platform.last, '● Saving…');

    WindowTitle.overrideTitle = null;
    await pumpEventQueue();
    expect(platform.last, '● My App');
  });

  test('an empty base contributes no segment', () async {
    WindowTitle.base = 'My App';
    await pumpEventQueue();
    WindowTitle.base = '';
    await pumpEventQueue();
    expect(platform.last, '');
  });

  test('a custom composer replaces the body', () async {
    WindowTitle.base = 'My App';
    WindowTitle.composer = (TitleComposition c) => c.segments.join(' >> ');
    await pumpEventQueue();
    expect(platform.last, 'My App');
  });

  group('decorations', () {
    test('apply, update and remove', () async {
      WindowTitle.base = 'My App';
      await pumpEventQueue();
      expect(platform.last, 'My App');

      final entry = WindowTitle.addDecoration(
        const WindowTitleDecoration(prefix: '00:00:00 · '),
      );
      await pumpEventQueue();
      expect(platform.last, '00:00:00 · My App');

      entry.decoration = const WindowTitleDecoration(prefix: '00:00:01 · ');
      await pumpEventQueue();
      expect(platform.last, '00:00:01 · My App');

      entry.remove();
      await pumpEventQueue();
      expect(platform.last, 'My App');
      expect(entry.isAttached, isFalse);

      entry.remove(); // idempotent
      await pumpEventQueue();
      expect(platform.last, 'My App');
    });

    test('are ordered by priority, then by insertion', () async {
      WindowTitle.base = 'My App';
      WindowTitle.addDecoration(
        const WindowTitleDecoration(prefix: 'low '),
      );
      WindowTitle.addDecoration(
        const WindowTitleDecoration(prefix: 'high ', priority: 10),
      );
      WindowTitle.addDecoration(
        const WindowTitleDecoration(prefix: 'low2 '),
      );
      await pumpEventQueue();
      expect(platform.last, 'high low low2 My App');
    });

    test('suffixes nest outwards from the highest priority', () async {
      WindowTitle.base = 'My App';
      WindowTitle.addDecoration(
        const WindowTitleDecoration(suffix: ' [outer]', priority: 10),
      );
      WindowTitle.addDecoration(
        const WindowTitleDecoration(suffix: ' [inner]'),
      );
      await pumpEventQueue();
      expect(platform.last, 'My App [inner] [outer]');
    });

    test('the highest-priority overrideTitle wins', () async {
      WindowTitle.base = 'My App';
      WindowTitle.addDecoration(
        const WindowTitleDecoration(overrideTitle: 'low'),
      );
      WindowTitle.addDecoration(
        const WindowTitleDecoration(overrideTitle: 'high', priority: 5),
      );
      await pumpEventQueue();
      expect(platform.last, 'high');
    });

    test('WindowTitle.overrideTitle beats decoration overrides', () async {
      WindowTitle.base = 'My App';
      WindowTitle.addDecoration(
        const WindowTitleDecoration(overrideTitle: 'from decoration', priority: 99),
      );
      WindowTitle.overrideTitle = 'from api';
      await pumpEventQueue();
      expect(platform.last, 'from api');
    });
  });

  test('debugComposition exposes the parts', () async {
    WindowTitle.base = 'My App';
    WindowTitle.prefix = '> ';
    await pumpEventQueue();
    final TitleComposition c = WindowTitle.debugComposition();
    expect(c.segments, <String>['My App']);
    expect(c.prefix, '> ');
    expect(c.body, 'My App');
    expect(c.title, '> My App');
    expect(c.toString(), contains('My App'));
  });

  test('WindowTitleDecoration value semantics', () {
    const a = WindowTitleDecoration(prefix: 'x', priority: 2);
    const b = WindowTitleDecoration(prefix: 'x', priority: 2);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.copyWith(suffix: 'y').suffix, 'y');
    expect(a.copyWith(suffix: 'y').prefix, 'x');
    expect(a.toString(), contains('prefix: x'));
  });
}

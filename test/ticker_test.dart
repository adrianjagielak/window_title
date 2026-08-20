import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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

  group('defaultElapsedTitle', () {
    test('pads to hh:mm:ss', () {
      expect(defaultElapsedTitle(Duration.zero), '00:00:00 · ');
      expect(defaultElapsedTitle(const Duration(seconds: 5)), '00:00:05 · ');
      expect(defaultElapsedTitle(const Duration(minutes: 12, seconds: 3)),
          '00:12:03 · ');
      expect(defaultElapsedTitle(const Duration(hours: 1, seconds: 1)),
          '01:00:01 · ');
    });

    test('does not wrap past a day', () {
      expect(defaultElapsedTitle(const Duration(hours: 40, minutes: 2)),
          '40:02:00 · ');
    });

    test('treats a negative duration as zero', () {
      expect(defaultElapsedTitle(const Duration(seconds: -5)), '00:00:00 · ');
    });
  });

  testWidgets('ticks in front of the composed title', (tester) async {
    await tester.pumpWidget(
      const WindowTitle(
        title: 'My App',
        child: MaterialApp(
          home: WindowTitle(title: 'Items', child: Text('x')),
        ),
      ),
    );
    await tester.pump();
    expect(platform.last, 'Items · My App');

    final ticker = WindowTitleTicker(now: tester.binding.clock.now);

    ticker.start();
    await tester.pump();
    expect(platform.last, '00:00:00 · Items · My App');
    expect(ticker.isRunning, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(platform.last, '00:00:01 · Items · My App');

    await tester.pump(const Duration(seconds: 61));
    expect(platform.last, '00:01:02 · Items · My App');

    ticker.stop();
    await tester.pump();
    expect(platform.last, 'Items · My App');
    expect(ticker.isRunning, isFalse);
    expect(ticker.elapsed, Duration.zero);
    ticker.dispose();
  });

  testWidgets('survives navigation', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WindowTitle(
        title: 'My App',
        child: MaterialApp(
          navigatorKey: nav,
          home: const WindowTitle(
            title: 'Items',
            child: Scaffold(body: Text('x')),
          ),
        ),
      ),
    );
    final ticker = WindowTitleTicker(now: tester.binding.clock.now);
    ticker.start();
    await tester.pump();
    expect(platform.last, '00:00:00 · Items · My App');

    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const WindowTitle(
          title: 'Item 7',
          child: Scaffold(body: Text('y')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(platform.last, startsWith('00:00:0'));
    expect(platform.last, endsWith('Item 7 · My App'));
    ticker.dispose();
  });

  testWidgets('initialElapsed resumes an earlier session', (tester) async {
    await tester.pumpWidget(
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    final ticker = WindowTitleTicker(now: tester.binding.clock.now);
    ticker.start(initialElapsed: const Duration(hours: 2, minutes: 30));
    await tester.pump();
    expect(platform.last, '02:30:00 · My App');
    ticker.dispose();
  });

  testWidgets('a custom builder replaces the text', (tester) async {
    await tester.pumpWidget(
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    final ticker = WindowTitleTicker(
      builder: (Duration d) => '[${d.inSeconds}s] ',
      interval: const Duration(seconds: 5),
      now: tester.binding.clock.now,
    );
    ticker.start();
    await tester.pump();
    expect(platform.last, '[0s] My App');
    await tester.pump(const Duration(seconds: 5));
    expect(platform.last, '[5s] My App');
    ticker.dispose();
  });

  testWidgets('a null from the builder contributes nothing', (tester) async {
    await tester.pumpWidget(
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    final ticker = WindowTitleTicker(builder: (_) => null, now: tester.binding.clock.now);
    ticker.start();
    await tester.pump();
    expect(platform.last, 'My App');
    ticker.dispose();
  });

  testWidgets('the cadence widens while a screen reader is driving', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final ticker = WindowTitleTicker(now: tester.binding.clock.now);
    expect(ticker.effectiveInterval, const Duration(seconds: 1));

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    expect(ticker.effectiveInterval, const Duration(minutes: 1));

    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    expect(ticker.effectiveInterval, const Duration(seconds: 1));
    ticker.dispose();
  });

  testWidgets('semantics being enabled is not enough to slow it down', (
    tester,
  ) async {
    // flutter_test holds a semantics handle for every widget test, and plenty
    // of real platforms have semantics enabled with no screen reader in sight
    // — a Linux desktop running AT-SPI, for one. Only accessible navigation
    // should widen the cadence.
    expect(SemanticsBinding.instance.semanticsEnabled, isTrue);
    final ticker = WindowTitleTicker(now: tester.binding.clock.now);
    expect(ticker.effectiveInterval, const Duration(seconds: 1));
    ticker.dispose();
  });

  testWidgets('a live ticker picks up an accessibility change', (tester) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    final ticker = WindowTitleTicker(now: tester.binding.clock.now)..start();
    // Belt and braces: a failing expectation below would otherwise leave the
    // observer registered and leak into the next test.
    addTearDown(ticker.dispose);
    await tester.pump(const Duration(seconds: 2));
    expect(platform.last, '00:00:02 · My App');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    await tester.pump();
    expect(ticker.effectiveInterval, const Duration(minutes: 1));

    // A second no longer produces an update; a minute does.
    await tester.pump(const Duration(seconds: 30));
    expect(platform.last, '00:00:02 · My App');
    // The periodic timer was rescheduled at the moment the feature changed,
    // so the next tick lands a minute after that, not a minute after start.
    await tester.pump(const Duration(seconds: 31));
    expect(platform.last, '00:01:02 · My App');
    ticker.dispose();
  });

  testWidgets('accessibleInterval null keeps the base cadence', (tester) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final ticker = WindowTitleTicker(
      accessibleInterval: null,
      now: tester.binding.clock.now,
    );
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    expect(ticker.effectiveInterval, const Duration(seconds: 1));
    ticker.dispose();
  });

  testWidgets('restarting is not additive', (tester) async {
    await tester.pumpWidget(
      const WindowTitle(title: 'My App', child: MaterialApp(home: Text('x'))),
    );
    final ticker = WindowTitleTicker(now: tester.binding.clock.now);
    ticker.start();
    await tester.pump(const Duration(seconds: 3));
    expect(platform.last, '00:00:03 · My App');
    ticker.start();
    await tester.pump();
    expect(platform.last, '00:00:00 · My App');
    ticker.dispose();
  });

  testWidgets('stop is idempotent and dispose is safe', (tester) async {
    final ticker = WindowTitleTicker(now: tester.binding.clock.now)..start();
    await tester.pump();
    ticker
      ..stop()
      ..stop()
      ..dispose()
      ..dispose();
    await tester.pump();
    ticker.dispose();
  });
}

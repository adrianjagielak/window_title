/// Dynamic window, tab and app-switcher titles for every Flutter platform.
///
/// Two ways in, which compose with each other:
///
/// ```dart
/// // Imperative, from anywhere.
/// setWindowTitle('My App');
///
/// // Declarative, following the widget tree and the navigator.
/// WindowTitle(title: 'Settings', child: SettingsScreen())
/// ```
///
/// See the [WindowTitle] documentation for the full picture.
library;

export 'src/platform/window_title_platform.dart'
    show NoopWindowTitlePlatform, WindowTitlePlatform;
export 'src/title_composition.dart' show TitleComposer, TitleComposition;
export 'src/title_decoration.dart' show WindowTitleDecoration;
export 'src/widgets/window_title.dart'
    show WindowTitle, WindowTitleDecorator, setWindowTitle;
export 'src/window_title_controller.dart'
    show WindowTitleDecorationEntry, kDefaultTitleSeparator;
export 'src/window_title_ticker.dart'
    show WindowTitleTicker, defaultElapsedTitle;

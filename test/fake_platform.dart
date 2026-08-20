import 'package:window_title/window_title.dart';

/// A [WindowTitlePlatform] that records everything it is handed.
class FakeWindowTitlePlatform extends WindowTitlePlatform {
  final List<String> titles = <String>[];

  String? get last => titles.isEmpty ? null : titles.last;

  @override
  void setTitle(String title) => titles.add(title);
}

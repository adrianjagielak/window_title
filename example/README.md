# window_title example

A small app that exercises everything the package does:

* an app-level title set in `main()`,
* per-screen titles wired into `go_router` routes,
* a title refined from deeper in the tree once data has loaded,
* a dialog whose title wins while it is open,
* `WindowTitleTicker` putting a ticking clock in front of whatever title is current,
* live controls for the separator, the segment limit, a prefix and a hard override.

The app bar mirrors `WindowTitle.current`, so the composed title is visible even on platforms that
do not show one. Run it on Linux, macOS, Windows or the web to see it in the real window chrome.

```sh
flutter run -d chrome    # or linux, macos, windows, android, ios
```

## Checking a real window

`lib/main_smoke.dart` is a scripted run that exercises push, pop, the ticker and a hard override on
a timer, so the window title can be watched from outside the process. See the comment at the top of
that file for how to run it, including headlessly on Linux under `Xvfb`.

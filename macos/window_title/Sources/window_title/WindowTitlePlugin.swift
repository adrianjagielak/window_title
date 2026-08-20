import Cocoa
import FlutterMacOS

/// Applies the title to the `NSWindow` hosting the Flutter view.
///
/// The title shows in the title bar, in Mission Control, in the Window menu and in the Dock's
/// window list. The app's *name* — the menu bar, Cmd-Tab, the Dock tooltip — comes from
/// `CFBundleName`/`CFBundleDisplayName` and cannot be changed at run time.
public class WindowTitlePlugin: NSObject, FlutterPlugin {
  private static let channelName = "window_title"

  private weak var registrar: (any FlutterPluginRegistrar)?

  /// The last title we were asked for, re-applied once a window exists.
  private var pendingTitle: String?
  private var windowObserver: (any NSObjectProtocol)?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName, binaryMessenger: registrar.messenger)
    let instance = WindowTitlePlugin()
    instance.registrar = registrar
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  deinit {
    if let windowObserver {
      NotificationCenter.default.removeObserver(windowObserver)
    }
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setTitle":
      let arguments = call.arguments as? [String: Any]
      apply(title: arguments?["title"] as? String ?? "")
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func apply(title: String) {
    guard Thread.isMainThread else {
      DispatchQueue.main.async { [weak self] in self?.apply(title: title) }
      return
    }
    pendingTitle = title
    guard let window = resolveWindow() else {
      // The plugin can be registered before the window is on screen. Wait for one to show up and
      // apply the most recent title then.
      observeWindowIfNeeded()
      return
    }
    window.title = title
  }

  /// Finds the window to title.
  ///
  /// The registrar is held weakly, because it retains this plugin and a strong reference back
  /// would leak both for the life of the process. Embedders are also free to drop the registrar
  /// once registration returns — Flutter's Linux embedder does exactly that — so this must work
  /// without it. Looking for the window whose content is a `FlutterViewController` gets the right
  /// answer for the standard runner, and the key/main window is the last resort.
  private func resolveWindow() -> NSWindow? {
    if let window = registrar?.view?.window {
      return window
    }
    let windows = NSApplication.shared.windows
    if let window = windows.first(where: { $0.contentViewController is FlutterViewController }) {
      return window
    }
    return NSApplication.shared.mainWindow ?? NSApplication.shared.keyWindow ?? windows.first
  }

  private func observeWindowIfNeeded() {
    guard windowObserver == nil else { return }
    windowObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main
    ) { [weak self] _ in
      guard let self, let title = self.pendingTitle, let window = self.resolveWindow() else {
        return
      }
      window.title = title
      if let windowObserver = self.windowObserver {
        NotificationCenter.default.removeObserver(windowObserver)
        self.windowObserver = nil
      }
    }
  }
}

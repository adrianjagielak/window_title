import Flutter
import UIKit

/// Applies the title to the app's window scene.
///
/// Apple describes `UIScene.title` (iOS 13+) as "a user-visible string you supply to help users
/// differentiate among your app's scenes", shown in the app switcher, and notes that "iPad and
/// iPhone apps running on a Mac with Apple silicon and apps built with Mac Catalyst display the
/// title in the title bar of the scene's window". A single-scene iPhone app therefore has nothing
/// to show; iPadOS multi-window, Stage Manager and Catalyst do.
public class WindowTitlePlugin: NSObject, FlutterPlugin {
  private static let channelName = "window_title"

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(WindowTitlePlugin(), channel: channel)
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
    // Platform channel calls already arrive on the main thread on iOS; the check keeps this honest
    // if that ever changes.
    guard Thread.isMainThread else {
      DispatchQueue.main.async { [weak self] in self?.apply(title: title) }
      return
    }
    for scene in Self.targetScenes() {
      scene.title = title
    }
  }

  /// The scenes whose title should follow the Flutter view.
  ///
  /// With a single scene — the overwhelmingly common case — this is just that scene. With several
  /// iPadOS windows, only the foreground-active ones are touched, so a background window keeps the
  /// title it was given while it was in front.
  private static func targetScenes() -> [UIWindowScene] {
    let windowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if windowScenes.count <= 1 {
      return windowScenes
    }
    let active = windowScenes.filter { $0.activationState == .foregroundActive }
    return active.isEmpty ? windowScenes : active
  }
}

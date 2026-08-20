#ifndef FLUTTER_PLUGIN_WINDOW_TITLE_PLUGIN_H_
#define FLUTTER_PLUGIN_WINDOW_TITLE_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>

namespace window_title {

class WindowTitlePlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit WindowTitlePlugin(flutter::PluginRegistrarWindows* registrar);

  ~WindowTitlePlugin() override;

  // Disallow copy and assign.
  WindowTitlePlugin(const WindowTitlePlugin&) = delete;
  WindowTitlePlugin& operator=(const WindowTitlePlugin&) = delete;

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

 private:
  // The window that owns the Flutter view, or nullptr when running without one.
  HWND GetRootWindow();

  flutter::PluginRegistrarWindows* registrar_;
};

}  // namespace window_title

#endif  // FLUTTER_PLUGIN_WINDOW_TITLE_PLUGIN_H_

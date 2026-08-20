#include "window_title_plugin.h"

// This must be included before many other Windows headers.
#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <string>

namespace window_title {

namespace {

// Converts a UTF-8 string from Dart into the UTF-16 the Win32 wide API wants.
std::wstring Utf16FromUtf8(const std::string& utf8) {
  if (utf8.empty()) {
    return std::wstring();
  }
  int size = ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                   static_cast<int>(utf8.size()), nullptr, 0);
  if (size <= 0) {
    return std::wstring();
  }
  std::wstring utf16(size, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                        utf16.data(), size);
  return utf16;
}

}  // namespace

// static
void WindowTitlePlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "window_title",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<WindowTitlePlugin>(registrar);

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  registrar->AddPlugin(std::move(plugin));
}

WindowTitlePlugin::WindowTitlePlugin(flutter::PluginRegistrarWindows* registrar)
    : registrar_(registrar) {}

WindowTitlePlugin::~WindowTitlePlugin() = default;

HWND WindowTitlePlugin::GetRootWindow() {
  if (registrar_ == nullptr) {
    return nullptr;
  }
  // GetView() is the implicit view — the one the runner created and the one
  // whose window the user thinks of as "the app". Multi-window Windows apps
  // would need GetViewById(), which is out of scope while the package models a
  // single title.
  flutter::FlutterView* view = registrar_->GetView();
  if (view == nullptr) {
    return nullptr;
  }
  // GetNativeWindow() is the child window Flutter renders into, not the window
  // with the caption and the taskbar button, so walk up to the root.
  HWND child = view->GetNativeWindow();
  if (child == nullptr) {
    return nullptr;
  }
  HWND root = ::GetAncestor(child, GA_ROOT);
  return root != nullptr ? root : child;
}

void WindowTitlePlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (method_call.method_name() != "setTitle") {
    result->NotImplemented();
    return;
  }

  std::string title;
  if (const auto* arguments =
          std::get_if<flutter::EncodableMap>(method_call.arguments())) {
    auto it = arguments->find(flutter::EncodableValue("title"));
    if (it != arguments->end()) {
      if (const auto* value = std::get_if<std::string>(&it->second)) {
        title = *value;
      }
    }
  }

  HWND window = GetRootWindow();
  if (window != nullptr) {
    // SetWindowTextW sends WM_SETTEXT to the window, which must happen on the
    // thread that owns it. Flutter dispatches plugin method calls on the
    // platform thread, which is that thread.
    ::SetWindowTextW(window, Utf16FromUtf8(title).c_str());
  }
  result->Success();
}

}  // namespace window_title

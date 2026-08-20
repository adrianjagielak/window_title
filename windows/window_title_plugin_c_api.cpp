#include "include/window_title/window_title_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "window_title_plugin.h"

void WindowTitlePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  window_title::WindowTitlePlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}

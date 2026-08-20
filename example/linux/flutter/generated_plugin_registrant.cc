//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <window_title/window_title_plugin.h>

void fl_register_plugins(FlPluginRegistry* registry) {
  g_autoptr(FlPluginRegistrar) window_title_registrar =
      fl_plugin_registry_get_registrar_for_plugin(registry, "WindowTitlePlugin");
  window_title_plugin_register_with_registrar(window_title_registrar);
}

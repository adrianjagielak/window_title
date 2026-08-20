#include "include/window_title/window_title_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <cstring>

#define WINDOW_TITLE_PLUGIN(obj)                                     \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), window_title_plugin_get_type(), \
                              WindowTitlePlugin))

struct _WindowTitlePlugin {
  GObject parent_instance;
  // Owned. The generated registrant holds the registrar in a g_autoptr and
  // drops it as soon as registration returns, so a borrowed pointer here is
  // dangling by the time the first method call arrives.
  FlPluginRegistrar* registrar;
};

G_DEFINE_TYPE(WindowTitlePlugin, window_title_plugin, g_object_get_type())

// Returns the toplevel GtkWindow hosting the Flutter view, or nullptr when
// there is none (the engine runs headless, or the view is not realized yet).
static GtkWindow* window_title_plugin_get_window(WindowTitlePlugin* self) {
  if (self->registrar == nullptr || !FL_IS_PLUGIN_REGISTRAR(self->registrar)) {
    return nullptr;
  }
  FlView* view = fl_plugin_registrar_get_view(self->registrar);
  if (view == nullptr) {
    return nullptr;
  }
  GtkWidget* toplevel = gtk_widget_get_toplevel(GTK_WIDGET(view));
  if (toplevel == nullptr || !GTK_IS_WINDOW(toplevel)) {
    return nullptr;
  }
  return GTK_WINDOW(toplevel);
}

static void window_title_plugin_apply(WindowTitlePlugin* self,
                                      const gchar* title) {
  GtkWindow* window = window_title_plugin_get_window(self);
  if (window == nullptr) {
    return;
  }

  // Updates the WM name, which is what the taskbar, alt-tab and the GNOME
  // overview read. GTK3 forwards this to a GtkHeaderBar title bar as well.
  gtk_window_set_title(window, title);

  // The Flutter runner template gives the window a GtkHeaderBar and sets *its*
  // title without ever setting the window's, so gtk_window_set_title's
  // "unchanged" fast path can leave the header bar stale. Setting it directly
  // costs nothing and keeps the two in sync.
  GtkWidget* titlebar = gtk_window_get_titlebar(window);
  if (titlebar != nullptr && GTK_IS_HEADER_BAR(titlebar)) {
    gtk_header_bar_set_title(GTK_HEADER_BAR(titlebar), title);
  }
}

// Called when a method call is received from Flutter.
static void window_title_plugin_handle_method_call(WindowTitlePlugin* self,
                                                   FlMethodCall* method_call) {
  g_autoptr(FlMethodResponse) response = nullptr;

  const gchar* method = fl_method_call_get_name(method_call);
  if (strcmp(method, "setTitle") == 0) {
    FlValue* args = fl_method_call_get_args(method_call);
    const gchar* title = "";
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* value = fl_value_lookup_string(args, "title");
      if (value != nullptr && fl_value_get_type(value) == FL_VALUE_TYPE_STRING) {
        title = fl_value_get_string(value);
      }
    }
    window_title_plugin_apply(self, title);
    g_autoptr(FlValue) result = nullptr;
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(result));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

static void window_title_plugin_dispose(GObject* object) {
  WindowTitlePlugin* self = WINDOW_TITLE_PLUGIN(object);
  g_clear_object(&self->registrar);
  G_OBJECT_CLASS(window_title_plugin_parent_class)->dispose(object);
}

static void window_title_plugin_class_init(WindowTitlePluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = window_title_plugin_dispose;
}

static void window_title_plugin_init(WindowTitlePlugin* self) {
  self->registrar = nullptr;
}

static void method_call_cb(FlMethodChannel* channel, FlMethodCall* method_call,
                           gpointer user_data) {
  WindowTitlePlugin* plugin = WINDOW_TITLE_PLUGIN(user_data);
  window_title_plugin_handle_method_call(plugin, method_call);
}

void window_title_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  WindowTitlePlugin* plugin =
      WINDOW_TITLE_PLUGIN(g_object_new(window_title_plugin_get_type(), nullptr));
  plugin->registrar = FL_PLUGIN_REGISTRAR(g_object_ref(registrar));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_plugin_registrar_get_messenger(registrar), "window_title",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      channel, method_call_cb, g_object_ref(plugin), g_object_unref);

  g_object_unref(plugin);
}

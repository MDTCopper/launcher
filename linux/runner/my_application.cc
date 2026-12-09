#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::optional<std::string> ReadTrimmedFile(const std::filesystem::path& path) {
  std::error_code ec;
  if (!std::filesystem::is_regular_file(path, ec)) {
    return std::nullopt;
  }
  std::ifstream in(path);
  if (!in.is_open()) {
    return std::nullopt;
  }
  std::string content;
  std::getline(in, content);
  content.erase(
      content.begin(),
      std::find_if(content.begin(), content.end(),
                   [](unsigned char ch) { return !std::isspace(ch); }));
  content.erase(
      std::find_if(content.rbegin(), content.rend(),
                   [](unsigned char ch) { return !std::isspace(ch); })
          .base(),
      content.end());
  std::transform(content.begin(), content.end(), content.begin(),
                 [](unsigned char ch) {
                   return static_cast<char>(std::tolower(ch));
                 });
  return content;
}

/// 按与 AppPaths 一致的顺序探测 renderer.txt；默认返回 FALSE（Skia），
/// 仅当标记显式为 "impeller" 时启用 Impeller
gboolean ResolveEnableImpeller() {
  std::error_code ec;
  const auto exe_path = std::filesystem::read_symlink("/proc/self/exe", ec);
  const auto exe_dir =
      ec ? std::filesystem::current_path() : exe_path.parent_path();

  std::vector<std::filesystem::path> candidates;
  candidates.push_back(exe_dir / "renderer.txt");

  std::filesystem::path cursor = exe_dir;
  for (int depth = 0; depth < 8; ++depth) {
    if (std::filesystem::is_regular_file(cursor / "pubspec.yaml", ec)) {
      candidates.push_back(cursor / "data" / "renderer.txt");
      break;
    }
    const auto parent = cursor.parent_path();
    if (parent == cursor) break;
    cursor = parent;
  }

  const char* xdg_data_home = std::getenv("XDG_DATA_HOME");
  if (xdg_data_home != nullptr && xdg_data_home[0] != '\0') {
    candidates.push_back(std::filesystem::path(xdg_data_home) /
                         "io.github.copper" / "Copper" / "renderer.txt");
  } else {
    const char* home = std::getenv("HOME");
    if (home != nullptr && home[0] != '\0') {
      candidates.push_back(std::filesystem::path(home) / ".local" / "share" /
                           "io.github.copper" / "Copper" / "renderer.txt");
    }
  }

  for (const auto& candidate : candidates) {
    const auto value = ReadTrimmedFile(candidate);
    if (value.has_value()) {
      return (*value == "impeller") ? TRUE : FALSE;
    }
  }
  return FALSE;
}

}  // namespace

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  gboolean suppress_initial_show;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Copper Launcher");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Copper Launcher");
  }

  gtk_window_set_default_size(window, 1280, 720);
  // 快捷启动 / 无界面服务 / 云同步代理由 Dart 决定何时显示窗口；
  // 提前显示会闪窗，无界面形态还会留下一个空窗口。
  if (!self->suppress_initial_show) {
    gtk_widget_show(GTK_WIDGET(window));
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_enable_impeller(project, ResolveEnableImpeller());
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// 本次进程是否无界面：口径以 lib/main.dart 的 CLI 分流为准，三平台共用这一份判定
//
// 无界面形态只有三种：--sync-proxy（云同步代理，首帧后由 Dart 显示小窗）、
// --cloud-service（云存档服务，--adopt-all / --recover 只跟着它出现）、
// --launch-version <id>（快捷启动触发进程）；--launch-version 要带值才算，
// 取值失败时 Dart 会走界面，所以不能按裸标志压制；--resume-launch 与无参数都要建界面
static gboolean has_headless_argument(gchar** arguments) {
  for (gchar** arg = arguments; arg != nullptr && *arg != nullptr; ++arg) {
    if (g_strcmp0(*arg, "--sync-proxy") == 0 ||
        g_strcmp0(*arg, "--cloud-service") == 0) {
      return TRUE;
    }
    if (g_strcmp0(*arg, "--launch-version") == 0) {
      gchar* next = *(arg + 1);
      if (next != nullptr && !g_str_has_prefix(next, "--")) {
        return TRUE;
      }
      continue;
    }
    if (g_str_has_prefix(*arg, "--launch-version=") &&
        g_strcmp0(*arg, "--launch-version=") != 0) {
      return TRUE;
    }
  }
  return FALSE;
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application, gchar*** arguments, int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);
  self->suppress_initial_show = has_headless_argument(self->dart_entrypoint_arguments);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
     g_warning("Failed to register: %s", error->message);
     *exit_status = 1;
     return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  //MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  //MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line = my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     "flags", G_APPLICATION_NON_UNIQUE,
                                     nullptr));
}

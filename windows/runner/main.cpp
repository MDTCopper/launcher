#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <cctype>
#include <filesystem>
#include <fstream>
#include <optional>
#include <string>

#include "flutter_window.h"
#include "utils.h"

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

/// 按与 AppPaths 一致的顺序探测 renderer.txt；默认返回 Disabled（Skia），
/// 仅当标记显式为 "impeller" 时启用 Impeller
flutter::ImpellerSwitch ResolveImpellerSwitch() {
  wchar_t exe_buf[MAX_PATH] = {0};
  const DWORD len = ::GetModuleFileNameW(nullptr, exe_buf, MAX_PATH);
  std::filesystem::path exe_dir =
      len > 0 ? std::filesystem::path(exe_buf).parent_path()
              : std::filesystem::current_path();

  std::vector<std::filesystem::path> candidates;
  candidates.push_back(exe_dir / L"renderer.txt");

  // 开发构建产物在 build/ 下，向上找 pubspec.yaml 对应的 <repo>/data/renderer.txt
  std::filesystem::path cursor = exe_dir;
  for (int depth = 0; depth < 8; ++depth) {
    std::error_code ec;
    if (std::filesystem::is_regular_file(cursor / L"pubspec.yaml", ec)) {
      candidates.push_back(cursor / L"data" / L"renderer.txt");
      break;
    }
    const auto parent = cursor.parent_path();
    if (parent == cursor) break;
    cursor = parent;
  }

  // 安装在受保护目录时的应用支持目录回退路径
  wchar_t appdata_buf[MAX_PATH] = {0};
  if (::GetEnvironmentVariableW(L"APPDATA", appdata_buf, MAX_PATH) > 0) {
    candidates.push_back(std::filesystem::path(appdata_buf) /
                         L"io.github.copper" / L"Copper" / L"renderer.txt");
  }

  for (const auto& candidate : candidates) {
    const auto value = ReadTrimmedFile(candidate);
    if (value.has_value()) {
      return (*value == "impeller") ? flutter::ImpellerSwitch::Enabled
                                    : flutter::ImpellerSwitch::Disabled;
    }
  }
  return flutter::ImpellerSwitch::Disabled;
}

}  // namespace

// 本次进程是否无界面：口径以 lib/main.dart 的 CLI 分流为准，三平台共用这一份判定
//
// 无界面形态只有三种：--sync-proxy（云同步代理，首帧后由 Dart 显示小窗）、
// --cloud-service（云存档服务，--adopt-all / --recover 只跟着它出现）、
// --launch-version <id>（快捷启动触发进程）；--launch-version 要带值才算，
// 取值失败时 Dart 会走界面，所以不能按裸标志压制；--resume-launch 与无参数都要建界面
bool IsHeadlessLaunch(const std::vector<std::string>& arguments) {
  const std::string launch_version_prefix = "--launch-version=";
  for (size_t index = 0; index < arguments.size(); ++index) {
    const std::string& argument = arguments[index];
    if (argument == "--sync-proxy" || argument == "--cloud-service") {
      return true;
    }
    if (argument == "--launch-version") {
      const bool has_version = index + 1 < arguments.size() &&
                               arguments[index + 1].rfind("--", 0) != 0;
      if (has_version) {
        return true;
      }
      continue;
    }
    if (argument.rfind(launch_version_prefix, 0) == 0 &&
        argument.size() > launch_version_prefix.size()) {
      return true;
    }
  }
  return false;
}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  // 无界面进程：首帧不显示窗口，需要时由 Dart 侧显式 show（见 flutter_window.h）
  const bool suppress_initial_show = IsHeadlessLaunch(command_line_arguments);

  project.set_impeller_switch(ResolveImpellerSwitch());
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  window.SetSuppressInitialShow(suppress_initial_show);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"Copper Launcher", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}

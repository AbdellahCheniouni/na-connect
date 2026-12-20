#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <tchar.h>
#include <uni_links_desktop/uni_links_desktop_plugin.h>
#include <windows.h>

#include <algorithm>
#include <iostream>
#include <string>

#include "win32_desktop.h"
#include "flutter_window.h"
#include "utils.h"
#include "service_control.h"

typedef char** (*FUNC_RUSTDESK_CORE_MAIN)(int*);
typedef void (*FUNC_RUSTDESK_FREE_ARGS)( char**, int);
typedef int (*FUNC_RUSTDESK_GET_APP_NAME)(wchar_t*, int);
typedef int (*FUNC_RUSTDESK_IS_DISABLE_INSTALLATION)();
/// Note: `--server`, `--service` are already handled in [core_main.rs].
const std::vector<std::string> parameters_white_list = {"--install", "--cm"};

const wchar_t* getWindowClassName();

// NA Connect: a GUI program that exits without a word looks like a crash. When the core library
// cannot be loaded (usually because a security program quarantined it), say so and say why.
// Only for a launch made by a person (shortcut, double-click, setup screen). Background modes such
// as --service, --server, --tray or --cm, and anything in session 0, must not wait on a dialog.
static bool IsPersonLaunch(const wchar_t* command_line)
{
  DWORD session = 0;
  if (::ProcessIdToSessionId(::GetCurrentProcessId(), &session) && session == 0) {
    return false;
  }
  std::wstring args = command_line ? command_line : L"";
  args.erase(0, args.find_first_not_of(L" \t"));
  return args.empty() || args.rfind(L"--install", 0) == 0 || args.rfind(L"--noinstall", 0) == 0;
}

static void ShowStartError(DWORD code)
{
  std::wstring c = std::to_wstring(code);
  std::wstring text = std::wstring(L"\u062A\u0639\u0630\u0651\u0631 \u062A\u0634\u063A\u064A\u0644 NA Connect \u0644\u0623\u0646 \u0645\u0644\u0641\u0647 \u0627\u0644\u0623\u0633\u0627\u0633\u064A librustdesk.dll \u0645\u0641\u0642\u0648\u062F \u0623\u0648 \u0645\u062D\u062C\u0648\u0628 (\u062E\u0637\u0623 \u0648\u064A\u0646\u062F\u0648\u0632 ") + c + L").\n\u064A\u062D\u062F\u062B \u0647\u0630\u0627 \u063A\u0627\u0644\u0628\u0627\u064B \u062D\u064A\u0646 \u064A\u0646\u0642\u0644 \u0628\u0631\u0646\u0627\u0645\u062C \u0627\u0644\u062D\u0645\u0627\u064A\u0629 \u0627\u0644\u0645\u0644\u0641 \u0625\u0644\u0649 \u0627\u0644\u062D\u062C\u0631 \u0628\u0639\u062F \u0627\u0644\u062A\u062B\u0628\u064A\u062A.\n- \u0627\u0641\u062A\u062D \u0627\u0644\u062D\u062C\u0631 \u0623\u0648 \u0627\u0644\u062A\u0642\u0627\u0631\u064A\u0631 \u0641\u064A \u0628\u0631\u0646\u0627\u0645\u062C \u0627\u0644\u062D\u0645\u0627\u064A\u0629 \u0648\u0627\u0628\u062D\u062B \u0639\u0646 NA Connect.\n- \u062A\u0623\u0643\u062F \u0623\u0646\u0643 \u062D\u0645\u0651\u0644\u062A \u0627\u0644\u0628\u0631\u0646\u0627\u0645\u062C \u0645\u0646 \u0635\u0641\u062D\u062A\u0647 \u0627\u0644\u0631\u0633\u0645\u064A\u0629 \u0642\u0628\u0644 \u0627\u0633\u062A\u0631\u062C\u0627\u0639 \u0623\u064A \u0645\u0644\u0641.\n- \u0634\u063A\u0651\u0644 NA-Connect-Check.bat \u0641\u064A \u0645\u062C\u0644\u062F \u0627\u0644\u0628\u0631\u0646\u0627\u0645\u062C \u0644\u062A\u062D\u0635\u0644 \u0639\u0644\u0649 \u062A\u0642\u0631\u064A\u0631 \u0643\u0627\u0645\u0644.\n\n" +
                      L"NA Connect could not start: its core file librustdesk.dll is missing or blocked (Windows error " + c + L").\nThis usually happens when an antivirus program moves the file to quarantine after installation.\n- Open your antivirus quarantine or reports and look for NA Connect.\n- Make sure NA Connect came from its official page before restoring any file.\n- Run NA-Connect-Check.bat in the program folder for a full report.";
  ::MessageBoxW(nullptr, text.c_str(), L"NA Connect", MB_OK | MB_ICONERROR | MB_SETFOREGROUND);
}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command)
{
  if (auto result = service_control::HandleCommand(command_line)) {
    return static_cast<int>(*result);
  }
  HINSTANCE hInstance = LoadLibraryA("librustdesk.dll");
  if (!hInstance)
  {
    DWORD load_error = ::GetLastError();
    std::cout << "Failed to load librustdesk.dll." << std::endl;
    if (IsPersonLaunch(command_line)) ShowStartError(load_error);
    return EXIT_FAILURE;
  }
  FUNC_RUSTDESK_CORE_MAIN rustdesk_core_main =
      (FUNC_RUSTDESK_CORE_MAIN)GetProcAddress(hInstance, "rustdesk_core_main_args");
  if (!rustdesk_core_main)
  {
    std::cout << "Failed to get rustdesk_core_main." << std::endl;
    if (IsPersonLaunch(command_line)) ShowStartError(::GetLastError());
    return EXIT_FAILURE;
  }
  FUNC_RUSTDESK_FREE_ARGS free_c_args =
      (FUNC_RUSTDESK_FREE_ARGS)GetProcAddress(hInstance, "free_c_args");
  if (!free_c_args)
  {
    std::cout << "Failed to get free_c_args." << std::endl;
    return EXIT_FAILURE;
  }
  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  // Remove possible trailing whitespace from command line arguments
  for (auto& argument : command_line_arguments) {
    argument.erase(argument.find_last_not_of(" \n\r\t"));
  }

  int args_len = 0;
  char** c_args = rustdesk_core_main(&args_len);
  if (!c_args)
  {
    std::string args_str = "";
    for (const auto& argument : command_line_arguments) {
      args_str += (argument + " ");
    }
    // std::cout << "RustDesk [" << args_str << "], core returns false, exiting without launching Flutter app." << std::endl;
    return EXIT_SUCCESS;
  }
  std::vector<std::string> rust_args(c_args, c_args + args_len);
  free_c_args(c_args, args_len);
  FUNC_RUSTDESK_IS_DISABLE_INSTALLATION rustdesk_is_disable_installation =
      (FUNC_RUSTDESK_IS_DISABLE_INSTALLATION)GetProcAddress(hInstance, "rustdesk_is_disable_installation");
  bool is_disable_installation =
      rustdesk_is_disable_installation && rustdesk_is_disable_installation() != 0;
  const auto installParam = std::string("--install");
  // Flutter reads the original process command line, not only rust_args, so
  // remove the `--install` injected by the portable wrapper here as well. This
  // also lets `no-install.exe` continue as a portable app when installation is
  // disabled. See: https://github.com/rustdesk/rustdesk-server-pro/issues/991#issuecomment-4978376890
  if (is_disable_installation) {
    command_line_arguments.erase(
        std::remove(command_line_arguments.begin(),
                    command_line_arguments.end(),
                    installParam),
        command_line_arguments.end());
  }

  std::wstring app_name = L"RustDesk";
  FUNC_RUSTDESK_GET_APP_NAME get_rustdesk_app_name = (FUNC_RUSTDESK_GET_APP_NAME)GetProcAddress(hInstance, "get_rustdesk_app_name");
  if (get_rustdesk_app_name) {
    wchar_t app_name_buffer[512] = {0};
    if (get_rustdesk_app_name(app_name_buffer, 512) == 0) {
      app_name = std::wstring(app_name_buffer);
    }
  }

  // Uri links dispatch
  HWND hwnd = ::FindWindowW(getWindowClassName(), app_name.c_str());
  if (hwnd != NULL) {
    // Allow multiple flutter instances when being executed by parameters
    // contained in whitelists.
    bool allow_multiple_instances = false;
    for (auto& whitelist_param : parameters_white_list) {
      allow_multiple_instances =
          allow_multiple_instances ||
          std::find(command_line_arguments.begin(),
                    command_line_arguments.end(),
                    whitelist_param) != command_line_arguments.end();
    }
    if (!allow_multiple_instances) {
      if (!command_line_arguments.empty()) {
        // The process launched by the browser owns the foreground permission.
        // Transfer it to the existing RustDesk process before dispatching the
        // URI so that it can bring an existing session to the foreground.
        DWORD pid = 0;
        ::GetWindowThreadProcessId(hwnd, &pid);
        if (pid != 0) {
          ::AllowSetForegroundWindow(pid);
        }
        // Dispatch command line arguments
        DispatchToUniLinksDesktop(hwnd);
      } else {
        // Not called with arguments, or just open the app shortcut on desktop.
        // So we just show the main window instead.
        ::ShowWindow(hwnd, SW_NORMAL);
        ::SetForegroundWindow(hwnd);
      }
      return EXIT_FAILURE;
    }
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent())
  {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  // connection manager hide icon from taskbar
  bool is_cm_page = false;
  auto cmParam = std::string("--cm");
  if (!command_line_arguments.empty() && command_line_arguments.front().compare(0, cmParam.size(), cmParam.c_str()) == 0) {
    is_cm_page = true;
  }
  bool is_install_page = false;
  if (!command_line_arguments.empty() && command_line_arguments.front().compare(0, installParam.size(), installParam.c_str()) == 0) {
    is_install_page = true;
  }

  command_line_arguments.insert(command_line_arguments.end(), rust_args.begin(), rust_args.end());
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);

  // Get primary monitor's work area.
  Win32Window::Point workarea_origin(0, 0);
  Win32Window::Size workarea_size(0, 0);

  Win32Desktop::GetWorkArea(workarea_origin, workarea_size);

  // Compute window bounds for default main window position: (10, 10) x(800, 600)
  Win32Window::Point relative_origin(10, 10);

  Win32Window::Point origin(workarea_origin.x + relative_origin.x, workarea_origin.y + relative_origin.y);
  Win32Window::Size size(800u, 600u);

  // Fit the window to the monitor's work area.
  Win32Desktop::FitToWorkArea(origin, size);

  std::wstring window_title;
  if (is_cm_page) {
    window_title = app_name + L" - Connection Manager";
  } else if (is_install_page) {
    window_title = app_name + L" - Install";
  } else {
    window_title = app_name;
  }
  if (!window.CreateAndShow(window_title, origin, size, !is_cm_page)) {
      return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0))
  {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}

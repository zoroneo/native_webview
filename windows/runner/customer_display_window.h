#ifndef RUNNER_CUSTOMER_DISPLAY_WINDOW_H_
#define RUNNER_CUSTOMER_DISPLAY_WINDOW_H_

#include <windows.h>
#include <wrl.h>
#include <wil/com.h>
#include "WebView2.h"

#include <functional>
#include <memory>
#include <string>
#include <vector>

using namespace Microsoft::WRL;

// CustomerDisplayWindow manages a native Win32 window with an embedded WebView2 control.
// This window is used as a customer-facing display in a POS system.
//
// Key features:
// - Opens fullscreen on the secondary monitor (or primary if only one exists)
// - Borderless window with no title bar, resize, minimize, or maximize
// - Loads HTML content from strings (not URLs) via WebView2's NavigateToString
// - Recovers from WebView2 process crashes by recreating the control
// - Supports JavaScript execution
class CustomerDisplayWindow {
 public:
  using JavaScriptCallback = std::function<void(bool success, const std::wstring& result)>;

  CustomerDisplayWindow();
  ~CustomerDisplayWindow();

  // Disallow copy and assign
  CustomerDisplayWindow(const CustomerDisplayWindow&) = delete;
  CustomerDisplayWindow& operator=(const CustomerDisplayWindow&) = delete;

  // Opens the customer display window and loads the provided HTML content.
  // Returns true on success, false if the window or WebView2 fails to initialize.
  bool Open(const std::wstring& html);

  // Closes the customer display window and releases WebView2 resources.
  void Close();

  // Reloads the last HTML content that was loaded.
  void Reload();

  // Returns true if the window is currently open.
  bool IsOpen() const;

  // Executes JavaScript in the WebView2 context and returns the result via callback.
  void EvaluateJavaScript(const std::wstring& script, JavaScriptCallback callback);

 private:
  // Window message handler
  static LRESULT CALLBACK WindowProc(HWND hwnd, UINT msg, WPARAM wparam, LPARAM lparam);
  LRESULT HandleMessage(UINT msg, WPARAM wparam, LPARAM lparam);

  // Creates the native Win32 window on the target monitor
  bool CreateDisplayWindow();

  // Initializes the WebView2 environment and controller
  void InitializeWebView2();

  // Recreates the WebView2 controller after a crash
  void RecreateWebView2();

  // Loads HTML content into the WebView2
  void LoadHTML(const std::wstring& html);

  // Monitor enumeration callback
  static BOOL CALLBACK MonitorEnumProc(HMONITOR monitor, HDC hdc, LPRECT rect, LPARAM data);

  // Window handle
  HWND hwnd_ = nullptr;

  // WebView2 components
  wil::com_ptr<ICoreWebView2Environment> webview_environment_;
  wil::com_ptr<ICoreWebView2Controller> webview_controller_;
  wil::com_ptr<ICoreWebView2> webview_;

  // State
  std::wstring last_html_;
  bool is_open_ = false;
  bool is_initializing_webview_ = false;

  // Monitor information
  struct MonitorInfo {
    HMONITOR handle;
    RECT rect;
    int index;
  };
  std::vector<MonitorInfo> monitors_;
};

#endif  // RUNNER_CUSTOMER_DISPLAY_WINDOW_H_

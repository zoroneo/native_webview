#include "customer_display_window.h"

#include <windows.h>
#include <iostream>
#include <sstream>

namespace {
constexpr wchar_t kWindowClassName[] = L"CUSTOMER_DISPLAY_WINDOW";
constexpr wchar_t kWindowTitle[] = L"Customer Display";
}  // namespace

CustomerDisplayWindow::CustomerDisplayWindow() = default;

CustomerDisplayWindow::~CustomerDisplayWindow() {
  Close();
}

bool CustomerDisplayWindow::Open(const std::wstring& html) {
  if (is_open_) {
    // Already open, just reload with new content
    LoadHTML(html);
    return true;
  }

  last_html_ = html;

  if (!CreateDisplayWindow()) {
    return false;
  }

  is_open_ = true;

  // Initialize WebView2 asynchronously
  InitializeWebView2();

  return true;
}

void CustomerDisplayWindow::Close() {
  if (!is_open_) {
    return;
  }

  is_open_ = false;

  // Release WebView2 resources
  if (webview_controller_) {
    webview_controller_->Close();
    webview_controller_ = nullptr;
  }
  webview_ = nullptr;
  webview_environment_ = nullptr;

  // Destroy the window
  if (hwnd_) {
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
}

void CustomerDisplayWindow::Reload() {
  if (!is_open_ || last_html_.empty()) {
    return;
  }

  LoadHTML(last_html_);
}

bool CustomerDisplayWindow::IsOpen() const {
  return is_open_;
}

void CustomerDisplayWindow::EvaluateJavaScript(const std::wstring& script,
                                                JavaScriptCallback callback) {
  if (!webview_ || !is_open_) {
    if (callback) {
      callback(false, L"WebView not available");
    }
    return;
  }

  webview_->ExecuteScript(
      script.c_str(),
      Callback<ICoreWebView2ExecuteScriptCompletedHandler>(
          [callback](HRESULT result, LPCWSTR resultObjectAsJson) -> HRESULT {
            if (callback) {
              if (SUCCEEDED(result)) {
                callback(true, resultObjectAsJson ? resultObjectAsJson : L"");
              } else {
                std::wostringstream error_msg;
                error_msg << L"ExecuteScript failed with HRESULT: 0x"
                          << std::hex << result;
                callback(false, error_msg.str());
              }
            }
            return S_OK;
          })
          .Get());
}

bool CustomerDisplayWindow::CreateDisplayWindow() {
  // Register window class
  WNDCLASSW wc = {};
  wc.lpfnWndProc = WindowProc;
  wc.hInstance = GetModuleHandle(nullptr);
  wc.lpszClassName = kWindowClassName;
  wc.hCursor = LoadCursor(nullptr, IDC_ARROW);
  wc.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1);

  RegisterClassW(&wc);

  // Enumerate monitors to find the target display
  monitors_.clear();
  EnumDisplayMonitors(nullptr, nullptr, MonitorEnumProc,
                      reinterpret_cast<LPARAM>(this));

  // Select target monitor: prefer secondary (index 1), fallback to primary
  MonitorInfo target_monitor;
  if (monitors_.size() >= 2) {
    target_monitor = monitors_[1];  // Secondary monitor
    std::wcout << L"Opening customer display on secondary monitor\n";
  } else if (!monitors_.empty()) {
    target_monitor = monitors_[0];  // Primary monitor
    std::wcout << L"Only one monitor detected, using primary monitor\n";
  } else {
    std::wcerr << L"No monitors detected\n";
    return false;
  }

  // Create borderless fullscreen window on target monitor
  RECT window_rect = target_monitor.rect;
  int width = window_rect.right - window_rect.left;
  int height = window_rect.bottom - window_rect.top;

  // WS_POPUP creates a borderless window
  // WS_VISIBLE makes it visible immediately
  hwnd_ = CreateWindowExW(
      WS_EX_TOPMOST,  // Always on top
      kWindowClassName, kWindowTitle,
      WS_POPUP | WS_VISIBLE,  // Borderless, no resize/minimize/maximize
      window_rect.left, window_rect.top, width, height,
      nullptr,  // No parent
      nullptr,  // No menu
      GetModuleHandle(nullptr), this);

  if (!hwnd_) {
    std::wcerr << L"Failed to create window\n";
    return false;
  }

  // Show and update the window
  ShowWindow(hwnd_, SW_SHOW);
  UpdateWindow(hwnd_);

  return true;
}

void CustomerDisplayWindow::InitializeWebView2() {
  if (is_initializing_webview_) {
    return;
  }

  is_initializing_webview_ = false;

  // Create WebView2 environment with default options
  CreateCoreWebView2EnvironmentWithOptions(
      nullptr, nullptr, nullptr,
      Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
          [this](HRESULT result,
                 ICoreWebView2Environment* environment) -> HRESULT {
            if (!SUCCEEDED(result)) {
              std::wcerr << L"Failed to create WebView2 environment: 0x"
                         << std::hex << result << L"\n";
              return result;
            }

            webview_environment_ = environment;

            // Create WebView2 controller
            environment->CreateCoreWebView2Controller(
                hwnd_,
                Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
                    [this](HRESULT result,
                           ICoreWebView2Controller* controller) -> HRESULT {
                      if (!SUCCEEDED(result)) {
                        std::wcerr
                            << L"Failed to create WebView2 controller: 0x"
                            << std::hex << result << L"\n";
                        return result;
                      }

                      webview_controller_ = controller;
                      webview_controller_->get_CoreWebView2(&webview_);

                      // Configure WebView2 settings
                      wil::com_ptr<ICoreWebView2Settings> settings;
                      if (SUCCEEDED(webview_->get_Settings(&settings))) {
                        settings->put_IsScriptEnabled(TRUE);
                        settings->put_AreDefaultScriptDialogsEnabled(TRUE);
                        settings->put_IsWebMessageEnabled(TRUE);
                        settings->put_AreDefaultContextMenusEnabled(FALSE);
                        settings->put_AreDevToolsEnabled(TRUE);
                      }

                      // Size WebView2 to fill the window
                      RECT bounds;
                      GetClientRect(hwnd_, &bounds);
                      webview_controller_->put_Bounds(bounds);

                      // Handle process failure (crash recovery)
                      webview_->add_ProcessFailed(
                          Callback<ICoreWebView2ProcessFailedEventHandler>(
                              [this](
                                  ICoreWebView2* sender,
                                  ICoreWebView2ProcessFailedEventArgs* args)
                                  -> HRESULT {
                                std::wcerr
                                    << L"WebView2 process failed, recreating...\n";
                                RecreateWebView2();
                                return S_OK;
                              })
                              .Get(),
                          nullptr);

                      // Load the initial HTML content
                      if (!last_html_.empty()) {
                        LoadHTML(last_html_);
                      }

                      is_initializing_webview_ = false;
                      std::wcout << L"WebView2 initialized successfully\n";

                      return S_OK;
                    })
                    .Get());

            return S_OK;
          })
          .Get());
}

void CustomerDisplayWindow::RecreateWebView2() {
  // Release existing WebView2
  if (webview_controller_) {
    webview_controller_->Close();
    webview_controller_ = nullptr;
  }
  webview_ = nullptr;

  // Reinitialize WebView2
  InitializeWebView2();
}

void CustomerDisplayWindow::LoadHTML(const std::wstring& html) {
  if (!webview_) {
    // WebView2 not ready yet, store HTML and wait
    last_html_ = html;
    return;
  }

  last_html_ = html;

  // Use NavigateToString to load HTML from string (not URL)
  HRESULT hr = webview_->NavigateToString(html.c_str());
  if (!SUCCEEDED(hr)) {
    std::wcerr << L"Failed to navigate to HTML string: 0x" << std::hex << hr
               << L"\n";
  }
}

LRESULT CALLBACK CustomerDisplayWindow::WindowProc(HWND hwnd, UINT msg,
                                                    WPARAM wparam,
                                                    LPARAM lparam) {
  if (msg == WM_CREATE) {
    auto* create_struct = reinterpret_cast<CREATESTRUCT*>(lparam);
    SetWindowLongPtr(hwnd, GWLP_USERDATA,
                     reinterpret_cast<LONG_PTR>(create_struct->lpCreateParams));
    return 0;
  }

  auto* window = reinterpret_cast<CustomerDisplayWindow*>(
      GetWindowLongPtr(hwnd, GWLP_USERDATA));

  if (window) {
    return window->HandleMessage(msg, wparam, lparam);
  }

  return DefWindowProc(hwnd, msg, wparam, lparam);
}

LRESULT CustomerDisplayWindow::HandleMessage(UINT msg, WPARAM wparam,
                                              LPARAM lparam) {
  switch (msg) {
    case WM_SIZE:
      // Resize WebView2 to match window size
      if (webview_controller_) {
        RECT bounds;
        GetClientRect(hwnd_, &bounds);
        webview_controller_->put_Bounds(bounds);
      }
      return 0;

    case WM_CLOSE:
      // Prevent closing via Alt+F4 or close button (window is borderless anyway)
      return 0;

    case WM_DESTROY:
      is_open_ = false;
      return 0;

    default:
      return DefWindowProc(hwnd_, msg, wparam, lparam);
  }
}

BOOL CALLBACK CustomerDisplayWindow::MonitorEnumProc(HMONITOR monitor, HDC hdc,
                                                      LPRECT rect,
                                                      LPARAM data) {
  auto* window = reinterpret_cast<CustomerDisplayWindow*>(data);

  MonitorInfo info;
  info.handle = monitor;
  info.rect = *rect;
  info.index = static_cast<int>(window->monitors_.size());

  window->monitors_.push_back(info);

  return TRUE;  // Continue enumeration
}

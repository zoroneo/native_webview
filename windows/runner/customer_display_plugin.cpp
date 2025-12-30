#include "customer_display_plugin.h"

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <codecvt>
#include <locale>
#include <sstream>

namespace {
constexpr char kChannelName[] = "com.native_webview/customer_display";
constexpr char kMethodOpenDisplay[] = "openDisplay";
constexpr char kMethodCloseDisplay[] = "closeDisplay";
constexpr char kMethodReload[] = "reload";
constexpr char kMethodIsOpen[] = "isOpen";
constexpr char kMethodEvaluateJavaScript[] = "evaluateJavaScript";
constexpr char kArgHtml[] = "html";
constexpr char kArgScript[] = "script";
constexpr char kResultSuccess[] = "success";
constexpr char kResultResult[] = "result";
constexpr char kResultIsOpen[] = "isOpen";
}  // namespace

// static
void CustomerDisplayPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto plugin = std::make_unique<CustomerDisplayPlugin>();

  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      registrar->messenger(), kChannelName,
      &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  // Keep plugin alive for the lifetime of the registrar
  registrar->AddPlugin(std::move(plugin));
}

CustomerDisplayPlugin::CustomerDisplayPlugin()
    : customer_display_window_(std::make_unique<CustomerDisplayWindow>()) {}

CustomerDisplayPlugin::~CustomerDisplayPlugin() = default;

void CustomerDisplayPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = method_call.method_name();

  if (method == kMethodOpenDisplay) {
    const auto* args = std::get_if<flutter::EncodableMap>(method_call.arguments());
    if (!args) {
      result->Error("INVALID_ARGUMENTS", "Arguments must be a map");
      return;
    }
    HandleOpenDisplay(*args, std::move(result));
  } else if (method == kMethodCloseDisplay) {
    HandleCloseDisplay(std::move(result));
  } else if (method == kMethodReload) {
    HandleReload(std::move(result));
  } else if (method == kMethodIsOpen) {
    HandleIsOpen(std::move(result));
  } else if (method == kMethodEvaluateJavaScript) {
    const auto* args = std::get_if<flutter::EncodableMap>(method_call.arguments());
    if (!args) {
      result->Error("INVALID_ARGUMENTS", "Arguments must be a map");
      return;
    }
    HandleEvaluateJavaScript(*args, std::move(result));
  } else {
    result->NotImplemented();
  }
}

void CustomerDisplayPlugin::HandleOpenDisplay(
    const flutter::EncodableMap& args,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  // Extract HTML argument
  auto html_it = args.find(flutter::EncodableValue(kArgHtml));
  if (html_it == args.end()) {
    result->Error("MISSING_ARGUMENT", "Missing 'html' argument");
    return;
  }

  const auto* html_str = std::get_if<std::string>(&html_it->second);
  if (!html_str) {
    result->Error("INVALID_ARGUMENT", "'html' must be a string");
    return;
  }

  // Convert UTF-8 to UTF-16 for Windows APIs
  std::wstring html_wide = Utf8ToWide(*html_str);

  // Open the customer display window
  bool success = customer_display_window_->Open(html_wide);

  if (success) {
    flutter::EncodableMap response;
    response[flutter::EncodableValue(kResultIsOpen)] =
        flutter::EncodableValue(true);
    result->Success(flutter::EncodableValue(response));
  } else {
    result->Error("OPEN_FAILED", "Failed to open customer display window");
  }
}

void CustomerDisplayPlugin::HandleCloseDisplay(
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  customer_display_window_->Close();

  flutter::EncodableMap response;
  response[flutter::EncodableValue(kResultIsOpen)] =
      flutter::EncodableValue(false);
  result->Success(flutter::EncodableValue(response));
}

void CustomerDisplayPlugin::HandleReload(
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  customer_display_window_->Reload();
  result->Success();
}

void CustomerDisplayPlugin::HandleIsOpen(
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  bool is_open = customer_display_window_->IsOpen();

  flutter::EncodableMap response;
  response[flutter::EncodableValue(kResultIsOpen)] =
      flutter::EncodableValue(is_open);
  result->Success(flutter::EncodableValue(response));
}

void CustomerDisplayPlugin::HandleEvaluateJavaScript(
    const flutter::EncodableMap& args,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  // Extract script argument
  auto script_it = args.find(flutter::EncodableValue(kArgScript));
  if (script_it == args.end()) {
    result->Error("MISSING_ARGUMENT", "Missing 'script' argument");
    return;
  }

  const auto* script_str = std::get_if<std::string>(&script_it->second);
  if (!script_str) {
    result->Error("INVALID_ARGUMENT", "'script' must be a string");
    return;
  }

  // Convert UTF-8 to UTF-16
  std::wstring script_wide = Utf8ToWide(*script_str);

  // Execute JavaScript and capture result
  // Note: We need to move the result pointer into the lambda
  auto result_ptr = std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>(
      std::move(result));

  customer_display_window_->EvaluateJavaScript(
      script_wide,
      [this, result_ptr](bool success, const std::wstring& js_result) {
        flutter::EncodableMap response;
        response[flutter::EncodableValue(kResultSuccess)] =
            flutter::EncodableValue(success);

        if (success) {
          // Convert result back to UTF-8
          std::string result_utf8 = WideToUtf8(js_result);
          response[flutter::EncodableValue(kResultResult)] =
              flutter::EncodableValue(result_utf8);
          result_ptr->Success(flutter::EncodableValue(response));
        } else {
          std::string error_utf8 = WideToUtf8(js_result);
          result_ptr->Error("EVALUATION_FAILED", error_utf8);
        }
      });
}

std::wstring CustomerDisplayPlugin::Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) {
    return std::wstring();
  }

  int size_needed = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                         static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring result(size_needed, 0);
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      &result[0], size_needed);
  return result;
}

std::string CustomerDisplayPlugin::WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) {
    return std::string();
  }

  int size_needed = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                                         static_cast<int>(wide.size()), nullptr, 0,
                                         nullptr, nullptr);
  std::string result(size_needed, 0);
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                      &result[0], size_needed, nullptr, nullptr);
  return result;
}

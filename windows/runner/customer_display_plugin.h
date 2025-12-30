#ifndef RUNNER_CUSTOMER_DISPLAY_PLUGIN_H_
#define RUNNER_CUSTOMER_DISPLAY_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <string>

#include "customer_display_window.h"

// CustomerDisplayPlugin handles the Flutter MethodChannel communication
// for the customer display feature. It bridges Flutter method calls to
// the native CustomerDisplayWindow implementation.
//
// MethodChannel: com.native_webview/customer_display
// Supported methods:
// - openDisplay({html: String}): Opens the customer display with HTML content
// - closeDisplay(): Closes the customer display
// - reload(): Reloads the current HTML content
// - isOpen(): Returns whether the display is currently open
// - evaluateJavaScript({script: String}): Executes JavaScript and returns result
class CustomerDisplayPlugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  CustomerDisplayPlugin();
  virtual ~CustomerDisplayPlugin();

  // Disallow copy and assign
  CustomerDisplayPlugin(const CustomerDisplayPlugin&) = delete;
  CustomerDisplayPlugin& operator=(const CustomerDisplayPlugin&) = delete;

 private:
  // Handles method calls from Flutter
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Method handlers
  void HandleOpenDisplay(
      const flutter::EncodableMap& args,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void HandleCloseDisplay(
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void HandleReload(
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void HandleIsOpen(
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void HandleEvaluateJavaScript(
      const flutter::EncodableMap& args,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Utility: Convert std::string (UTF-8) to std::wstring (UTF-16)
  std::wstring Utf8ToWide(const std::string& utf8);

  // Utility: Convert std::wstring (UTF-16) to std::string (UTF-8)
  std::string WideToUtf8(const std::wstring& wide);

  std::unique_ptr<CustomerDisplayWindow> customer_display_window_;
};

#endif  // RUNNER_CUSTOMER_DISPLAY_PLUGIN_H_

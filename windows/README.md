# Windows Customer Display Implementation

This document describes the Windows native implementation of the customer display feature for the POS system.

## Overview

The Windows implementation creates a **second native window** that hosts a **WebView2** browser control. This window is used as a customer-facing display and is completely independent of the Flutter UI window.

## Architecture

### Components

1. **CustomerDisplayWindow** ([customer_display_window.h](runner/customer_display_window.h) / [.cpp](runner/customer_display_window.cpp))
   - Manages the native Win32 window (HWND)
   - Handles monitor detection and selection
   - Initializes and manages WebView2 environment and controller
   - Loads HTML content via `NavigateToString` (in-memory rendering)
   - Provides crash recovery for WebView2 process failures
   - Exposes APIs: `Open(html)`, `Close()`, `Reload()`, `IsOpen()`, `EvaluateJavaScript(script, callback)`

2. **CustomerDisplayPlugin** ([customer_display_plugin.h](runner/customer_display_plugin.h) / [.cpp](runner/customer_display_plugin.cpp))
   - Implements Flutter MethodChannel: `com.native_webview/customer_display`
   - Routes Flutter method calls to `CustomerDisplayWindow`
   - Handles UTF-8 ↔ UTF-16 string conversion for Windows APIs
   - Validates arguments and returns results/errors to Flutter

### MethodChannel API

**Channel Name:** `com.native_webview/customer_display`

**Methods:**
- `openDisplay({html: String})` → Opens window and loads HTML content
  - Returns: `{isOpen: bool}`
- `closeDisplay()` → Closes the window
  - Returns: `{isOpen: bool}`
- `reload()` → Reloads the current HTML content
- `isOpen()` → Checks if window is open
  - Returns: `{isOpen: bool}`
- `evaluateJavaScript({script: String})` → Executes JavaScript in WebView2
  - Returns: `{success: bool, result: String}` on success
  - Returns: `FlutterError` on failure

## Window Behavior

### Monitor Selection
- **Primary Goal:** Open fullscreen on the **second monitor** (for customer-facing display)
- **Fallback:** If only one monitor exists, use the **primary monitor**
- **Implementation:** Uses `EnumDisplayMonitors` Win32 API to enumerate displays

### Window Style
- **Borderless:** No title bar, no window frame (`WS_POPUP` style)
- **Fullscreen:** Spans the entire target monitor
- **Always on Top:** `WS_EX_TOPMOST` extended style
- **No Resize/Minimize/Maximize:** Disabled via window styles
- **Prevent Closing:** `WM_CLOSE` message is blocked

### WebView2 Features
- **HTML Loading:** Uses `NavigateToString` API (no external URLs)
- **JavaScript:** Enabled (`IsScriptEnabled = TRUE`)
- **Developer Tools:** Enabled for debugging (`AreDevToolsEnabled = TRUE`)
- **Context Menu:** Disabled (`AreDefaultContextMenusEnabled = FALSE`)
- **Crash Recovery:** Automatically recreates WebView2 controller on process failure
- **Runtime:** Uses the system-installed WebView2 Evergreen runtime

## Build Configuration

### CMakeLists.txt Changes

1. **Added Source Files** ([runner/CMakeLists.txt](runner/CMakeLists.txt))
   ```cmake
   add_executable(${BINARY_NAME} WIN32
     # ... existing files ...
     "customer_display_window.cpp"
     "customer_display_plugin.cpp"
   )
   ```

2. **WebView2 SDK Integration** (via NuGet)
   - Downloads `Microsoft.Web.WebView2` version `1.0.2651.64` at build time
   - Links `WebView2LoaderStatic.lib` (static loader)
   - Includes WebView2 headers from NuGet package

### Plugin Registration

Modified [flutter/generated_plugin_registrant.cc](flutter/generated_plugin_registrant.cc):
```cpp
#include <../runner/customer_display_plugin.h>

void RegisterPlugins(flutter::PluginRegistry* registry) {
  CustomerDisplayPlugin::RegisterWithRegistrar(
      registry->GetRegistrarForPlugin("CustomerDisplayPlugin"));
}
```

## Requirements

### Runtime Dependencies
- **WebView2 Runtime:** Must be installed on the target Windows machine
  - **Evergreen Runtime:** Auto-updates, recommended for production
  - **Fixed Version:** Can be bundled with the application
  - **Download:** https://developer.microsoft.com/en-us/microsoft-edge/webview2/

### Build Dependencies
- **Visual Studio 2019 or later** with C++ desktop development workload
- **Windows 10 SDK** (version 10.0.19041.0 or later)
- **CMake 3.14 or later**
- **Flutter SDK** (for Windows desktop)

## Error Handling

### WebView2 Initialization Failures
- If WebView2 runtime is not installed, `CreateCoreWebView2Environment` will fail
- Error is logged to console: `Failed to create WebView2 environment`
- Returns `OPEN_FAILED` error to Flutter

### WebView2 Process Crashes
- Detected via `ProcessFailed` event handler
- Automatically recreates the WebView2 controller
- Reloads the last HTML content
- Logged to console: `WebView2 process failed, recreating...`

### Monitor Detection Failures
- If no monitors are detected (rare edge case), returns `false` from `Open()`
- Logged to console: `No monitors detected`

## Testing

### Manual Testing
1. **Single Monitor:**
   - Open customer display → Should appear fullscreen on primary monitor

2. **Multiple Monitors:**
   - Open customer display → Should appear fullscreen on **second monitor**
   - Primary monitor should show the main Flutter application

3. **WebView2 Crash:**
   - Open developer tools (F12) → Navigate to console
   - Execute `chrome.crashTab()` → WebView2 should recover automatically

4. **JavaScript Execution:**
   - Open display with HTML containing `<div id="test">Hello</div>`
   - Execute: `document.getElementById('test').textContent = 'Updated'`
   - Verify text changes in the display

### Automated Testing
- **Unit Tests:** Not currently implemented (requires Windows test environment)
- **Integration Tests:** Test via Flutter integration tests calling MethodChannel

## Limitations

1. **No Flutter UI Rendering:** This window cannot render Flutter widgets
2. **Single Window:** Only one customer display window at a time
3. **HTML-Only Content:** Cannot load external URLs (security by design)
4. **Windows 10+:** Requires Windows 10 version 1803 or later for WebView2

## Future Enhancements

1. **Custom User Agent:** Configure WebView2 user agent string
2. **Hardware Acceleration:** Enable/disable GPU rendering
3. **Window Positioning:** Support custom monitor selection (not just second monitor)
4. **Multi-Window:** Support multiple customer display windows
5. **WebView2 Bundling:** Include fixed version runtime in the installer
6. **Offline Assets:** Support loading local files via custom protocol handler

## References

- [WebView2 Documentation](https://docs.microsoft.com/en-us/microsoft-edge/webview2/)
- [Flutter Platform Channels](https://docs.flutter.dev/development/platform-integration/platform-channels)
- [Win32 Window Management](https://docs.microsoft.com/en-us/windows/win32/winmsg/windows)
- [Multiple Monitor Support](https://docs.microsoft.com/en-us/windows/win32/gdi/multiple-display-monitors)

## Troubleshooting

### Build Errors

**Error:** `Cannot find WebView2.h`
- **Solution:** Ensure WebView2 NuGet package downloads successfully during CMake configuration
- **Check:** `build/packages/Microsoft.Web.WebView2.*` directory exists

**Error:** `Unresolved external symbol CreateCoreWebView2Environment`
- **Solution:** Verify `WebView2LoaderStatic.lib` is linked correctly in CMakeLists.txt
- **Check:** Architecture (x64 vs x86) matches your build configuration

### Runtime Errors

**Error:** `Failed to create WebView2 environment`
- **Solution:** Install WebView2 Runtime from Microsoft
- **Check:** Run `reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"` to verify installation

**Error:** Window opens on wrong monitor
- **Solution:** Verify monitor enumeration order with `EnumDisplayMonitors`
- **Debug:** Add logging to `MonitorEnumProc` to print monitor indices and rects

## License

This implementation follows the same license as the main Flutter application.

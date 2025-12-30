# Native Customer Display - Implementation Guide

## Overview

This implementation provides a **native macOS window with WKWebView** for displaying customer-facing content in a POS system. The window runs independently of Flutter and can be displayed on a secondary monitor in fullscreen mode.

## Architecture

### Native Layer (Swift)

#### CustomerDisplayWindowController.swift

- Manages the NSWindow and WKWebView lifecycle
- Detects available screens using `NSScreen.screens`
- Creates borderless, fullscreen window on secondary monitor (or main if unavailable)
- Handles WebView crashes with auto-reload
- Window properties:
  - Borderless and non-resizable
  - `NSWindow.Level.floating` - above normal windows
  - Hidden title bar and traffic lights
  - Fullscreen on target monitor

#### CustomerDisplayPlugin.swift

- FlutterPlugin implementation
- Bridges Flutter MethodChannel to CustomerDisplayWindowController
- Channel name: `com.native_webview/customer_display`
- Methods:
  - `openDisplay(url: String)` - Opens display window
  - `closeDisplay()` - Closes display window
  - `reload()` - Reloads WebView content
  - `isOpen()` - Checks window status

### Flutter Layer (Dart)

#### customer_display_service.dart

- Dart service wrapping the MethodChannel
- Type-safe API with error handling
- Methods mirror native side
- Custom exception: `CustomerDisplayException`

#### main.dart

- Demo UI with controls for testing
- URL input field
- Open/Close/Reload buttons
- Status display with loading indicator

## Entitlements

Both Debug and Release profiles include:

- `com.apple.security.network.client` - Required for WKWebView outgoing requests
- `com.apple.security.network.server` - Required for local server communication
- `com.apple.security.app-sandbox` - macOS sandboxing
- `com.apple.security.cs.allow-jit` - Required for Flutter

## Usage

### Basic Example

```dart
import 'services/customer_display_service.dart';

final displayService = CustomerDisplayService();

// Open display on secondary monitor
await displayService.openDisplay('http://127.0.0.1:8080');

// Reload content
await displayService.reload();

// Close display
await displayService.closeDisplay();

// Check status
final isOpen = await displayService.isOpen();
```

### Error Handling

```dart
try {
  await displayService.openDisplay('http://127.0.0.1:8080');
} on CustomerDisplayException catch (e) {
  print('Error: ${e.message} (${e.code})');
}
```

## Screen Detection Logic

1. If multiple screens detected: Uses second screen (`NSScreen.screens[1]`)
2. If only one screen: Uses main screen (`NSScreen.screens[0]`)
3. Window automatically enters fullscreen on the target screen

## WebView Crash Recovery

The `webViewWebContentProcessDidTerminate` delegate method automatically reloads the URL if the WebView process crashes, ensuring display resilience.

## Communication Patterns

### Current: Flutter → Native

- Flutter calls native methods via MethodChannel
- Native controls window lifecycle

### Future: WebView ↔ Flutter

For bidirectional communication between the WebView content and Flutter:

**Option A: WebSocket (Recommended for POS)**

```javascript
// In WebView content
const ws = new WebSocket('ws://127.0.0.1:8080/pos-events');
ws.send(JSON.stringify({ event: 'itemScanned', data: {...} }));
```

**Option B: WKScriptMessageHandler**
Add message handler in CustomerDisplayWindowController:

```swift
let contentController = WKUserContentController()
contentController.add(self, name: "flutterMessage")
webViewConfiguration.userContentController = contentController
```

## Testing

1. Run the app: `flutter run -d macos`
2. Enter a URL (e.g., `http://127.0.0.1:8080`)
3. Click "Open Display"
4. The window should appear on your secondary monitor in fullscreen
5. Test reload and close functions

## Limitations & Future Enhancements

### Current Limitations

- No screen hot-plug detection (window won't auto-migrate if screens change)
- No direct WebView → Flutter messaging (add WKScriptMessageHandler if needed)
- Window level is fixed at `.floating`

### Potential Enhancements

1. **Screen hot-plug handling**: Listen to `NSApplication.didChangeScreenParametersNotification`
2. **Window level customization**: Make window level configurable via MethodChannel
3. **WebView JavaScript bridge**: Implement WKScriptMessageHandler for bidirectional messaging
4. **Window state persistence**: Save/restore window position and URL
5. **Multiple displays**: Support opening multiple customer displays simultaneously

## File Structure

```
lib/
  main.dart                                    # Demo UI
  services/
    customer_display_service.dart              # Dart MethodChannel service

macos/Runner/
  CustomerDisplayWindowController.swift        # Window controller
  CustomerDisplayPlugin.swift                  # Flutter plugin
  MainFlutterWindow.swift                      # Plugin registration
  DebugProfile.entitlements                    # Debug entitlements
  Release.entitlements                         # Release entitlements
```

## Troubleshooting

### Window doesn't appear

- Check Console.app for logs starting with "CustomerDisplayWindowController:"
- Verify URL is valid (http:// or https://)
- Check network entitlements are present

### WebView shows blank screen

- Verify the server at the URL is running
- Check macOS firewall settings
- Look for CORS issues in Safari Web Inspector

### Can't debug WebView content

- Right-click the WebView window
- Select "Inspect Element" (if Developer menu is enabled in Safari)
- Use Safari's Web Inspector for debugging

## Production Considerations

1. **Error reporting**: Integrate crash reporting for WebView crashes
2. **Monitoring**: Add health checks for the WebView connection
3. **Security**: Validate URLs before opening (whitelist approach)
4. **Performance**: Monitor WebView memory usage
5. **User experience**: Add loading indicators and error messages

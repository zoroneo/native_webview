# Customer Display Usage Guide

## Overview

This Flutter macOS application provides a native customer-facing display window for POS systems. The display opens on the secondary monitor (if available) and shows HTML content rendered in a WKWebView.

## Architecture

```
Flutter (Dart)
    ↓ MethodChannel
CustomerDisplayPlugin (Swift)
    ↓
CustomerDisplayWindowController (Swift)
    ↓
NSWindow + WKWebView (AppKit + WebKit)
```

## Key Features

- ✅ Opens on **second monitor** automatically (fallback to main)
- ✅ Loads **HTML strings** (not URLs) via `loadHTMLString`
- ✅ **Borderless, fullscreen** window
- ✅ **JavaScript execution** enabled
- ✅ **GPU accelerated** rendering
- ✅ Push **live updates** via JavaScript evaluation
- ✅ Safe **cleanup** on window close

## Basic Usage

### 1. Open Customer Display

```dart
import 'package:native_webview/services/customer_display_service.dart';

final service = CustomerDisplayService();

// Create HTML content
const html = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <style>
    body {
      margin: 0;
      padding: 40px;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto;
      background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
      color: white;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      height: 100vh;
    }
    .total {
      font-size: 72px;
      font-weight: bold;
      margin: 20px 0;
    }
    .items {
      font-size: 24px;
      opacity: 0.9;
    }
  </style>
</head>
<body>
  <div class="items">Your Order</div>
  <div class="total" id="total">\$0.00</div>
  <script>
    function updateTotal(amount) {
      document.getElementById('total').textContent = '\$' + amount.toFixed(2);
    }
  </script>
</body>
</html>
''';

// Open the display
try {
  await service.openDisplay(html);
  print('Customer display opened successfully');
} catch (e) {
  print('Error opening display: $e');
}
```

### 2. Update Content Dynamically

```dart
// Update the total without reloading the entire HTML
await service.evaluateJavaScript('updateTotal(49.99)');
```

### 3. Check Display Status

```dart
final isOpen = await service.isOpen();
if (isOpen) {
  print('Display is currently open');
}
```

### 4. Reload Display

```dart
// Reload the current HTML content
await service.reload();
```

### 5. Close Display

```dart
await service.closeDisplay();
```

## Advanced Usage

### Loading Assets from App Bundle

The `baseURL` in `loadHTMLString` allows loading CSS, JavaScript, and images from your app bundle:

**Swift (native):**
```swift
let baseURL = Bundle.main.resourceURL ?? Bundle.main.bundleURL
webView.loadHTMLString(html, baseURL: baseURL)
```

**HTML with relative paths:**
```html
<!DOCTYPE html>
<html>
<head>
  <link rel="stylesheet" href="styles/customer_display.css">
  <script src="scripts/animations.js"></script>
</head>
<body>
  <img src="images/logo.png" alt="Logo">
</body>
</html>
```

### JavaScript Communication Pattern

**Flutter → JavaScript (push updates):**
```dart
// Send data to WebView
await service.evaluateJavaScript('''
  window.updateCart({
    items: [
      { name: 'Coffee', price: 4.99 },
      { name: 'Croissant', price: 3.50 }
    ],
    total: 8.49
  });
''');
```

**JavaScript (receive updates):**
```javascript
window.updateCart = function(data) {
  const itemsHtml = data.items
    .map(item => `<li>${item.name} - $${item.price}</li>`)
    .join('');
  
  document.getElementById('items').innerHTML = itemsHtml;
  document.getElementById('total').textContent = `$${data.total}`;
};
```

### Error Handling

```dart
try {
  await service.openDisplay(html);
} on CustomerDisplayException catch (e) {
  // Handle specific customer display errors
  switch (e.code) {
    case 'INVALID_HTML':
      print('HTML content is invalid or empty');
      break;
    case 'OPEN_FAILED':
      print('Failed to open window (no screen available?)');
      break;
    default:
      print('Unknown error: ${e.message}');
  }
} catch (e) {
  // Handle other errors
  print('Unexpected error: $e');
}
```

## Screen Selection Logic

The window controller uses this logic to select the display:

```swift
// If 1 monitor: use main screen (screens[0])
// If 2+ monitors: use second screen (screens[1])
```

**Typical POS Setup:**
- `screens[0]` = Primary monitor (cashier/operator UI)
- `screens[1]` = Secondary monitor (customer-facing display)

## Window Properties

| Property | Value | Purpose |
|----------|-------|---------|
| Style Mask | `.borderless`, `.fullSizeContentView` | No title bar or controls |
| Movable | `false` | Prevent dragging |
| Level | `.floating` | Above normal windows |
| Collection Behavior | `.canJoinAllSpaces`, `.fullScreenAuxiliary` | Visible across all Spaces |
| Background | `.black` | Black background while loading |

## WKWebView Configuration

| Setting | Value | Purpose |
|---------|-------|---------|
| JavaScript | Enabled | Run interactive content |
| JavaScript Windows | Disabled | Prevent popup windows |
| AirPlay | Disabled | Local display only |
| Media Playback | Auto-play allowed | No user interaction required |
| Magnification | Disabled | Fixed scale |
| Back/Forward Gestures | Disabled | Prevent navigation |

## Best Practices

### 1. HTML Structure
```html
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    /* Always set body to 100vh for fullscreen */
    body {
      margin: 0;
      height: 100vh;
      overflow: hidden;
    }
  </style>
</head>
<body>
  <!-- Your content -->
</body>
</html>
```

### 2. Responsive Design
```css
/* Use viewport units for scalability */
.price {
  font-size: 10vw; /* 10% of viewport width */
}

/* Handle different aspect ratios */
@media (orientation: landscape) {
  .container { flex-direction: row; }
}

@media (orientation: portrait) {
  .container { flex-direction: column; }
}
```

### 3. Performance
- Minimize DOM updates by batching changes
- Use CSS transitions for smooth animations
- Avoid heavy JavaScript computations
- Preload images and assets

### 4. Lifecycle Management
```dart
class CustomerDisplayManager {
  final service = CustomerDisplayService();
  
  Future<void> initialize() async {
    // Open on app start
    await service.openDisplay(initialHTML);
  }
  
  Future<void> dispose() async {
    // Clean up on app close
    await service.closeDisplay();
  }
  
  Future<void> updateDisplay(CartData cart) async {
    // Push incremental updates
    final isOpen = await service.isOpen();
    if (isOpen) {
      await service.evaluateJavaScript('updateCart(${cart.toJson()})');
    }
  }
}
```

## Troubleshooting

### Display not appearing on second monitor
- Check `NSScreen.screens.count` in logs
- Verify second monitor is connected and recognized by macOS
- Check System Preferences → Displays → Arrangement

### HTML not rendering
- Verify HTML is valid (no syntax errors)
- Check Console for JavaScript errors
- Ensure `baseURL` is set correctly for relative paths

### JavaScript not executing
- Confirm `javaScriptEnabled = true` in `WKWebViewConfiguration.preferences`
- Check for JavaScript syntax errors in Safari Web Inspector
- Use `console.log()` and check native logs

### Window appears on wrong screen
- Logs show "Using secondary screen" but window is elsewhere
- This may happen if displays are mirrored in System Preferences
- Check "Arrangement" tab and ensure "Mirror Displays" is off

## Testing

### Manual Testing
1. Connect second monitor
2. Run app: `flutter run -d macos`
3. Trigger display open from Flutter UI
4. Verify window appears on second monitor
5. Test dynamic updates via evaluateJavaScript
6. Disconnect second monitor and verify fallback to main screen

### Unit Testing
```dart
// Mock the MethodChannel for testing
testWidgets('CustomerDisplayService opens display', (tester) async {
  final service = CustomerDisplayService();
  
  // Setup mock
  const channel = MethodChannel('com.native_webview/customer_display');
  channel.setMockMethodCallHandler((call) async {
    if (call.method == 'openDisplay') {
      return {'success': true};
    }
    return null;
  });
  
  // Test
  await service.openDisplay('<html></html>');
  
  // Verify no exception thrown
});
```

## API Reference

### CustomerDisplayService

#### Methods

##### `openDisplay(String html)`
Opens the customer display window with HTML content.

**Parameters:**
- `html`: HTML string to load (must not be empty)

**Throws:**
- `CustomerDisplayException` if opening fails

---

##### `closeDisplay()`
Closes the customer display window.

**Throws:**
- `CustomerDisplayException` if closing fails

---

##### `reload()`
Reloads the current HTML content.

**Throws:**
- `CustomerDisplayException` if no window is open

---

##### `isOpen()`
Checks if the window is currently open.

**Returns:**
- `Future<bool>`: `true` if open, `false` otherwise

---

##### `evaluateJavaScript(String script)`
Executes JavaScript in the WebView.

**Parameters:**
- `script`: JavaScript code to execute

**Returns:**
- `Future<dynamic>`: Result of the evaluation

**Throws:**
- `CustomerDisplayException` if evaluation fails

### CustomerDisplayException

Exception thrown when operations fail.

**Properties:**
- `message`: Human-readable error message
- `code`: Platform-specific error code (optional)

## Example App

See [lib/main.dart](lib/main.dart) for a complete example implementation.

## License

MIT License - see LICENSE file for details.

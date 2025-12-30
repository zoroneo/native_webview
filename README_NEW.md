# Native WebView POS - Customer Display

A Flutter macOS desktop application that creates a **second native window** with WKWebView for customer-facing displays in POS (Point of Sale) systems.

## ✨ Features

- 🖥️ **Dual Monitor Support** - Automatically opens on secondary monitor (fallback to main)
- 🎨 **HTML Content Loading** - Load custom HTML strings via `loadHTMLString(_:baseURL:)`
- 🚀 **GPU Accelerated** - WKWebView with hardware acceleration
- ⚡ **JavaScript Execution** - Push live updates without full reload
- 🎯 **Fullscreen Borderless** - Clean, professional customer-facing display
- 🔒 **Secure** - No URL loading, content controlled by Flutter
- 🔄 **Auto-Recovery** - Handles WebView crashes gracefully

## 🏗️ Architecture

```
┌─────────────────────────────────────┐
│     Flutter App (lib/main.dart)     │
│  ┌───────────────────────────────┐  │
│  │ CustomerDisplayService (Dart) │  │
│  └──────────┬────────────────────┘  │
│             │ MethodChannel         │
└─────────────┼─────────────────────────┘
              │
┌─────────────▼─────────────────────────┐
│   macOS Native (Swift)                │
│  ┌───────────────────────────────┐   │
│  │  CustomerDisplayPlugin        │   │
│  │  (MethodChannel Handler)      │   │
│  └──────────┬────────────────────┘   │
│             │                         │
│  ┌──────────▼────────────────────┐   │
│  │ CustomerDisplayWindowController│  │
│  │  - NSWindow (Borderless)       │  │
│  │  - WKWebView (JavaScript)      │  │
│  │  - Screen Selection Logic      │  │
│  └────────────────────────────────┘   │
└───────────────────────────────────────┘
```

## 📋 Requirements

- macOS 10.15 (Catalina) or later
- Flutter 3.0+
- Xcode 13+
- Dual monitor setup (optional, works with single monitor)

## 🚀 Quick Start

### 1. Clone and Setup

```bash
cd /Users/tuthanhnguyen/Workspace/Flutter/native_webview
flutter pub get
```

### 2. Run the App

```bash
flutter run -d macos
```

### 3. Test Customer Display

1. Click **"Open Display"** - Window appears on second monitor
2. Adjust the total with the slider
3. Click **"Show Items"** to display a sample cart
4. Click **"Close Display"** when done

## 💻 Usage

### Basic Example

```dart
import 'package:native_webview/services/customer_display_service.dart';

final service = CustomerDisplayService();

// Open display with HTML content
const html = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body {
      background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
      color: white;
      font-family: system-ui;
      display: flex;
      align-items: center;
      justify-content: center;
      height: 100vh;
    }
    .total { font-size: 10vw; }
  </style>
</head>
<body>
  <div class="total" id="total">\$0.00</div>
  <script>
    function updateTotal(amount) {
      document.getElementById('total').textContent = '\$' + amount.toFixed(2);
    }
  </script>
</body>
</html>
''';

await service.openDisplay(html);

// Update total dynamically
await service.evaluateJavaScript('updateTotal(49.99)');

// Close display
await service.closeDisplay();
```

### Advanced Example

```dart
// Update with cart items
await service.evaluateJavaScript('''
  updateDisplay({
    items: [
      {name: "Coffee", price: 4.99},
      {name: "Croissant", price: 3.50}
    ],
    total: 8.49
  });
''');
```

## 🎨 Customization

### HTML Template Best Practices

```html
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    /* Use viewport units for responsive scaling */
    body {
      margin: 0;
      height: 100vh;
      overflow: hidden;
    }
    
    .price {
      font-size: 10vw; /* Scales with screen size */
    }
  </style>
</head>
<body>
  <!-- Your content -->
</body>
</html>
```

### Loading Assets from Bundle

Place assets in `macos/Runner/Assets.xcassets/` and reference them:

```html
<img src="images/logo.png" alt="Logo">
<link rel="stylesheet" href="styles/customer.css">
<script src="scripts/animations.js"></script>
```

## 📚 API Reference

### CustomerDisplayService

#### Methods

| Method | Description | Returns |
|--------|-------------|---------|
| `openDisplay(String html)` | Opens display with HTML content | `Future<void>` |
| `closeDisplay()` | Closes the display window | `Future<void>` |
| `reload()` | Reloads current HTML | `Future<void>` |
| `isOpen()` | Checks if window is open | `Future<bool>` |
| `evaluateJavaScript(String script)` | Runs JavaScript code | `Future<dynamic>` |

### Error Handling

```dart
try {
  await service.openDisplay(html);
} on CustomerDisplayException catch (e) {
  print('Error code: ${e.code}');
  print('Message: ${e.message}');
}
```

**Error Codes:**
- `INVALID_HTML` - Empty or malformed HTML
- `OPEN_FAILED` - Failed to create window (no screen?)
- `RELOAD_FAILED` - No window to reload
- `EVALUATE_FAILED` - JavaScript execution error

## 🔧 Implementation Details

### Screen Selection Logic

```swift
// screens[0] = Main monitor (cashier)
// screens[1] = Secondary monitor (customer)

if screens.count == 1 {
    return screens[0]  // Fallback
}
return screens[1]  // Preferred
```

### Window Configuration

| Property | Value | Purpose |
|----------|-------|---------|
| Style | `.borderless` | No title bar/controls |
| Level | `.floating` | Above normal windows |
| Movable | `false` | Cannot be dragged |
| Collection Behavior | `.canJoinAllSpaces` | Visible on all Spaces |

### WKWebView Settings

| Setting | Value | Purpose |
|---------|-------|---------|
| JavaScript | Enabled | Interactive content |
| Magnification | Disabled | Fixed scale |
| Navigation Gestures | Disabled | Prevent back/forward |
| Auto-play Media | Enabled | No user action needed |

## 🧪 Testing

### Manual Testing

```bash
# With two monitors connected
flutter run -d macos

# Verify:
# 1. Window appears on second monitor
# 2. HTML renders correctly
# 3. JavaScript updates work
# 4. Crash recovery works (kill WebView process)
```

### Unit Testing

```dart
testWidgets('Opens display with HTML', (tester) async {
  final service = CustomerDisplayService();
  const html = '<html><body>Test</body></html>';
  
  await service.openDisplay(html);
  
  final isOpen = await service.isOpen();
  expect(isOpen, true);
});
```

## 📁 Project Structure

```
lib/
  ├── main.dart                          # Demo UI
  └── services/
      └── customer_display_service.dart  # Flutter service
      
macos/Runner/
  ├── CustomerDisplayWindowController.swift  # Window/WebView logic
  ├── CustomerDisplayPlugin.swift            # MethodChannel handler
  ├── AppDelegate.swift
  └── MainFlutterWindow.swift
```

## 🐛 Troubleshooting

### Window not appearing on second monitor

**Check logs:**
```
CustomerDisplayWindowController: Using secondary screen (2 total)
CustomerDisplayWindowController: Opened on screen: [Screen Name]
```

**Solutions:**
1. Verify `NSScreen.screens.count >= 2`
2. Check System Preferences → Displays → Arrangement
3. Ensure "Mirror Displays" is OFF

### HTML not rendering

1. Validate HTML syntax
2. Check Console for JavaScript errors
3. Verify `baseURL` is set correctly
4. Use Safari Web Inspector to debug

### JavaScript not executing

1. Confirm `javaScriptEnabled = true` in WKWebView config
2. Check for syntax errors in script
3. Wrap code in try-catch for error handling

## 📄 Documentation

- [Usage Guide](USAGE.md) - Comprehensive usage examples
- [Implementation Details](IMPLEMENTATION.md) - Technical deep dive

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing`)
5. Open Pull Request

## 📝 License

MIT License - see [LICENSE](LICENSE) file

## 🙏 Acknowledgments

- Built with [Flutter](https://flutter.dev)
- Uses Apple's [WKWebView](https://developer.apple.com/documentation/webkit/wkwebview)
- Inspired by POS system requirements

---

**Made with ❤️ for POS developers**

import 'package:flutter/services.dart';

/// Service for controlling the native customer display window on macOS.
/// Communicates with the native side via MethodChannel.
class CustomerDisplayService {
  static const _channel = MethodChannel('com.native_webview/customer_display');

  /// Opens the customer display window with the specified HTML content.
  /// The window will appear on the secondary monitor if available,
  /// otherwise on the main monitor in fullscreen mode.
  ///
  /// The HTML content is loaded using WKWebView.loadHTMLString with a baseURL
  /// that allows loading relative CSS/JS assets from the app bundle.
  ///
  /// Throws [PlatformException] if the operation fails.
  Future<void> openDisplay(String html) async {
    try {
      await _channel.invokeMethod('openDisplay', {'html': html});
    } on PlatformException catch (e) {
      throw CustomerDisplayException(
        'Failed to open display: ${e.message}',
        code: e.code,
      );
    }
  }

  /// Closes the customer display window.
  ///
  /// This method is safe to call even if no window is currently open.
  Future<void> closeDisplay() async {
    try {
      await _channel.invokeMethod('closeDisplay');
    } on PlatformException catch (e) {
      throw CustomerDisplayException(
        'Failed to close display: ${e.message}',
        code: e.code,
      );
    }
  }

  /// Reloads the current URL in the customer display window.
  ///
  /// Throws [CustomerDisplayException] if no window is currently open.
  Future<void> reload() async {
    try {
      await _channel.invokeMethod('reload');
    } on PlatformException catch (e) {
      throw CustomerDisplayException(
        'Failed to reload display: ${e.message}',
        code: e.code,
      );
    }
  }

  /// Checks if the customer display window is currently open.
  ///
  /// Returns `true` if the window is open, `false` otherwise.
  Future<bool> isOpen() async {
    try {
      final result = await _channel.invokeMethod('isOpen');
      return (result as Map)['isOpen'] as bool;
    } on PlatformException catch (e) {
      throw CustomerDisplayException(
        'Failed to check display status: ${e.message}',
        code: e.code,
      );
    }
  }

  /// Evaluates JavaScript code in the customer display WebView.
  ///
  /// This allows pushing dynamic updates to the WebView without reloading
  /// the entire HTML content. Useful for updating prices, items, or
  /// triggering animations.
  ///
  /// Returns the result of the JavaScript evaluation.
  ///
  /// Throws [CustomerDisplayException] if no window is open or evaluation fails.
  ///
  /// Example:
  /// ```dart
  /// await service.evaluateJavaScript('updateTotal(49.99)');
  /// ```
  Future<dynamic> evaluateJavaScript(String script) async {
    try {
      final result = await _channel.invokeMethod('evaluateJavaScript', {
        'script': script,
      });
      return (result as Map)['result'];
    } on PlatformException catch (e) {
      throw CustomerDisplayException(
        'Failed to evaluate JavaScript: ${e.message}',
        code: e.code,
      );
    }
  }
}

/// Exception thrown when customer display operations fail.
class CustomerDisplayException implements Exception {
  final String message;
  final String? code;

  const CustomerDisplayException(this.message, {this.code});

  @override
  String toString() => 'CustomerDisplayException: $message (code: $code)';
}

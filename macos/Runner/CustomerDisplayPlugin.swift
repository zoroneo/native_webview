import FlutterMacOS
import Foundation

/// Flutter plugin for controlling the native customer display window
public class CustomerDisplayPlugin: NSObject, FlutterPlugin {
    
    // MARK: - Properties
    
    private let windowController = CustomerDisplayWindowController()
    private static let channelName = "com.native_webview/customer_display"
    
    // MARK: - Plugin Registration
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: channelName,
            binaryMessenger: registrar.messenger
        )
        let instance = CustomerDisplayPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }
    
    // MARK: - Method Channel Handler
    
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "openDisplay":
            handleOpenDisplay(call: call, result: result)
            
        case "closeDisplay":
            handleCloseDisplay(result: result)
            
        case "reload":
            handleReload(result: result)
            
        case "isOpen":
            handleIsOpen(result: result)
            
        case "evaluateJavaScript":
            handleEvaluateJavaScript(call: call, result: result)
            
        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    // MARK: - Method Handlers
    
    private func handleOpenDisplay(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let html = args["html"] as? String else {
            result(FlutterError(
                code: "INVALID_ARGUMENTS",
                message: "Missing or invalid 'html' parameter",
                details: nil
            ))
            return
        }
        
        // Validate HTML content
        guard !html.isEmpty else {
            result(FlutterError(
                code: "INVALID_HTML",
                message: "HTML content cannot be empty",
                details: nil
            ))
            return
        }
        
        // Open customer display with HTML content
        let success = windowController.open(html: html)
        
        if success {
            result(["success": true])
        } else {
            result(FlutterError(
                code: "OPEN_FAILED",
                message: "Failed to open customer display",
                details: nil
            ))
        }
    }
    
    private func handleCloseDisplay(result: @escaping FlutterResult) {
        windowController.close()
        result(["success": true])
    }
    
    private func handleReload(result: @escaping FlutterResult) {
        let success = windowController.reload()
        
        if success {
            result(["success": true])
        } else {
            result(FlutterError(
                code: "RELOAD_FAILED",
                message: "Cannot reload - customer display is not open",
                details: nil
            ))
        }
    }
    
    private func handleIsOpen(result: @escaping FlutterResult) {
        result(["isOpen": windowController.isOpen])
    }
    
    private func handleEvaluateJavaScript(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let script = args["script"] as? String else {
            result(FlutterError(
                code: "INVALID_ARGUMENTS",
                message: "Missing or invalid 'script' parameter",
                details: nil
            ))
            return
        }
        
        guard !script.isEmpty else {
            result(FlutterError(
                code: "INVALID_SCRIPT",
                message: "JavaScript script cannot be empty",
                details: nil
            ))
            return
        }
        
        windowController.evaluateJavaScript(script) { jsResult in
            switch jsResult {
            case .success(let value):
                // Return result (can be nil, String, Number, etc.)
                result(["success": true, "result": value ?? NSNull()])
            case .failure(let error):
                result(FlutterError(
                    code: "EVALUATE_FAILED",
                    message: error.localizedDescription,
                    details: nil
                ))
            }
        }
    }
}

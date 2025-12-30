import Cocoa
import WebKit

/// Controller for managing a native macOS window with WKWebView for POS customer display.
/// This window is independent of Flutter and runs on a secondary monitor in fullscreen.
class CustomerDisplayWindowController: NSObject {
    
    // MARK: - Properties
    
    private var window: NSWindow?
    private var webView: WKWebView?
    private var currentHTML: String?
    
    // MARK: - Lifecycle
    
    override init() {
        super.init()
    }
    
    deinit {
        close()
    }
    
    // MARK: - Public Methods
    
    /// Opens the customer display window on the secondary monitor (or main if unavailable).
    /// Loads HTML content provided by Flutter as a raw HTML string.
    /// - Parameter html: The HTML content to load in the WKWebView
    /// - Returns: true if successful, false otherwise
    @discardableResult
    func open(html: String) -> Bool {
        // Close existing window if any
        close()
        
        // Validate HTML content
        guard !html.isEmpty else {
            NSLog("CustomerDisplayWindowController: Empty HTML content")
            return false
        }
        
        self.currentHTML = html
        
        // Detect screens and determine target screen
        let targetScreen = selectTargetScreen()
        
        // Create window on target screen
        guard let screen = targetScreen else {
            NSLog("CustomerDisplayWindowController: No screen available")
            return false
        }
        
        let screenFrame = screen.frame
        
        // Create borderless, non-resizable window
        // .borderless removes title bar and window controls
        // .fullSizeContentView allows content to extend to window edges
        let window = NSWindow(
            contentRect: screenFrame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        
        // Configure window properties
        window.title = "Customer Display"
        window.isReleasedWhenClosed = false
        window.level = .floating  // Above normal windows but not always-on-top
        // Keep window visible across all Spaces (no separate fullscreen Space)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.ignoresMouseEvents = false
        
        // Disable resize, minimize, maximize through style mask (already borderless)
        window.isMovable = false
        window.isMovableByWindowBackground = false
        
        // Create and configure WKWebView for production use
        let webViewConfiguration = WKWebViewConfiguration()
        
        // Enable JavaScript execution
        webViewConfiguration.preferences.javaScriptEnabled = true
        webViewConfiguration.preferences.javaScriptCanOpenWindowsAutomatically = false
        
        // GPU acceleration (enabled by default in WKWebView)
        // Media playback settings
        webViewConfiguration.allowsAirPlayForMediaPlayback = false
        webViewConfiguration.mediaTypesRequiringUserActionForPlayback = []
        
        // Create WKWebView with full screen frame
        let webView = WKWebView(frame: screenFrame, configuration: webViewConfiguration)
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsMagnification = false
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) POS-CustomerDisplay/1.0"
        
        // Set webView as window content
        window.contentView = webView
        
        // Store references
        self.window = window
        self.webView = webView
        
        // Load HTML string with baseURL for relative asset loading
        // baseURL allows loading CSS/JS from app bundle using relative paths
        let baseURL = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        webView.loadHTMLString(html, baseURL: baseURL)
        
        // Show window and position on selected screen
        window.makeKeyAndOrderFront(nil)
        
        // Enter fullscreen on the selected screen
        // setFrame positions window to fill entire screen
        window.setFrame(screenFrame, display: true, animate: false)
        
        let screenName: String
        if #available(macOS 10.15, *) {
            screenName = screen.localizedName
        } else {
            screenName = "Customer Display Screen"
        }
        NSLog("CustomerDisplayWindowController: Opened on screen: \(screenName)")
        return true
    }
    
    /// Closes the customer display window
    func close() {
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        
        if let window = window {
            // Exit fullscreen if needed
            if window.styleMask.contains(.fullScreen) {
                window.toggleFullScreen(nil)
            }
            
            window.close()
        }
        
        webView = nil
        window = nil
        currentHTML = nil
        
        NSLog("CustomerDisplayWindowController: Closed")
    }
    
    /// Reloads the current URL in the WebView
    /// - Returns: true if successful, false if no window is open
    @discardableResult
    func reload() -> Bool {
        guard let webView = webView else {
            NSLog("CustomerDisplayWindowController: Cannot reload - no window open")
            return false
        }
        
        webView.reload()
        NSLog("CustomerDisplayWindowController: Reloaded")
        return true
    }
    
    /// Returns whether the customer display window is currently open
    var isOpen: Bool {
        return window != nil && webView != nil
    }
    
    /// Evaluates JavaScript code in the WebView
    /// - Parameter script: The JavaScript code to evaluate
    /// - Parameter completion: Completion handler with result or error
    func evaluateJavaScript(_ script: String, completion: ((Result<Any?, Error>) -> Void)? = nil) {
        guard let webView = webView else {
            NSLog("CustomerDisplayWindowController: Cannot evaluate JS - no window open")
            completion?(.failure(NSError(
                domain: "CustomerDisplayWindowController",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "No window open"]
            )))
            return
        }
        
        webView.evaluateJavaScript(script) { result, error in
            if let error = error {
                NSLog("CustomerDisplayWindowController: JS evaluation error: \(error.localizedDescription)")
                completion?(.failure(error))
            } else {
                completion?(.success(result))
            }
        }
    }
    
    // MARK: - Private Methods
    
    /// Selects the target screen for the customer display.
    /// 
    /// Screen selection logic:
    /// - If only ONE monitor exists: use main screen (screens[0])
    /// - If TWO or more monitors exist: use second screen (screens[1])
    /// 
    /// This ensures customer-facing display appears on the secondary monitor
    /// in typical POS setups with dual displays.
    /// 
    /// - Returns: The target NSScreen, or nil if no screens available
    private func selectTargetScreen() -> NSScreen? {
        let screens = NSScreen.screens
        
        guard !screens.isEmpty else {
            NSLog("CustomerDisplayWindowController: ERROR - No screens available")
            return nil
        }
        
        // If only one screen, use it (fallback for single-monitor setups)
        if screens.count == 1 {
            NSLog("CustomerDisplayWindowController: Using main screen (only one available)")
            return screens[0]
        }
        
        // Multiple screens: use the second one (index 1) for customer display
        // screens[0] = primary (cashier), screens[1] = secondary (customer)
        NSLog("CustomerDisplayWindowController: Using secondary screen (\(screens.count) total)")
        return screens[1]
    }
}

// MARK: - WKNavigationDelegate

extension CustomerDisplayWindowController: WKNavigationDelegate {
    
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        NSLog("CustomerDisplayWindowController: Started loading URL")
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        NSLog("CustomerDisplayWindowController: Finished loading URL")
    }
    
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        NSLog("CustomerDisplayWindowController: Navigation failed: \(error.localizedDescription)")
    }
    
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        NSLog("CustomerDisplayWindowController: Provisional navigation failed: \(error.localizedDescription)")
    }
    
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        NSLog("CustomerDisplayWindowController: WebView process terminated - reloading")
        // Auto-reload if WebView crashes
        if let html = currentHTML {
            let baseURL = Bundle.main.resourceURL ?? Bundle.main.bundleURL
            webView.loadHTMLString(html, baseURL: baseURL)
        }
    }
}

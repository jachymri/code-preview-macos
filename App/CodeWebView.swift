import SwiftUI
import WebKit

/// Shows a rendered page. JavaScript is off: the page is static HTML.
struct CodeWebView: NSViewRepresentable {
    let html: String

    final class Coordinator {
        var loadedHTML = ""
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        return PreviewWebView(frame: .zero, configuration: configuration)
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedHTML != html else { return }
        context.coordinator.loadedHTML = html
        webView.loadHTMLString(html, baseURL: nil)
    }
}

/// A web view that ignores file drags, so dropping a file on the preview
/// reaches the SwiftUI drop target instead of navigating the page.
private final class PreviewWebView: WKWebView {
    override func registerForDraggedTypes(_ newTypes: [NSPasteboard.PasteboardType]) {}
}

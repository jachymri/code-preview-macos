// Benchmark: how long Code Preview takes to turn a file into a page (FileLoader +
// highlight.js in JavaScriptCore) and how long WebKit takes to load and lay it out.
// Built and run by .github/workflows/bench.yml on a GitHub-hosted Mac:
//   bench <resources-dir> <file>...
import AppKit
import Foundation
import WebKit

func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
func ms(since start: UInt64) -> Double { Double(now() - start) / 1e6 }
func fmt(_ v: Double) -> String { String(format: "%.0f", v) }

final class PageLoader: NSObject, WKNavigationDelegate {
    private var web = WKWebView(frame: NSRect(x: 0, y: 0, width: 860, height: 640))
    private var finished = false

    /// Best of two loads, each in a fresh web view (like each Quick Look window).
    func load(_ html: String) -> Double { min(loadOnce(html), loadOnce(html)) }

    /// Load the page, then ask for its height so layout has definitely run.
    func loadOnce(_ html: String) -> Double {
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 860, height: 640))
        finished = false
        web.navigationDelegate = self
        let start = now()
        web.loadHTMLString(html, baseURL: nil)
        spin { self.finished }
        var measured = false
        web.evaluateJavaScript("document.documentElement.scrollHeight") { _, _ in measured = true }
        spin { measured }
        return ms(since: start)
    }

    private func spin(_ until: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 120)
        while !until() && Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.005))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished = true }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finished = true }
}

let experiments = ProcessInfo.processInfo.environment["EXPERIMENTS"] != nil

/// Same page with one thing changed, to find out what WebKit is slow at.
func runExperiments(_ html: String, name: String) {
    let variants: [(String, (String) -> String)] = [
        ("no wrapping", { $0.replacingOccurrences(of: "white-space: pre-wrap;", with: "white-space: pre;")
                             .replacingOccurrences(of: "overflow-wrap: anywhere;", with: "") }),
        ("no :has rules", { $0.replacingOccurrences(of: ".l:has(", with: ".x:has(") }),
        ("no line numbers", { $0.replacingOccurrences(of: "content: counter(line);", with: "") }),
        ("no position:relative", { $0.replacingOccurrences(of: "position: relative;", with: "")
                                      .replacingOccurrences(of: "position: absolute;", with: "") }),
        ("chunks + content-visibility", { page in
            var parts = page.components(separatedBy: "<div class=\"l\">")
            for i in stride(from: 1, to: parts.count, by: 500) {
                parts[i] = (i > 1 ? "</section>" : "") + "<section style=\"content-visibility:auto;contain-intrinsic-size:auto 15000px\">" + parts[i]
            }
            return parts.joined(separator: "<div class=\"l\">").replacingOccurrences(of: "</main>", with: "</section></main>")
        }),
        ("baseline again", { $0 }),
    ]
    for (label, change) in variants {
        print("|   ↳ \(name): \(label) | | | | | | \(fmt(loader.load(change(html)))) | |")
    }
}

_ = NSApplication.shared
let args = CommandLine.arguments
guard args.count >= 3, let bundle = Bundle(path: args[1]) else {
    print("usage: bench <resources-dir> <file>..."); exit(1)
}
let renderer = CodeRenderer(bundle: bundle)
let loader = PageLoader()

var start = now()
let warm = renderer.renderPage(text: "let x = 1\n", filename: "a.swift", appearance: .light)
print("JavaScript engine start-up (first preview in a fresh process): \(fmt(ms(since: start))) ms")
start = now()
_ = loader.load(warm)
print("WebKit start-up: \(fmt(ms(since: start))) ms\n")

print("| File | Size | Lines | Colours | Layout | Build page (ms) | Page size | WebKit load + layout (ms) | Total (ms) |")
print("|---|---|---|---|---|---|---|---|---|")
for path in args.dropFirst(2) {
    let url = URL(fileURLWithPath: path)
    let bytes = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
    let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    let lines = text.reduce(into: 0) { n, c in if c == "\n" { n += 1 } }
    start = now()
    guard let html = try? renderer.renderPage(for: url, appearance: .light) else {
        print("| \(url.lastPathComponent) | – | – | binary | – | – | – | – | – |"); continue
    }
    let build = ms(since: start)
    let coloured = html.contains("class=\"hljs-") ? "yes" : (html.contains("without colours") ? "no (too big)" : "no")
    let layout = html.contains("class=\"flat\"") ? "flat" : "rows"
    let web = loader.load(html)
    let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    let page = ByteCountFormatter.string(fromByteCount: Int64(html.utf8.count), countStyle: .file)
    print("| \(url.lastPathComponent) | \(size) | \(lines) | \(coloured) | \(layout) | \(fmt(build)) | \(page) | \(fmt(web)) | \(fmt(build + web)) |")
    if experiments { runExperiments(html, name: url.lastPathComponent) }
}

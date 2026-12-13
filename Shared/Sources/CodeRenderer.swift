import Foundation
import JavaScriptCore

/// Renders a source file as a static, highlighted HTML page.
///
/// Compiled into both the app and the Quick Look extension. Highlighting is
/// done by highlight.js inside JavaScriptCore, so the page it returns needs
/// no JavaScript to display.
final class CodeRenderer: @unchecked Sendable {
    static let shared = CodeRenderer()

    enum Appearance: String {
        case light, dark
        /// Let the page follow `prefers-color-scheme` (used by the app's web view).
        case automatic = ""
    }

    private let bundle: Bundle
    private let queue = DispatchQueue(label: "CodeRenderer") // JSContext is not thread-safe
    private var context: JSContext?
    private var css = ""

    init(bundle: Bundle = Bundle(for: CodeRenderer.self)) {
        self.bundle = bundle
    }

    // MARK: - Public

    /// Throws `FileLoader.Error.binary` for files that aren't text.
    func renderPage(for url: URL, appearance: Appearance, wrap: Bool = true) throws -> String {
        let file = try FileLoader.load(url)
        return renderPage(
            text: file.text,
            filename: url.lastPathComponent,
            size: ByteCountFormatter.string(fromByteCount: Int64(file.byteCount), countStyle: .file),
            truncated: file.truncated,
            appearance: appearance,
            wrap: wrap
        )
    }

    func renderPage(
        text: String,
        filename: String,
        size: String? = nil,
        truncated: Bool = false,
        appearance: Appearance,
        wrap: Bool = true
    ) -> String {
        queue.sync {
            guard let preview = loadContext()?.objectForKeyedSubscript("CodePreview"), preview.isObject else {
                return Self.fallbackPage(text)
            }
            let firstLine = text.prefix(200).split(separator: "\n", maxSplits: 1).first.map(String.init) ?? ""
            let grammar = preview.invokeMethod("resolve", withArguments: [filename, firstLine])?.toString() ?? ""
            loadGrammar(grammar)

            var options: [String: Any] = [
                "language": grammar,
                "css": css,
                "theme": appearance.rawValue,
                "truncated": truncated,
                "wrap": wrap,
            ]
            if let size { options["size"] = size }

            guard let page = preview.invokeMethod("renderPage", withArguments: [text, options]),
                  page.isString,
                  let html = page.toString() else {
                return Self.fallbackPage(text)
            }
            return html
        }
    }

    // MARK: - JavaScriptCore

    private func loadContext() -> JSContext? {
        if let context { return context }
        guard let context = JSContext(),
              let core = resource("highlight.min", "js", in: "hljs"),
              let script = resource("preview", "js"),
              let style = resource("preview", "css") else { return nil }

        context.exceptionHandler = { _, exception in
            NSLog("CodePreview JS error: %@", exception?.toString() ?? "unknown")
        }
        context.evaluateScript(core)
        context.evaluateScript(script)
        if let aliases = resource("aliases", "json", in: "hljs") {
            context.evaluateScript("CodePreview.setAliases(\(aliases));")
        }
        css = style
        self.context = context
        return context
    }

    /// highlight.min.js carries ~40 common languages; the rest live in
    /// hljs/languages/ and are loaded the first time a file needs them.
    private func loadGrammar(_ name: String) {
        guard let context, !name.isEmpty, name != "plaintext",
              name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }),
              let hljs = context.objectForKeyedSubscript("hljs"),
              hljs.invokeMethod("getLanguage", withArguments: [name])?.isUndefined ?? true,
              let source = resource(name + ".min", "js", in: "hljs/languages") else { return }
        context.evaluateScript(source)
    }

    private func resource(_ name: String, _ ext: String, in subdirectory: String? = nil) -> String? {
        guard let url = bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory) else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// Used only if the bundled scripts are missing or fail.
    private static func fallbackPage(_ text: String) -> String {
        let escaped = text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="color-scheme" content="light dark">
        <style>body{margin:16px 20px;font:13px/1.55 ui-monospace,Menlo,monospace;white-space:pre-wrap}</style>
        </head><body>\(escaped)</body></html>
        """
    }
}

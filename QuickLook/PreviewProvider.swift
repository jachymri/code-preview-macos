import Cocoa
import Quartz
import UniformTypeIdentifiers

/// Quick Look entry point: answers with a static HTML page of the highlighted file.
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        // Force dark colours when the system is dark. Otherwise leave the page
        // to its own prefers-color-scheme rule rather than forcing light, in
        // case the extension misreads the appearance.
        let isDark = await MainActor.run {
            NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }

        // Binary files throw; Quick Look should then show its standard preview.
        let html = try CodeRenderer.shared.renderPage(
            for: request.fileURL,
            appearance: isDark ? .dark : .automatic,
            wrap: PreviewSettings.wrapLines
        )

        return QLPreviewReply(
            dataOfContentType: .html,
            contentSize: CGSize(width: 860, height: 640)
        ) { reply in
            reply.stringEncoding = .utf8
            return Data(html.utf8)
        }
    }
}

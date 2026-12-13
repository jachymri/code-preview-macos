import AppKit
import Observation

@MainActor
@Observable
final class PreviewModel {
    static let shared = PreviewModel()

    private(set) var fileName = ""
    private(set) var html = ""
    private(set) var errorMessage: String?
    private var request = 0
    private var currentURL: URL?

    private init() {
        showSample()
    }

    func showSample() {
        request += 1
        currentURL = nil
        fileName = Sample.fileName
        errorMessage = nil
        html = CodeRenderer.shared.renderPage(
            text: Sample.code, filename: Sample.fileName, appearance: .automatic, wrap: PreviewSettings.wrapLines
        )
    }

    /// Render the current file again, after a setting changed.
    func refresh() {
        if let currentURL { open(currentURL) } else { showSample() }
    }

    func open(_ url: URL) {
        request += 1
        let current = request
        currentURL = url
        fileName = url.lastPathComponent
        let wrap = PreviewSettings.wrapLines

        Task {
            // Large files can take a moment to colour; keep the window responsive.
            let result = await Task.detached(priority: .userInitiated) {
                Result { try CodeRenderer.shared.renderPage(for: url, appearance: .automatic, wrap: wrap) }
            }.value
            guard current == request else { return } // a newer file was opened meanwhile

            switch result {
            case .success(let page):
                html = page
                errorMessage = nil
            case .failure(is FileLoader.Error):
                errorMessage = "This looks like a binary file, so there’s no text to show."
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a file to preview."
        if panel.runModal() == .OK, let url = panel.url {
            open(url)
        }
    }
}

enum Sample {
    static let fileName = "Sample.swift"
    static let code = """
    import Foundation

    /// A tiny shopping cart, to show what a preview looks like.
    struct Cart {
        private(set) var items: [Item] = []
        let currency = "EUR"

        var total: Decimal {
            items.reduce(0) { $0 + $1.price * Decimal($1.quantity) }
        }

        mutating func add(_ item: Item) {
            // Merge with an existing line instead of adding a duplicate.
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index].quantity += item.quantity
            } else {
                items.append(item)
            }
        }
    }

    struct Item: Identifiable, Hashable {
        let id: UUID
        var name: String
        var price: Decimal
        var quantity = 1
    }

    @MainActor
    func checkout(_ cart: Cart) async throws -> String {
        guard !cart.items.isEmpty else {
            throw CocoaError(.userCancelled)
        }
        try await Task.sleep(for: .milliseconds(250))
        return "Paid \\(cart.total) \\(cart.currency) for \\(cart.items.count) items"
    }

    """
}

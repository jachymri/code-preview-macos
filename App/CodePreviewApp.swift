import SwiftUI

@main
struct CodePreviewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Code Preview", id: "main") {
            ContentView()
                .environment(PreviewModel.shared)
        }
        .defaultSize(width: 980, height: 640)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { PreviewModel.shared.chooseFile() }
                    .keyboardShortcut("o")
                Button("Show Sample") { PreviewModel.shared.showSample() }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Files opened from Finder ("Open With › Code Preview") or dropped on the Dock icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        Task { @MainActor in PreviewModel.shared.open(url) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

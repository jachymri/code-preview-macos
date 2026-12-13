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

        Settings {
            SettingsView()
        }
    }
}

struct SettingsView: View {
    @AppStorage(PreviewSettings.wrapLinesKey) private var wrapLines = true

    var body: some View {
        Form {
            Toggle("Wrap long lines", isOn: $wrapLines)
            Text("When off, long lines stay on one line and you scroll sideways to read them. Files over 5,000 lines never wrap.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: wrapLines) { PreviewModel.shared.refresh() }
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

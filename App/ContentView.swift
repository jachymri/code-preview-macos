import SwiftUI

struct ContentView: View {
    @Environment(PreviewModel.self) private var model

    var body: some View {
        HStack(spacing: 0) {
            SetupPanel()
                .frame(width: 300)
            Divider()
            PreviewPane()
        }
        .frame(minWidth: 760, minHeight: 480)
        .navigationSubtitle(model.fileName)
        .toolbar {
            ToolbarItem {
                Button {
                    model.chooseFile()
                } label: {
                    Label("Open…", systemImage: "folder")
                }
                .help("Open a file to preview it")
            }
        }
    }
}

// MARK: - Setup

private struct SetupPanel: View {
    @State private var resetState = ResetState.idle

    enum ResetState { case idle, working, done }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 12) {
                    AppGlyph()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Code Preview")
                            .font(.title2.weight(.semibold))
                        Text("Highlighted code when you press Space in Finder.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Step(number: 1, title: "Turn On the Extension") {
                    Text("In System Settings, turn on Code Preview under General › Login Items & Extensions › Quick Look. On macOS Sonoma, it’s under Privacy & Security › Extensions › Quick Look.")
                        .foregroundStyle(.secondary)
                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }

                Step(number: 2, title: "Press Space on a File") {
                    Text("Select any source file in Finder and press Space. To try one here, drop it on the preview or press ⌘O.")
                        .foregroundStyle(.secondary)
                }

                Step(number: 3, title: "Still Seeing a Blank Icon?") {
                    Text("Quick Look can hold on to old previews. Resetting it makes Finder ask again.")
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Button("Reset Quick Look", action: resetQuickLook)
                            .disabled(resetState == .working)
                        if resetState == .done {
                            Label("Done", systemImage: "checkmark.circle.fill")
                                .labelStyle(.titleAndIcon)
                                .foregroundStyle(.secondary)
                                .font(.callout)
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Text("Works with 190+ languages and file types.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
    }

    /// Same as running `qlmanage -r` and `qlmanage -r cache` in Terminal.
    private func resetQuickLook() {
        resetState = .working
        Task.detached {
            for arguments in [["-r"], ["-r", "cache"]] {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
                process.arguments = arguments
                process.standardOutput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                try? process.run()
                process.waitUntilExit()
            }
            await MainActor.run { resetState = .done }
        }
    }
}

private struct Step<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)")
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(.quaternary, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                content
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Step \(number): \(title)")
    }
}

/// The app's mark: the code symbol on an accent tile.
private struct AppGlyph: View {
    var body: some View {
        Image(systemName: "chevron.left.forwardslash.chevron.right")
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

private struct PreviewPane: View {
    @Environment(PreviewModel.self) private var model
    @State private var isDropTargeted = false

    var body: some View {
        Group {
            if let message = model.errorMessage {
                ContentUnavailableView {
                    Label("Can’t Preview \(model.fileName)", systemImage: "doc.questionmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("Show Sample") { model.showSample() }
                }
            } else {
                CodeWebView(html: model.html)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: \.isFileURL) else { return false }
            model.open(url)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 3)
                    .padding(4)
                    .allowsHitTesting(false)
            }
        }
    }
}

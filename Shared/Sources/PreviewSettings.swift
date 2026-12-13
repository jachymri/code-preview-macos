import Foundation

/// Settings the app writes and the Quick Look extension reads.
///
/// The app stores them in its own defaults; the sandboxed extension reads that
/// domain through the shared-preference entitlement in QuickLook.entitlements.
enum PreviewSettings {
    static let appDomain = "com.example.CodePreview"
    static let wrapLinesKey = "wrapLines"

    /// Wrap long lines (true) or keep them on one line and scroll sideways.
    static var wrapLines: Bool {
        let defaults = Bundle.main.bundleIdentifier == appDomain ? .standard : UserDefaults(suiteName: appDomain)
        return defaults?.object(forKey: wrapLinesKey) as? Bool ?? true
    }
}

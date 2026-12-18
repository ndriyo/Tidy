import SwiftUI
import TidyCore

enum Fmt {
    /// "com.apple.mail" -> "Mail". Falls back to the last part of the id.
    static func appName(_ bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID.split(separator: ".").last.map(String.init) ?? bundleID
    }

    static func bytes(_ n: Int64) -> String {
        if n <= 0 { return String(localized: "0 MB") }
        return ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }
}

extension TidyCore.Category {
    var title: String {
        switch self {
        case .caches: String(localized: "Temporary files & caches")
        case .logs: String(localized: "Logs")
        case .trash: String(localized: "Trash")
        case .downloads: String(localized: "Downloads")
        case .largeFiles: String(localized: "Large files")
        case .apps: String(localized: "Apps")
        case .developer: String(localized: "Developer leftovers")
        case .mail: String(localized: "Mail")
        case .backups: String(localized: "Backups")
        }
    }
    var symbol: String {
        switch self {
        case .caches: "clock.arrow.circlepath"
        case .logs: "doc.text"
        case .trash: "trash"
        case .downloads: "arrow.down.circle"
        case .largeFiles: "film"
        case .apps: "app.dashed"
        case .developer: "hammer"
        case .mail: "envelope"
        case .backups: "externaldrive"
        }
    }
}

extension Risk {
    var label: String {
        switch self {
        case .safe: String(localized: "Safe")
        case .checkFirst: String(localized: "Check first")
        case .careful: String(localized: "Careful")
        }
    }
    var color: Color {
        switch self {
        case .safe: .green
        case .checkFirst: .orange
        case .careful: .red
        }
    }
}

extension ActionKind {
    /// Plain-language description of what will happen.
    var wording: String {
        switch self {
        case .trash: String(localized: "Moved to the Trash. You can put it back from Finder.")
        case .delete: String(localized: "Deleted permanently.")
        case .command(let cmd, let args):
            String(localized: "Runs the command: \(([cmd] + args).joined(separator: " "))")
        case .emptyTrash: String(localized: "Trash emptied permanently.")
        }
    }
    var isPermanent: Bool {
        switch self {
        case .trash: false
        default: true
        }
    }
}

/// Stand-in for `@State`: with only the Command Line Tools installed, the SwiftUI `@State` macro plugin
/// is missing, so this wrapper gives the same behaviour. Safe to swap back to `@State` with Xcode.
@propertyWrapper
struct Local<Value>: DynamicProperty {
    private var state: State<Value>
    init(wrappedValue: Value) { state = State(initialValue: wrappedValue) }
    var wrappedValue: Value {
        get { state.wrappedValue }
        nonmutating set { state.wrappedValue = newValue }
    }
    var projectedValue: Binding<Value> { state.projectedValue }
}

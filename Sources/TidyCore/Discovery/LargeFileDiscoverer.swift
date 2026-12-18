import Foundation
import UniformTypeIdentifiers

/// Finds big, old, user-owned files in the usual personal folders. Read-only.
/// Every result is a `.checkFirst` item that only moves the file to the Trash.
public struct LargeFileDiscoverer: Discovering {
    public static let defaultMinimumBytes: Int64 = 500 * 1_000_000
    public static let defaultRootNames = ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"]

    /// Folders whose contents belong to a project (they rebuild); never offered as personal files.
    static let projectInternals: Set<String> = ["node_modules", "Pods", "Carthage", "site-packages", "venv", "DerivedData"]

    public let minimumBytes: Int64
    public let rootNames: [String]
    public let recencyDays: Int
    public let maxItems: Int
    let now: @Sendable () -> Date
    let safety: SafetyChecking

    public init(
        minimumBytes: Int64 = LargeFileDiscoverer.defaultMinimumBytes,
        rootNames: [String] = LargeFileDiscoverer.defaultRootNames,
        recencyDays: Int = 30,
        maxItems: Int = 30,
        now: @escaping @Sendable () -> Date = { Date() },
        safety: SafetyChecking = SafetyGuard()
    ) {
        self.minimumBytes = minimumBytes
        self.rootNames = rootNames
        self.recencyDays = recencyDays
        self.maxItems = maxItems
        self.now = now
        self.safety = safety
    }

    public func discover(home: URL) -> AsyncStream<ScanItem> {
        AsyncStream { continuation in
            let task = Task.detached {
                for item in self.findAll(home: home) {
                    if Task.isCancelled { break }
                    continuation.yield(item)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Internals

    struct Candidate {
        var url: URL
        var bytes: Int64
        var lastUsed: Date
    }

    func findAll(home: URL) -> [ScanItem] {
        let current = now()
        let cutoff = current.addingTimeInterval(-Double(recencyDays) * 86_400)
        let homePath = home.standardized.path
        let excluded = [homePath + "/Library", homePath + "/Library/CloudStorage", homePath + "/Library/Mobile Documents"]
        let keys: [URLResourceKey] = [
            .isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey, .isPackageKey,
            .totalFileAllocatedSizeKey, .fileAllocatedSizeKey,
            .contentModificationDateKey, .contentAccessDateKey,
        ]
        let keySet = Set(keys)
        var found: [Candidate] = []

        for name in rootNames {
            if Task.isCancelled { break }
            let root = home.appendingPathComponent(name)
            if DiscoveryUtils.isUnder(root.standardized.path, excluded) { continue }
            guard
                let e = FileManager.default.enumerator(
                    at: root, includingPropertiesForKeys: keys,
                    options: [.skipsHiddenFiles, .skipsPackageDescendants],
                    errorHandler: { _, _ in true })
            else { continue }
            while let url = e.nextObject() as? URL {
                if Task.isCancelled { break }
                let path = url.standardized.path
                guard let v = try? url.resourceValues(forKeys: keySet) else { continue }
                if v.isDirectory == true {
                    if Self.projectInternals.contains(url.lastPathComponent) {
                        e.skipDescendants()
                        continue
                    }
                    if DiscoveryUtils.isUnder(path, excluded) || v.isSymbolicLink == true { e.skipDescendants() }
                    continue
                }
                guard v.isRegularFile == true, v.isSymbolicLink != true else { continue }
                let size = Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
                guard size >= minimumBytes else { continue }
                let modified = v.contentModificationDate ?? .distantPast
                if modified > cutoff { continue }
                let used = max(v.contentAccessDate ?? modified, modified)
                found.append(Candidate(url: url, bytes: size, lastUsed: used))
            }
        }

        found.sort { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.url.path < $1.url.path }
        var items: [ScanItem] = []
        for c in found {
            if items.count >= maxItems { break }
            let rule = makeRule(c, now: current)
            guard (try? safety.validate(c.url, for: rule, home: home)) != nil else { continue }
            items.append(ScanItem(rule: rule, bytes: c.bytes, resolvedPaths: [c.url]))
        }
        return items
    }

    func makeRule(_ c: Candidate, now: Date) -> Rule {
        let days = DiscoveryUtils.days(from: c.lastUsed, to: now)
        return Rule(
            id: "large-file:" + DiscoveryUtils.pathHash(c.url.path),
            title: c.url.lastPathComponent,
            category: .largeFiles, risk: .checkFirst,
            paths: [c.url.path],
            detectCommand: nil, action: .trash,
            summary: "\(DiscoveryUtils.byteString(c.bytes)) \(Self.kind(of: c.url)), last opened \(DiscoveryUtils.daysPhrase(days))",
            impact: "Moves it to the Trash. You can put it back from the Trash in Finder until you empty the Trash.",
            regenerates: false)
    }

    static func kind(of url: URL) -> String {
        guard let t = UTType(filenameExtension: url.pathExtension.lowercased()) else { return "file" }
        if t.conforms(to: .movie) || t.conforms(to: .video) { return "video" }
        if t.conforms(to: .audio) { return "audio file" }
        if t.conforms(to: .image) { return "image" }
        if t.conforms(to: .diskImage) { return "disk image" }
        if t.conforms(to: .archive) { return "archive" }
        return "file"
    }
}

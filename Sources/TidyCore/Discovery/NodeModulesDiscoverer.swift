import Foundation

/// Finds `node_modules` folders of projects you haven't touched lately. Read-only.
public struct NodeModulesDiscoverer: Discovering {
    public let maxDepth: Int
    public let recencyDays: Int
    public let maxItems: Int
    public let minimumBytes: Int64
    let now: @Sendable () -> Date
    let safety: SafetyChecking

    static let skippedTopLevel: Set<String> = ["Library", "Movies", "Music", "Pictures", "Public", "Applications", "Downloads"]
    static let markerFiles = ["package.json", "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb"]

    public init(
        maxDepth: Int = 6, recencyDays: Int = 14, maxItems: Int = 30,
        minimumBytes: Int64 = 5_000_000,
        now: @escaping @Sendable () -> Date = { Date() },
        safety: SafetyChecking = SafetyGuard()
    ) {
        self.maxDepth = maxDepth
        self.recencyDays = recencyDays
        self.maxItems = maxItems
        self.minimumBytes = minimumBytes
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

    func findAll(home: URL) -> [ScanItem] {
        let current = now()
        let cutoff = current.addingTimeInterval(-Double(recencyDays) * 86_400)
        var found: [URL] = []
        walk(home, depth: 0, found: &found)

        var items: [ScanItem] = []
        for nm in found {
            if Task.isCancelled { break }
            let project = nm.deletingLastPathComponent()
            let lastChange = Self.lastChange(of: project)
            if lastChange > cutoff { continue }
            let bytes = Scanner.allocatedSize(of: [nm])
            guard bytes >= max(1, minimumBytes) else { continue }
            let days = DiscoveryUtils.days(from: lastChange, to: current)
            let name = project.lastPathComponent
            let rule = Rule(
                id: "node-modules:" + DiscoveryUtils.pathHash(nm.path),
                title: "node_modules in \(name)",
                category: .developer, risk: .checkFirst,
                paths: [nm.path], detectCommand: nil, action: .trash,
                summary: "Downloaded JavaScript packages for \(name), project last changed \(DiscoveryUtils.daysPhrase(days)).",
                impact: "Moves it to the Trash. Running \"npm install\" in the project brings it back.",
                regenerates: true)
            guard (try? safety.validate(nm, for: rule, home: home)) != nil else { continue }
            items.append(ScanItem(rule: rule, bytes: bytes, resolvedPaths: [nm]))
        }
        items.sort { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.rule.id < $1.rule.id }
        return Array(items.prefix(maxItems))
    }

    /// Depth-limited walk. Never descends into node_modules, hidden folders, packages or symlinks.
    private func walk(_ dir: URL, depth: Int, found: inout [URL]) {
        if Task.isCancelled || depth > maxDepth { return }
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
        guard
            let children = try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        else { return }
        // A package.json next to node_modules marks a real project.
        let hasNM = children.contains { $0.lastPathComponent == "node_modules" }
        for child in children.sorted(by: { $0.path < $1.path }) {
            let name = child.lastPathComponent
            guard let v = try? child.resourceValues(forKeys: Set(keys)),
                v.isDirectory == true, v.isSymbolicLink != true
            else { continue }
            if name == "node_modules" {
                if hasNM, FileManager.default.fileExists(atPath: dir.appendingPathComponent("package.json").path) {
                    found.append(child)
                }
                continue
            }
            if v.isPackage == true { continue }
            if depth == 0 && Self.skippedTopLevel.contains(name) { continue }
            walk(child, depth: depth + 1, found: &found)
        }
    }

    /// Most recent change among the project folder and its package manifests.
    static func lastChange(of project: URL) -> Date {
        var latest = (try? project.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        for f in markerFiles {
            let u = project.appendingPathComponent(f)
            if let d = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate, d > latest { latest = d }
        }
        return latest
    }
}

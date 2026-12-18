import Foundation

public struct RestoreFailure: Sendable, Equatable {
    public var file: TrashedFile
    public var reason: String
    public init(file: TrashedFile, reason: String) { self.file = file; self.reason = reason }
}

public struct RestoreResult: Sendable, Equatable {
    public var restored: [TrashedFile]
    public var failed: [RestoreFailure]
    public init(restored: [TrashedFile] = [], failed: [RestoreFailure] = []) {
        self.restored = restored; self.failed = failed
    }
    public var isComplete: Bool { failed.isEmpty }
}

/// Puts files that Tidy moved to the Trash back where they came from.
public struct Restorer: Sendable {
    let safety: SafetyChecking
    let home: URL
    let mover: @Sendable (URL, URL) throws -> Void

    public init(home: URL,
                safety: SafetyChecking = SafetyGuard(),
                mover: @escaping @Sendable (URL, URL) throws -> Void = { try FileManager.default.moveItem(at: $0, to: $1) }) {
        self.home = home; self.safety = safety; self.mover = mover
    }

    public func restore(_ files: [TrashedFile]) -> RestoreResult {
        var result = RestoreResult()
        let fm = FileManager.default
        // Anything inside the user's home (except protected places) may be restored.
        let homeRule = Rule(id: "restore", title: "Restore", category: .caches, risk: .safe, paths: ["~"],
                            action: .trash, summary: "", impact: "", regenerates: false)
        for f in files {
            func fail(_ r: String) { result.failed.append(RestoreFailure(file: f, reason: r)) }
            do { try safety.validate(f.original, for: homeRule, home: home) }
            catch { fail("This item can't be put back automatically because its original place is protected."); continue }
            guard f.trashed.pathComponents.contains(where: { $0.hasPrefix(".Trash") }) else {
                fail("This item isn't in the Trash."); continue
            }
            guard Cleaner.exists(f.trashed) else {
                fail("It is no longer in the Trash. It may have been emptied or moved."); continue
            }
            if Cleaner.exists(f.original) {
                fail("Something already exists in the original place, so Tidy left it alone."); continue
            }
            do {
                try fm.createDirectory(at: f.original.deletingLastPathComponent(), withIntermediateDirectories: true)
                try mover(f.trashed, f.original)
                result.restored.append(f)
            } catch {
                fail(error.localizedDescription)
            }
        }
        return result
    }
}

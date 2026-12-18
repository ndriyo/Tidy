import Foundation
import AppKit

public struct Cleaner: Cleaning {
    public static let commandAllowlist: Set<String> = ["npm", "brew", "dotnet", "dart", "docker", "xcrun", "ollama", "pip3", "pod"]
    public static let commandTimeout: TimeInterval = 120

    let safety: SafetyChecking
    let runner: ProcessRunning
    let isAppRunning: @Sendable (String) -> Bool
    /// Moves a URL to the Trash and returns where it ended up (nil if unknown).
    let trasher: @Sendable (URL) throws -> URL?

    public init(
        safety: SafetyChecking = SafetyGuard(),
        runner: ProcessRunning = SystemProcessRunner(),
        isAppRunning: @escaping @Sendable (String) -> Bool = { id in
            !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
        },
        trasher: @escaping @Sendable (URL) throws -> URL? = { url in
            var result: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &result)
            return result as URL?
        }
    ) {
        self.safety = safety; self.runner = runner
        self.isAppRunning = isAppRunning; self.trasher = trasher
    }

    public func clean(_ items: [ScanItem], dryRun: Bool, home: URL) async -> [ItemOutcome] {
        var out: [ItemOutcome] = []
        for item in items { out.append(await cleanOne(item, dryRun: dryRun, home: home)) }
        return out
    }

    private func fail(_ item: ScanItem, _ msg: String, freed: Int64 = 0, trashed: [TrashedFile] = []) -> ItemOutcome {
        ItemOutcome(ruleID: item.rule.id, success: false, bytesFreed: freed, message: msg, trashed: trashed)
    }

    private func cleanOne(_ item: ScanItem, dryRun: Bool, home: URL) async -> ItemOutcome {
        let rule = item.rule
        let trashDir = home.appendingPathComponent(".Trash")

        // Validate everything first.
        do {
            for url in item.resolvedPaths { try safety.validate(url, for: rule, home: home) }
            if case .emptyTrash = rule.action {
                try safety.validate(trashDir, for: rule, home: home)
                if SafetyGuard.resolve(trashDir) != SafetyGuard.resolve(home) + "/.Trash" {
                    throw SafetyError.symlinkEscape(trashDir.path)
                }
            }
        } catch {
            return fail(item, "\(error)")
        }
        if case .command(let exe, _) = rule.action, !Self.commandAllowlist.contains(exe) {
            return fail(item, "Command '\(exe)' is not allowed")
        }
        if let bid = rule.requiresQuit, isAppRunning(bid) {
            return fail(item, "Please quit the app (\(bid)) and try again")
        }
        if dryRun {
            return ItemOutcome(ruleID: rule.id, success: true, bytesFreed: item.bytes, message: "Dry run")
        }

        let targets: [URL]
        if case .emptyTrash = rule.action {
            targets = ((try? FileManager.default.contentsOfDirectory(at: trashDir, includingPropertiesForKeys: nil, options: [])) ?? [])
        } else {
            targets = item.resolvedPaths
        }
        let before = targets.reduce(Int64(0)) { $0 + Self.allocatedSize($1) }
        var errorMessage: String?
        var trashed: [TrashedFile] = []

        switch rule.action {
        case .trash:
            for u in targets where Self.exists(u) {
                do {
                    if let dest = try trasher(u) { trashed.append(TrashedFile(original: u, trashed: dest)) }
                } catch { errorMessage = error.localizedDescription; break }
            }
        case .delete, .emptyTrash:
            for u in targets where Self.exists(u) {
                do { try FileManager.default.removeItem(at: u) } catch { errorMessage = error.localizedDescription; break }
            }
        case .command(let exe, let args):
            let env = ["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"]
            do {
                let r = try await runner.run(executable: exe, arguments: args, environment: env, timeout: Self.commandTimeout)
                if r.timedOut { errorMessage = "\(exe) timed out" }
                else if r.exitCode != 0 { errorMessage = "\(exe) exited with code \(r.exitCode)" }
            } catch { errorMessage = "\(error)" }
        }

        let after = targets.reduce(Int64(0)) { $0 + Self.allocatedSize($1) }
        let freed = max(0, before - after)
        if let m = errorMessage { return fail(item, m, freed: freed, trashed: trashed) }
        return ItemOutcome(ruleID: rule.id, success: true, bytesFreed: freed, message: nil, trashed: trashed)
    }

    static func exists(_ u: URL) -> Bool {
        (try? u.checkResourceIsReachable()) == true || (try? FileManager.default.destinationOfSymbolicLink(atPath: u.path)) != nil
    }

    static func allocatedSize(_ input: URL) -> Int64 {
        let url = URL(fileURLWithPath: input.path)   // fresh URL: avoid cached resource values
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isDirectoryKey]
        func size(_ u: URL) -> Int64 {
            let v = try? u.resourceValues(forKeys: keys)
            return Int64(v?.totalFileAllocatedSize ?? v?.fileAllocatedSize ?? 0)
        }
        var total = size(url)
        if let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }) {
            for case let u as URL in e { total += size(u) }
        }
        return total
    }
}

import Foundation
import TidyCore

enum Mock {
    @MainActor
    static func makeModel(home: URL) -> AppModel {
        let m = AppModel(rules: MockRuleProvider(), scanner: MockScanner(), cleaner: MockCleaner(), home: home)
        // Mock mode never touches real history or the real Trash.
        m.historyStore = HistoryStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("tidy-mock-history"))
        m.restoreHandler = { files in
            Thread.sleep(forTimeInterval: 0.6)
            return RestoreResult(restored: files)
        }
        return m
    }
}

private let GB: Int64 = 1_000_000_000
private let MB: Int64 = 1_000_000

// Rule has no public memberwise init, so build it through its Codable form.
private struct RuleSpec: Codable {
    var id: String, title: String, category: TidyCore.Category, risk: Risk, paths: [String]
    var detectCommand: String?, action: ActionKind, summary: String, impact: String
    var regenerates: Bool, requiresQuit: String?
}

private func rule(_ id: String, _ title: String, _ cat: TidyCore.Category, _ risk: Risk, _ paths: [String],
                  _ action: ActionKind, _ summary: String, _ impact: String,
                  regen: Bool, quit: String? = nil) -> Rule {
    let spec = RuleSpec(id: id, title: title, category: cat, risk: risk, paths: paths, detectCommand: nil,
                        action: action, summary: summary, impact: impact, regenerates: regen, requiresQuit: quit)
    let data = try! JSONEncoder().encode(spec)
    return try! JSONDecoder().decode(Rule.self, from: data)
}

private let mockSizes: [String: Int64] = [
    "app-caches": 3_400 * MB, "playwright": 2_600 * MB, "npm-cache": 4_700 * MB,
    "xcode-devicesupport": 5_200 * MB, "screen-recordings": 3_100 * MB, "logs": 724 * MB,
    "trash": 1_900 * MB, "old-installers": 1_200 * MB, "mail-downloads": 860 * MB,
    "unused-apps": 1_500 * MB, "docker": 6_800 * MB, "ios-backups": 9_400 * MB,
]

struct MockRuleProvider: RuleProviding {
    func loadRules() throws -> [Rule] {
        [
            rule("app-caches", "App caches", .caches, .safe, ["~/Library/Caches/*"], .delete,
                 "Temporary files your apps saved to run faster.",
                 "Apps may open a little slower the first time afterwards.", regen: true),
            rule("playwright", "Playwright browsers", .developer, .safe, ["~/Library/Caches/ms-playwright"], .delete,
                 "Test browsers downloaded by developer tools.",
                 "They are downloaded again if a tool needs them.", regen: true),
            rule("npm-cache", "npm cache", .developer, .safe, ["~/.npm/_cacache"], .command("npm", ["cache", "clean", "--force"]),
                 "Downloaded packages kept for faster installs.",
                 "Future installs re-download what they need.", regen: true),
            rule("xcode-devicesupport", "Xcode device support files", .developer, .safe,
                 ["~/Library/Developer/Xcode/iOS DeviceSupport/*"], .trash,
                 "Old iPhone/iPad debugging files from Xcode.",
                 "Xcode recreates them when you connect a device.", regen: true),
            rule("screen-recordings", "Screen recordings", .largeFiles, .checkFirst, ["~/Movies/Screen Recording*"], .trash,
                 "Videos you recorded of your screen.",
                 "These are your own files. They go to the Trash so you can recover them.", regen: false),
            rule("logs", "Log files", .logs, .safe, ["~/Library/Logs/*"], .delete,
                 "Diagnostic notes apps write as they run.",
                 "Nothing you'd notice. Apps start fresh logs.", regen: true),
            rule("trash", "Trash", .trash, .checkFirst, ["~/.Trash/*"], .emptyTrash,
                 "Files you already threw away.",
                 "Emptying the Trash cannot be undone.", regen: false),
            rule("old-installers", "Old installers (.dmg, .pkg)", .downloads, .checkFirst, ["~/Downloads/*.dmg"], .trash,
                 "Installer files left in Downloads.",
                 "You can download them again from the app's website.", regen: false),
            rule("mail-downloads", "Mail attachments already saved", .mail, .safe, ["~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads/*"], .trash,
                 "Copies of attachments you opened from Mail.",
                 "Mail can fetch them again from the server.", regen: true, quit: "com.apple.mail"),
            rule("unused-apps", "Apps you haven't opened in a year", .apps, .checkFirst, ["/Applications/OldApp.app"], .trash,
                 "Apps that haven't been used for a long time.",
                 "You'd need to reinstall them to use them again.", regen: false),
            rule("docker", "Docker images & containers", .developer, .careful, ["~/Library/Containers/com.docker.docker/Data"],
                 .command("docker", ["system", "prune", "-a", "--volumes"]),
                 "Everything Docker stored, including unused data volumes.",
                 "Databases stored in Docker volumes are lost for good.", regen: false),
            rule("ios-backups", "iPhone & iPad backups", .backups, .careful, ["~/Library/Application Support/MobileSync/Backup/*"], .trash,
                 "Old backups of your devices made on this Mac.",
                 "If your device breaks, you may not be able to restore from these.", regen: false),
        ]
    }
}

struct MockScanner: Scanning {
    func scan(rules: [Rule], home: URL) -> AsyncStream<ScanItem> {
        AsyncStream { cont in
            let task = Task {
                for r in rules {
                    try? await Task.sleep(for: .milliseconds(350))
                    if Task.isCancelled { break }
                    let paths = r.paths.map { URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath.replacingOccurrences(of: "/Users/__home__", with: home.path)) }
                    cont.yield(ScanItem(rule: r, bytes: mockSizes[r.id] ?? 0, resolvedPaths: paths))
                }
                cont.finish()
            }
            cont.onTermination = { _ in task.cancel() }
        }
    }
    func diskUsage() -> DiskUsage { DiskUsage(total: 228 * GB, used: 191 * GB) }
}

struct MockCleaner: Cleaning {
    func clean(_ items: [ScanItem], dryRun: Bool, home: URL) async -> [ItemOutcome] {
        var out: [ItemOutcome] = []
        for item in items {
            try? await Task.sleep(for: .milliseconds(400))
            if item.rule.id == "mail-downloads" {
                out.append(ItemOutcome(ruleID: item.rule.id, success: false, bytesFreed: 0,
                                       message: "Mail is open. Quit Mail and try again."))
            } else {
                var trashed: [TrashedFile] = []
                if !dryRun, case .trash = item.rule.action, let p = item.resolvedPaths.first {
                    trashed = [TrashedFile(original: p, trashed: home.appendingPathComponent(".Trash/" + p.lastPathComponent))]
                }
                out.append(ItemOutcome(ruleID: item.rule.id, success: true, bytesFreed: dryRun ? 0 : item.bytes,
                                       message: dryRun ? "Dry run: nothing changed." : nil, trashed: trashed))
            }
        }
        return out
    }
}

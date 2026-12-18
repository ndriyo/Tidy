import Testing
import Foundation
@testable import TidyCore

final class FakeProcessRunner: ProcessRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [(String, [String])] = []
    var calls: [(String, [String])] { lock.lock(); defer { lock.unlock() }; return _calls }
    var result = ProcessResult(exitCode: 0)
    func run(executable: String, arguments: [String], environment: [String: String], timeout: TimeInterval) async throws -> ProcessResult {
        lock.withLock { _calls.append((executable, arguments)) }
        return result
    }
}

final class TrashRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _urls: [URL] = []
    var urls: [URL] { lock.lock(); defer { lock.unlock() }; return _urls }
    /// Simulates the Trash by moving into `bin` (a temp dir). Never touches the real Trash.
    var bin: URL?
    func trash(_ u: URL) throws -> URL? {
        lock.lock(); _urls.append(u); lock.unlock()
        guard let bin else { try FileManager.default.removeItem(at: u); return nil }
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let dest = bin.appendingPathComponent(UUID().uuidString + "-" + u.lastPathComponent)
        try FileManager.default.moveItem(at: u, to: dest)
        return dest
    }
}

final class CleanerTests {
    let home: URL
    let fm = FileManager.default

    init() {
        home = fm.temporaryDirectory.appendingPathComponent("tidy-clean-\(UUID().uuidString)").resolvingSymlinksInPath()
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
    }
    deinit { try? fm.removeItem(at: home) }

    func rule(_ id: String, _ paths: [String], _ action: ActionKind, quit: String? = nil) -> Rule {
        Rule(id: id, title: id, category: .caches, risk: .safe, paths: paths, detectCommand: nil,
             action: action, summary: "", impact: "", regenerates: true, requiresQuit: quit)
    }
    func file(_ rel: String, size: Int = 20000) -> URL {
        let u = home.appendingPathComponent(rel)
        try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        fm.createFile(atPath: u.path, contents: Data(count: size))
        return u
    }
    func cleaner(runner: ProcessRunning = FakeProcessRunner(), running: Bool = false, rec: TrashRecorder = TrashRecorder()) -> Cleaner {
        Cleaner(runner: runner, isAppRunning: { _ in running }, trasher: { try rec.trash($0) })
    }

    @Test func dryRunChangesNothing() async {
        let f = file("Library/Caches/a/x.bin")
        let dir = f.deletingLastPathComponent()
        let rec = TrashRecorder()
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .delete), bytes: 123, resolvedPaths: [dir])
        let item2 = ScanItem(rule: rule("b", ["~/Library/Caches/a"], .trash), bytes: 5, resolvedPaths: [dir])
        let out = await cleaner(rec: rec).clean([item, item2], dryRun: true, home: home)
        #expect(fm.fileExists(atPath: f.path))
        #expect(rec.urls.isEmpty)
        #expect(out.allSatisfy { $0.trashed.isEmpty })
        #expect(out[0] == ItemOutcome(ruleID: "a", success: true, bytesFreed: 123, message: "Dry run"))
        #expect(out[1].message == "Dry run")
    }

    @Test func deleteMeasuresBytes() async {
        let f = file("Library/Caches/a/x.bin", size: 100_000)
        let dir = f.deletingLastPathComponent()
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .delete), bytes: 0, resolvedPaths: [dir])
        let out = await cleaner().clean([item], dryRun: false, home: home)
        #expect(out[0].success)
        #expect(out[0].bytesFreed >= 100_000, "freed \(out[0].bytesFreed)")
        #expect(!(fm.fileExists(atPath: dir.path)))
    }

    @Test func trashUsesTrasher() async {
        let f = file("Library/Caches/a/x.bin")
        let rec = TrashRecorder()
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .trash), bytes: 0, resolvedPaths: [f.deletingLastPathComponent()])
        let out = await cleaner(rec: rec).clean([item], dryRun: false, home: home)
        #expect(out[0].success)
        #expect(rec.urls.count == 1)
        #expect(out[0].trashed.isEmpty)   // trasher returned no URL
    }

    @Test func trashRecordsOriginalAndDestination() async {
        let f = file("Library/Caches/a/x.bin")
        let dir = f.deletingLastPathComponent()
        let rec = TrashRecorder(); rec.bin = home.appendingPathComponent(".Trash")
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .trash), bytes: 0, resolvedPaths: [dir])
        let out = await cleaner(rec: rec).clean([item], dryRun: false, home: home)
        #expect(out[0].trashed.count == 1)
        #expect(out[0].trashed[0].original == dir)
        #expect(fm.fileExists(atPath: out[0].trashed[0].trashed.path))
    }

    @Test func deleteAndCommandRecordNothing() async {
        let dir = file("Library/Caches/a/x.bin").deletingLastPathComponent()
        let del = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .delete), bytes: 0, resolvedPaths: [dir])
        let cmd = ScanItem(rule: rule("c", [], .command("npm", ["x"])), bytes: 0, resolvedPaths: [])
        let out = await cleaner().clean([del, cmd], dryRun: false, home: home)
        #expect(out.allSatisfy { $0.trashed.isEmpty })
    }

    @Test func failureIsolation() async {
        let good = file("Library/Caches/good/x.bin").deletingLastPathComponent()
        let bad = file("Documents/y.bin").deletingLastPathComponent()
        let items = [
            ScanItem(rule: rule("bad", ["~/Library/Caches/bad"], .delete), bytes: 1, resolvedPaths: [bad]),
            ScanItem(rule: rule("good", ["~/Library/Caches/good"], .delete), bytes: 1, resolvedPaths: [good]),
        ]
        let out = await cleaner().clean(items, dryRun: false, home: home)
        #expect(!(out[0].success))
        #expect(fm.fileExists(atPath: bad.path))
        #expect(out[1].success)
        #expect(!(fm.fileExists(atPath: good.path)))
    }

    @Test func oneBadPathTouchesNothingInItem() async {
        let good = file("Library/Caches/a/x.bin").deletingLastPathComponent()
        let bad = home.appendingPathComponent("Documents")
        try? fm.createDirectory(at: bad, withIntermediateDirectories: true)
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a", "~/Documents"], .delete), bytes: 1, resolvedPaths: [good, bad])
        let out = await cleaner().clean([item], dryRun: false, home: home)
        #expect(!(out[0].success))
        #expect(fm.fileExists(atPath: good.path))
        #expect(fm.fileExists(atPath: bad.path))
    }

    @Test func quitRequired() async {
        let dir = file("Library/Caches/a/x.bin").deletingLastPathComponent()
        let item = ScanItem(rule: rule("a", ["~/Library/Caches/a"], .delete, quit: "com.x.app"), bytes: 1, resolvedPaths: [dir])
        let out = await cleaner(running: true).clean([item], dryRun: false, home: home)
        #expect(!(out[0].success))
        #expect(out[0].message?.contains("quit") == true)
        #expect(fm.fileExists(atPath: dir.path))
    }

    @Test func commandAllowlist() async {
        let fake = FakeProcessRunner()
        let bad = ScanItem(rule: rule("bad", [], .command("rm", ["-rf", "/"])), bytes: 0, resolvedPaths: [])
        let ok = ScanItem(rule: rule("ok", [], .command("npm", ["cache", "clean", "--force"])), bytes: 0, resolvedPaths: [])
        let out = await cleaner(runner: fake).clean([bad, ok], dryRun: false, home: home)
        #expect(!(out[0].success))
        #expect(out[1].success)
        #expect(fake.calls.count == 1)
        #expect(fake.calls[0].0 == "npm")
    }

    @Test func commandDryRunDoesNotRun() async {
        let fake = FakeProcessRunner()
        let ok = ScanItem(rule: rule("ok", [], .command("npm", ["x"])), bytes: 9, resolvedPaths: [])
        let out = await cleaner(runner: fake).clean([ok], dryRun: true, home: home)
        #expect(fake.calls.isEmpty)
        #expect(out[0].bytesFreed == 9)
    }

    @Test func commandFailureExitCode() async {
        let fake = FakeProcessRunner(); fake.result = ProcessResult(exitCode: 1)
        let ok = ScanItem(rule: rule("ok", [], .command("brew", ["cleanup"])), bytes: 0, resolvedPaths: [])
        let out = await cleaner(runner: fake).clean([ok], dryRun: false, home: home)
        #expect(!(out[0].success))
    }

    @Test func emptyTrashUsesInjectedHome() async {
        let a = file(".Trash/a.bin", size: 50_000)
        let b = file(".Trash/dir/b.bin", size: 50_000)
        let item = ScanItem(rule: rule("t", ["~/.Trash"], .emptyTrash), bytes: 0, resolvedPaths: [home.appendingPathComponent(".Trash")])
        let out = await cleaner().clean([item], dryRun: false, home: home)
        #expect(out[0].success)
        #expect(!(fm.fileExists(atPath: a.path)))
        #expect(!(fm.fileExists(atPath: b.path)))
        #expect(fm.fileExists(atPath: home.appendingPathComponent(".Trash").path))
        #expect(out[0].bytesFreed >= 100_000, "freed \(out[0].bytesFreed)")
    }
}

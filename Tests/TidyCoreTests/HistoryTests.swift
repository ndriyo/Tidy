import Testing
import Foundation
@testable import TidyCore

final class HistoryTests {
    let home: URL
    let fm = FileManager.default
    init() {
        home = fm.temporaryDirectory.appendingPathComponent("tidy-hist-\(UUID().uuidString)").resolvingSymlinksInPath()
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
    }
    deinit { try? fm.removeItem(at: home) }

    func run(_ n: Int = 1) -> HistoryRun {
        HistoryRun(bytesFreed: Int64(n), items: [HistoryItem(title: "t\(n)", bytes: 5, success: true)])
    }
    func file(_ rel: String) -> URL {
        let u = home.appendingPathComponent(rel)
        try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        fm.createFile(atPath: u.path, contents: Data(count: 10))
        return u
    }

    @Test func roundTripAndNewestFirst() {
        let s = HistoryStore(directory: home.appendingPathComponent("hist"))
        #expect(s.load().isEmpty)
        s.append(run(1)); s.append(run(2))
        let l = s.load()
        #expect(l.map(\.bytesFreed) == [2, 1])
        #expect(l[0].items[0].title == "t2")
    }

    @Test func keepsLast50() {
        let s = HistoryStore(directory: home)
        for i in 1...55 { s.append(run(i)) }
        let l = s.load()
        #expect(l.count == 50)
        #expect(l.first?.bytesFreed == 55)
        #expect(l.last?.bytesFreed == 6)
    }

    @Test func markRestored() {
        let s = HistoryStore(directory: home)
        let r = HistoryRun(bytesFreed: 1, items: [], trashed: [TrashedFile(original: home, trashed: home)])
        s.append(r)
        #expect(s.load()[0].canUndo)
        s.markRestored(r.id)
        #expect(s.load()[0].restored)
        #expect(!s.load()[0].canUndo)
    }

    @Test func corruptFileLoadsEmpty() throws {
        try Data("nope".utf8).write(to: home.appendingPathComponent("history.json"))
        #expect(HistoryStore(directory: home).load().isEmpty)
    }

    // MARK: Restorer
    @Test func restoresAndCreatesParent() {
        let trashed = file(".Trash/x.txt")
        let original = home.appendingPathComponent("Downloads/sub/x.txt")
        let r = Restorer(home: home).restore([TrashedFile(original: original, trashed: trashed)])
        #expect(r.restored.count == 1 && r.isComplete)
        #expect(fm.fileExists(atPath: original.path))
        #expect(!fm.fileExists(atPath: trashed.path))
    }

    @Test func refusesToOverwrite() {
        let trashed = file(".Trash/x.txt")
        let original = file("Downloads/x.txt")
        let r = Restorer(home: home).restore([TrashedFile(original: original, trashed: trashed)])
        #expect(r.failed.count == 1)
        #expect(fm.fileExists(atPath: trashed.path))
    }

    @Test func skipsMissingFromTrash() {
        let r = Restorer(home: home).restore([TrashedFile(original: home.appendingPathComponent("a"),
                                                          trashed: home.appendingPathComponent(".Trash/gone"))])
        #expect(r.restored.isEmpty && r.failed.count == 1)
    }

    @Test func refusesOutsideHomeAndDenied() {
        let trashed = file(".Trash/x.txt")
        let outside = URL(fileURLWithPath: "/tmp/tidy-should-not-exist-\(UUID().uuidString)")
        let denied = home.appendingPathComponent("Library/Keychains/x.txt")
        let r = Restorer(home: home, mover: { _, _ in Issue.record("mover must not run") })
            .restore([TrashedFile(original: outside, trashed: trashed),
                      TrashedFile(original: denied, trashed: trashed)])
        #expect(r.failed.count == 2)
        #expect(!fm.fileExists(atPath: outside.path))
    }

    @Test func refusesSourceOutsideTrash() {
        let notTrash = file("Documents/real.txt")
        let r = Restorer(home: home, mover: { _, _ in Issue.record("mover must not run") })
            .restore([TrashedFile(original: home.appendingPathComponent("Downloads/real.txt"), trashed: notTrash)])
        #expect(r.failed.count == 1)
    }

    @Test func moverErrorReported() {
        struct Boom: Error {}
        let trashed = file(".Trash/x.txt")
        let r = Restorer(home: home, mover: { _, _ in throw Boom() })
            .restore([TrashedFile(original: home.appendingPathComponent("x.txt"), trashed: trashed)])
        #expect(r.failed.count == 1 && r.restored.isEmpty)
    }
}

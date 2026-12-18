import Foundation
import Testing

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
        s.append(run(1))
        s.append(run(2))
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

    @Test func decodesOldFilesWithRemovedKeys() throws {
        let json = """
            [{"id":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F","date":"2026-01-01T00:00:00Z","bytesFreed":42,
              "items":[{"title":"x","bytes":5,"success":true}],"isDryRun":false,"restored":true,
              "trashed":[{"original":"file:///a","trashed":"file:///b"}]}]
            """
        try Data(json.utf8).write(to: home.appendingPathComponent("history.json"))
        let l = HistoryStore(directory: home).load()
        #expect(l.count == 1 && l[0].bytesFreed == 42 && l[0].items.count == 1)
    }

    @Test func corruptFileLoadsEmpty() throws {
        try Data("nope".utf8).write(to: home.appendingPathComponent("history.json"))
        #expect(HistoryStore(directory: home).load().isEmpty)
    }
}

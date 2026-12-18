import Foundation
import Testing

@testable import TidyCore

final class ScannerTests {
    let home: URL
    let fm = FileManager.default
    init() throws {
        home = fm.temporaryDirectory.appendingPathComponent("tidy-scan-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }
    deinit { try? fm.removeItem(at: home) }

    func write(_ rel: String, blocks: Int) throws {
        let u = home.appendingPathComponent(rel)
        try fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x41, count: 4096 * blocks).write(to: u)
    }

    func rule(_ id: String, _ paths: [String], action: ActionKind = .trash) -> Rule {
        Rule(
            id: id, title: id, category: .caches, risk: .safe, paths: paths, detectCommand: nil,
            action: action, summary: "", impact: "", regenerates: true, requiresQuit: nil)
    }

    func run(_ rules: [Rule]) async -> [String: ScanItem] {
        var out: [String: ScanItem] = [:]
        for await i in Scanner().scan(rules: rules, home: home) { out[i.rule.id] = i }
        return out
    }

    @Test func testSizeAndMissingSkipped() async throws {
        try write("Library/Caches/a/f1", blocks: 10)
        try write("Library/Caches/a/sub/f2", blocks: 5)
        let r = await run([rule("c", ["~/Library/Caches/a"]), rule("m", ["~/nope"])])
        #expect(r["m"] == nil)
        let b = try #require(r["c"]).bytes
        #expect(b >= 15 * 4096)
        #expect(b < 15 * 4096 + 64 * 1024)
    }

    @Test func testGlob() async throws {
        try write("Downloads/a.dmg", blocks: 4)
        try write("Downloads/b.dmg", blocks: 4)
        try write("Downloads/c.txt", blocks: 100)
        let r = await run([rule("d", ["~/Downloads/*.dmg"])])
        let item = try #require(r["d"])
        #expect(item.resolvedPaths.count == 2)
        #expect(item.bytes == 8 * 4096)
    }

    @Test func testSymlinkNotFollowed() async throws {
        try write("big/f", blocks: 200)
        let dir = home.appendingPathComponent("X")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: dir.appendingPathComponent("link"), withDestinationURL: home.appendingPathComponent("big"))
        try write("X/real", blocks: 2)
        let r = await run([rule("s", ["~/X"])])
        let b = try #require(r["s"]).bytes
        #expect(b < 100 * 4096)
    }

    @Test func testHardLinkCountedOnce() async throws {
        try write("H/orig", blocks: 50)
        try fm.linkItem(at: home.appendingPathComponent("H/orig"), to: home.appendingPathComponent("H/copy"))
        let r = await run([rule("h", ["~/H"])])
        let b = try #require(r["h"]).bytes
        #expect(b >= 50 * 4096)
        #expect(b < 80 * 4096)
    }

    @Test func testUnreadableDirDoesNotCrash() async throws {
        try write("U/ok", blocks: 3)
        try write("U/locked/secret", blocks: 3)
        let locked = home.appendingPathComponent("U/locked").path
        chmod(locked, 0o000)
        defer { chmod(locked, 0o755) }
        let r = await run([rule("u", ["~/U"])])
        #expect(r["u"] != nil)
    }

    @Test func testEmptyTrashAndCommand() async throws {
        try write(".Trash/x", blocks: 6)
        let r = await run([
            rule("t", [], action: .emptyTrash),
            rule("cmd", [], action: .command("npm", ["cache", "clean"])),
        ])
        #expect(try #require(r["t"]).bytes >= 6 * 4096)
        #expect(r["cmd"] == nil)
    }

    @Test func testDiskUsage() {
        let d = Scanner().diskUsage()
        #expect(d.total > 0)
        #expect(d.used <= d.total)
    }
}

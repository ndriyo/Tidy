import Foundation
import Testing

@testable import TidyCore

func thrownError(_ f: () throws -> Void) -> Error? {
    do {
        try f()
        return nil
    } catch { return error }
}

final class SafetyGuardTests {
    let home: URL
    let guardian = SafetyGuard()

    init() {
        home = FileManager.default.temporaryDirectory
            .appendingPathComponent("tidy-safety-\(UUID().uuidString)").resolvingSymlinksInPath()
        try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: home) }

    func rule(_ paths: [String]) -> Rule {
        Rule(
            id: "r", title: "t", category: .caches, risk: .safe, paths: paths, detectCommand: nil,
            action: .delete, summary: "", impact: "", regenerates: true, requiresQuit: nil)
    }
    func mk(_ rel: String) -> URL {
        let u = home.appendingPathComponent(rel)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    @Test func allowsInsideDeclaredRoot() throws {
        let c = mk("Library/Caches/foo")
        try guardian.validate(c, for: rule(["~/Library/Caches/foo"]), home: home)
        try guardian.validate(c.appendingPathComponent("x"), for: rule(["~/Library/Caches/foo"]), home: home)
        try guardian.validate(c, for: rule(["~/Library/Caches/*"]), home: home)
    }

    @Test func globRootItselfRejected() {
        let c = mk("Library/Caches")
        #expect(thrownError { try guardian.validate(c, for: rule(["~/Library/Caches/*"]), home: home) } != nil)
    }

    @Test func denyList() {
        let denied = [
            "Documents", "Desktop", "Pictures", "Music", "Movies", "Library",
            "Library/CloudStorage", "Library/CloudStorage/x", "Library/Mobile Documents",
            "Library/Keychains", "",
        ]
        for d in denied {
            let u = d.isEmpty ? home : mk(d)
            #expect(thrownError { try guardian.validate(u, for: rule(["~"]), home: home) } != nil, Comment(rawValue: d))
        }
        for p in [
            "/", "/System", "/System/Library/AssetsV2", "/usr", "/usr/local", "/bin", "/sbin",
            "/private/var/db", "/Library", "/Applications",
        ] {
            #expect(thrownError { try guardian.validate(URL(fileURLWithPath: p), for: rule([p]), home: home) } != nil, Comment(rawValue: p))
        }
    }

    @Test func declaredRootParentRejected() {
        let parent = mk("Library/Caches")
        #expect(thrownError { try guardian.validate(parent, for: rule(["~/Library/Caches/foo"]), home: home) } is SafetyError)
        let other = mk("Library/Caches/bar")
        #expect(thrownError { try guardian.validate(other, for: rule(["~/Library/Caches/foo"]), home: home) } != nil)
    }

    @Test func traversal() {
        let u = URL(fileURLWithPath: home.path + "/Library/Caches/foo/../../../Documents")
        let e = thrownError { try guardian.validate(u, for: rule(["~/Library/Caches/foo"]), home: home) }
        #expect(e as? SafetyError == .pathTraversal(u.path))
    }

    @Test func symlinkEscape() throws {
        let root = mk("Library/Caches/foo")
        let outside = FileManager.default.temporaryDirectory
            .appendingPathComponent("tidy-outside-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: outside) }
        let link = root.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        let e = thrownError { try guardian.validate(link, for: rule(["~/Library/Caches/foo"]), home: home) }
        guard case .symlinkEscape? = e as? SafetyError else {
            Issue.record("got \(String(describing: e))")
            return
        }
    }

    @Test func symlinkToDeniedDir() throws {
        let root = mk("Library/Caches/foo")
        let docs = mk("Documents")
        let link = root.appendingPathComponent("d")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: docs)
        #expect(thrownError { try guardian.validate(link, for: rule(["~/Library/Caches/foo"]), home: home) } != nil)
    }

    @Test func outsideHome() {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("elsewhere")
        let e = thrownError { try guardian.validate(u, for: rule(["~/Library/Caches/foo"]), home: home) }
        guard case .outsideAllowedRoots? = e as? SafetyError else {
            Issue.record("got \(String(describing: e))")
            return
        }
    }
}

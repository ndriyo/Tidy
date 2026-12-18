import Foundation
import Testing

@testable import TidyCore

final class DiscoveryTests {
    let home: URL
    let fm = FileManager.default
    init() throws {
        home = fm.temporaryDirectory.appendingPathComponent("tidy-disc-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }
    deinit { try? fm.removeItem(at: home) }

    @discardableResult
    func write(_ rel: String, blocks: Int, ageDays: Int = 90) throws -> URL {
        let u = home.appendingPathComponent(rel)
        try fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x41, count: 4096 * blocks).write(to: u)
        try age(u, days: ageDays)
        return u
    }
    func age(_ u: URL, days: Int) throws {
        let d = Date().addingTimeInterval(-Double(days) * 86_400)
        try fm.setAttributes([.modificationDate: d], ofItemAtPath: u.path)
    }
    func large(_ d: LargeFileDiscoverer) async -> [ScanItem] {
        var out: [ScanItem] = []
        for await i in d.discover(home: home) { out.append(i) }
        return out
    }
    func nodes(_ d: NodeModulesDiscoverer) async -> [ScanItem] {
        var out: [ScanItem] = []
        for await i in d.discover(home: home) { out.append(i) }
        return out
    }

    @Test func thresholdAndRuleShape() async throws {
        try write("Downloads/big.mov", blocks: 20)
        try write("Downloads/small.bin", blocks: 2)
        let items = await large(LargeFileDiscoverer(minimumBytes: 10 * 4096))
        #expect(items.count == 1)
        let r = try #require(items.first).rule
        #expect(r.title == "big.mov")
        #expect(r.id.hasPrefix("large-file:"))
        #expect(r.category == .largeFiles && r.risk == .checkFirst && r.action == .trash)
        #expect(r.regenerates == false)
        #expect(r.summary.contains("video"))
        #expect(r.summary.contains("90 days ago"))
        #expect(
            r.paths.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path } == [
                home.appendingPathComponent("Downloads/big.mov").resolvingSymlinksInPath().path
            ])
    }

    @Test func recentFilesExcluded() async throws {
        try write("Documents/new.bin", blocks: 20, ageDays: 5)
        try write("Documents/old.bin", blocks: 20, ageDays: 60)
        let items = await large(LargeFileDiscoverer(minimumBytes: 4096))
        #expect(items.map(\.rule.title) == ["old.bin"])
    }

    @Test func hiddenLibraryAndPackagesExcluded() async throws {
        try write("Documents/.hidden/x.bin", blocks: 20)
        try write("Documents/.dot.bin", blocks: 20)
        try write("Documents/Photos.photoslibrary/inner.bin", blocks: 20)
        try write("Library/CloudStorage/c.bin", blocks: 20)
        try write("Library/Mobile Documents/m.bin", blocks: 20)
        try write("Library/Caches/l.bin", blocks: 20)
        try write("Elsewhere/e.bin", blocks: 20)
        try write("Documents/proj/node_modules/pkg/n.node", blocks: 20)
        try write("Documents/ok.bin", blocks: 20)
        let items = await large(LargeFileDiscoverer(minimumBytes: 4096))
        #expect(items.map(\.rule.title) == ["ok.bin"])
        // Even if Library were passed as a root, it is never scanned.
        let withLib = await large(LargeFileDiscoverer(minimumBytes: 4096, rootNames: ["Documents", "Library"]))
        #expect(withLib.map(\.rule.title) == ["ok.bin"])
    }

    @Test func capKeepsBiggest() async throws {
        for i in 1...8 { try write("Movies/f\(i).bin", blocks: i * 2) }
        let items = await large(LargeFileDiscoverer(minimumBytes: 4096, maxItems: 3))
        #expect(items.map(\.rule.title) == ["f8.bin", "f7.bin", "f6.bin"])
    }

    @Test func syntheticRulesPassGuardAndDeniedFail() async throws {
        try write("Downloads/a.bin", blocks: 20)
        let item = try #require(await large(LargeFileDiscoverer(minimumBytes: 4096)).first)
        let g = SafetyGuard()
        try g.validate(item.resolvedPaths[0], for: item.rule, home: home)
        // Same rule must not authorise anything else.
        #expect(throws: SafetyError.self) {
            try g.validate(self.home.appendingPathComponent("Documents"), for: item.rule, home: self.home)
        }
        var denied = item.rule
        denied.paths = [home.appendingPathComponent("Library/Keychains/login.keychain-db").path]
        #expect(throws: SafetyError.self) {
            try g.validate(URL(fileURLWithPath: denied.paths[0]), for: denied, home: self.home)
        }
        // A discoverer with a deny-everything guard yields nothing.
        struct DenyAll: SafetyChecking {
            func validate(_ url: URL, for rule: Rule, home: URL) throws { throw SafetyError.denied(url.path) }
        }
        let none = await large(LargeFileDiscoverer(minimumBytes: 4096, safety: DenyAll()))
        #expect(none.isEmpty)
    }

    @Test func nodeModulesFoundNotDescendedAndRecencySkipped() async throws {
        // Old project with nested node_modules inside node_modules (must not be reported separately).
        try write("Documents/old/package.json", blocks: 1)
        try write("Documents/old/node_modules/a/index.js", blocks: 10)
        try write("Documents/old/node_modules/a/node_modules/b/index.js", blocks: 10)
        try write("Documents/old/node_modules/a/package.json", blocks: 1)
        try age(home.appendingPathComponent("Documents/old"), days: 60)
        // Recent project.
        try write("Desktop/fresh/package.json", blocks: 1, ageDays: 1)
        try write("Desktop/fresh/node_modules/x.js", blocks: 10)
        // No package.json: ignored.
        try write("Documents/random/node_modules/x.js", blocks: 10)
        // Hidden and Library locations ignored.
        try write(".hid/p/package.json", blocks: 1)
        try write(".hid/p/node_modules/x.js", blocks: 10)
        try write("Library/p/package.json", blocks: 1)
        try write("Library/p/node_modules/x.js", blocks: 10)
        let items = await nodes(NodeModulesDiscoverer(minimumBytes: 4096))
        #expect(items.count == 1)
        let it = try #require(items.first)
        #expect(it.rule.title == "node_modules in old")
        #expect(it.rule.regenerates && it.rule.category == .developer && it.rule.risk == .checkFirst)
        #expect(it.rule.action == .trash)
        #expect(it.bytes >= 20 * 4096)
        try SafetyGuard().validate(it.resolvedPaths[0], for: it.rule, home: home)
    }

    @Test func nodeModulesCapAndDepth() async throws {
        for i in 1...5 {
            try write("Documents/p\(i)/package.json", blocks: 1)
            try write("Documents/p\(i)/node_modules/x.js", blocks: i * 2)
            try age(home.appendingPathComponent("Documents/p\(i)"), days: 60)
        }
        try write("Documents/a/b/c/d/e/f/g/h/package.json", blocks: 1)
        try write("Documents/a/b/c/d/e/f/g/h/node_modules/x.js", blocks: 50)
        let items = await nodes(NodeModulesDiscoverer(maxDepth: 4, maxItems: 3, minimumBytes: 4096))
        #expect(items.map(\.rule.title) == ["node_modules in p5", "node_modules in p4", "node_modules in p3"])
    }

    @Test func defaultsExist() {
        #expect(DefaultDiscoverers.all().count == 2)
    }

    @Test func commandRulesAreSizedByHintPaths() throws {
        let rules = try RuleLoader(commandExists: { _ in true }).loadRules()
        for id in ["xcode-unavailable-simulators", "docker-prune"] {
            let r = try #require(rules.first { $0.id == id })
            #expect(!r.paths.isEmpty)
        }
    }
}

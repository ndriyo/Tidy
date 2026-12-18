import Foundation
import Testing

@testable import TidyCore

struct RuleLoaderTests {
    private func all() throws -> [Rule] {
        try RuleLoader(commandExists: { _ in true }).loadRules()
    }

    private func json(_ id: String, detect: String? = nil) -> Data {
        let d = detect.map { ",\"detectCommand\":\"\($0)\"" } ?? ""
        return Data(
            """
            [{"id":"\(id)","title":"T","category":"caches","risk":"safe","paths":["~/Library/Caches/x"],
            "action":{"delete":{}},"summary":"s","impact":"i","regenerates":true\(d)}]
            """.utf8)
    }

    @Test func bundledRulesDecode() throws {
        #expect(try all().count >= 25)
    }

    @Test func iDsUnique() throws {
        let ids = try all().map(\.id)
        #expect(ids.count == Set(ids).count)
    }

    @Test func noForbiddenPaths() throws {
        for r in try all() {
            for p in r.paths {
                for bad in ["/System", "/usr", "/private/var/db", "AssetsV2", "CloudStorage"] {
                    #expect(!p.contains(bad), "\(r.id) \(p)")
                }
                #expect(p.hasPrefix("~/"), "\(r.id)")
                #expect(p.trimmingCharacters(in: CharacterSet(charactersIn: "/*")) != "~/Library")
            }
        }
    }

    @Test func safeRulesNeverTrashUserFolders() throws {
        let userFolders = ["~/Documents", "~/Desktop", "~/Downloads", "~/Pictures", "~/Movies", "~/Music"]
        for r in try all() where r.risk == .safe {
            #expect(r.action != .trash, "\(r.id)")
            for p in r.paths { #expect(!userFolders.contains { p.hasPrefix($0) }, "\(r.id)") }
        }
    }

    @Test func commandRulesHaveDetectCommand() throws {
        for r in try all() { if case .command = r.action { #expect(r.detectCommand != nil, "\(r.id)") } }
    }

    @Test func detectCommandFiltering() throws {
        let withBrewOnly = try RuleLoader(commandExists: { $0 == "brew" }).loadRules()
        #expect(withBrewOnly.contains { $0.id == "homebrew-cleanup" })
        #expect(!(withBrewOnly.contains { $0.id == "npm-cache" }))
        #expect(withBrewOnly.contains { $0.id == "spotify-cache" })
    }

    @Test func duplicateIDRejected() {
        let loader = RuleLoader(
            source: { [("a.json", self.json("dup")), ("b.json", self.json("dup"))] },
            commandExists: { _ in true })
        #expect(throws: RuleLoaderError.duplicateID("dup")) { try loader.loadRules() }
    }

    @Test func invalidRuleRejected() {
        let loader = RuleLoader(source: { [("a.json", self.json("Bad_ID"))] }, commandExists: { _ in true })
        #expect(throws: (any Error).self) { try loader.loadRules() }
    }

    @Test func badJSONRejected() {
        let loader = RuleLoader(source: { [("a.json", Data("nope".utf8))] }, commandExists: { _ in true })
        #expect(throws: (any Error).self) { try loader.loadRules() }
    }
}

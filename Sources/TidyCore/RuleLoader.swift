import Foundation

public enum RuleLoaderError: Error, LocalizedError, Equatable {
    case resourcesNotFound
    case decodeFailed(file: String, reason: String)
    case duplicateID(String)
    case invalidRule(id: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case .resourcesNotFound: return "Rule catalog folder \"rules\" was not found in the app bundle."
        case .decodeFailed(let file, let reason): return "Could not read rule file \(file): \(reason)"
        case .duplicateID(let id): return "Duplicate rule id \"\(id)\"."
        case .invalidRule(let id, let reason): return "Invalid rule \"\(id)\": \(reason)"
        }
    }
}

public struct RuleLoader: RuleProviding {
    /// Returns (fileName, json data) for every catalog file.
    public typealias FileSource = @Sendable () throws -> [(name: String, data: Data)]
    /// Returns true if the command can be found on PATH.
    public typealias CommandLookup = @Sendable (String) -> Bool

    private let source: FileSource
    private let commandExists: CommandLookup

    public init(
        source: @escaping FileSource = RuleLoader.bundledFiles,
        commandExists: @escaping CommandLookup = RuleLoader.defaultCommandExists
    ) {
        self.source = source
        self.commandExists = commandExists
    }

    public func loadRules() throws -> [Rule] {
        var seen = Set<String>()
        var result: [Rule] = []
        let decoder = JSONDecoder()
        for file in try source().sorted(by: { $0.name < $1.name }) {
            let rules: [Rule]
            do { rules = try decoder.decode([Rule].self, from: file.data) } catch {
                throw RuleLoaderError.decodeFailed(file: file.name, reason: String(describing: error))
            }
            for rule in rules {
                try Self.validate(rule)
                guard seen.insert(rule.id).inserted else { throw RuleLoaderError.duplicateID(rule.id) }
                if let cmd = rule.detectCommand, !commandExists(cmd) { continue }
                result.append(rule)
            }
        }
        return result
    }

    // MARK: Validation

    static let forbiddenPrefixes = ["/System", "/usr", "/private/var/db", "/bin", "/sbin", "/Library", "/Applications"]

    public static func validate(_ rule: Rule) throws {
        func fail(_ r: String) -> RuleLoaderError { .invalidRule(id: rule.id, reason: r) }
        let idOK = rule.id.range(of: "^[a-z0-9]+(-[a-z0-9]+)*$", options: .regularExpression) != nil
        guard idOK else { throw fail("id must be kebab-case") }
        guard !rule.title.trimmingCharacters(in: .whitespaces).isEmpty else { throw fail("empty title") }
        guard !rule.summary.trimmingCharacters(in: .whitespaces).isEmpty else { throw fail("empty summary") }
        guard !rule.impact.trimmingCharacters(in: .whitespaces).isEmpty else { throw fail("empty impact") }
        switch rule.action {
        case .trash, .delete:
            guard !rule.paths.isEmpty else { throw fail("trash/delete rules need at least one path") }
        case .command(let cmd, _):
            guard !cmd.isEmpty else { throw fail("empty command") }
            guard rule.detectCommand != nil else { throw fail("command rules need a detectCommand") }
        case .emptyTrash: break
        }
        if case .delete = rule.action, rule.risk == .checkFirst {
            throw fail("checkFirst rules must move to Trash, not delete")
        }
        for p in rule.paths {
            guard p.hasPrefix("~/") else { throw fail("path must start with ~/: \(p)") }
            guard !p.contains("..") else { throw fail("path contains ..: \(p)") }
            let rest = String(p.dropFirst(2)).trimmingCharacters(in: CharacterSet(charactersIn: "/*"))
            guard !rest.isEmpty, rest != "Library" else { throw fail("path too broad: \(p)") }
            if p.contains("AssetsV2") || p.contains("CloudStorage") { throw fail("forbidden path: \(p)") }
        }
    }

    // MARK: Defaults

    public static let bundledFiles: FileSource = {
        let fm = FileManager.default
        let base = Bundle.module.resourceURL
        let candidates = [base?.appendingPathComponent("Resources/rules"), base?.appendingPathComponent("rules")]
        guard let dir = candidates.compactMap({ $0 }).first(where: { fm.fileExists(atPath: $0.path) }) else {
            throw RuleLoaderError.resourcesNotFound
        }
        let files = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        return try files.map { ($0.lastPathComponent, try Data(contentsOf: $0)) }
    }

    public static let defaultCommandExists: CommandLookup = { cmd in
        let fm = FileManager.default
        var dirs = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        for extra in ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"] where !dirs.contains(extra) {
            dirs.append(extra)
        }
        return dirs.contains { fm.isExecutableFile(atPath: ($0 as NSString).appendingPathComponent(cmd)) }
    }
}

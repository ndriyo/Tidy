import Foundation

public enum SafetyError: Error, Sendable, Equatable, CustomStringConvertible {
    case pathTraversal(String)
    case denied(String)
    case outsideAllowedRoots(String)
    case symlinkEscape(String)

    public var description: String {
        switch self {
        case .pathTraversal(let p): return "Path contains '..': \(p)"
        case .denied(let p): return "Protected location, will not touch: \(p)"
        case .outsideAllowedRoots(let p): return "Path is outside the places this rule may clean: \(p)"
        case .symlinkEscape(let p): return "Symbolic link leads outside the allowed folder: \(p)"
        }
    }
}

public struct SafetyGuard: SafetyChecking {
    public init() {}

    static func resolve(_ url: URL) -> String {
        url.resolvingSymlinksInPath().standardized.path
    }

    static func isInside(_ path: String, _ root: String) -> Bool {
        if root == "/" { return true }
        return path == root || path.hasPrefix(root + "/")
    }

    static func expand(_ p: String, home: URL) -> String {
        if p == "~" { return home.path }
        if p.hasPrefix("~/") { return home.path + "/" + p.dropFirst(2) }
        return p
    }

    public func validate(_ url: URL, for rule: Rule, home: URL) throws {
        let raw = url.path
        if url.pathComponents.contains("..") { throw SafetyError.pathTraversal(raw) }

        let homeResolved = Self.resolve(home)
        let homeLexical = home.standardized.path
        let lexical = url.standardized.path
        let resolved = Self.resolve(url)

        // Deny list (checked on both lexical and resolved paths).
        let h = homeResolved
        let exactDeny: [String] = [
            "/", "/Library", "/Applications", h, h + "/Library",
            h + "/Documents", h + "/Desktop", h + "/Pictures", h + "/Music", h + "/Movies",
        ]
        let treeDeny: [String] = [
            "/System", "/usr", "/bin", "/sbin", "/private/var/db",
            "/System/Library/AssetsV2",
            h + "/Library/CloudStorage", h + "/Library/Mobile Documents", h + "/Library/Keychains",
        ]
        let lexExact =
            exactDeny + [
                homeLexical, homeLexical + "/Library", homeLexical + "/Documents",
                homeLexical + "/Desktop", homeLexical + "/Pictures",
                homeLexical + "/Music", homeLexical + "/Movies",
            ]
        let lexTree =
            treeDeny + [
                homeLexical + "/Library/CloudStorage",
                homeLexical + "/Library/Mobile Documents",
                homeLexical + "/Library/Keychains",
            ]
        for p in [resolved, lexical] {
            if lexExact.contains(p) { throw SafetyError.denied(p) }
            for d in lexTree where Self.isInside(p, d) { throw SafetyError.denied(p) }
        }

        // Rule-declared roots.
        struct Root {
            var lexical: String
            var resolved: String
            var strict: Bool
        }
        var roots: [Root] = []
        for declared in rule.paths {
            var comps = Self.expand(declared, home: home).split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            var strict = false
            if let i = comps.firstIndex(where: { $0.contains("*") || $0.contains("?") || $0.contains("[") }) {
                comps = Array(comps[..<i])
                strict = true
            }
            if comps.contains("..") { continue }
            let lex = "/" + comps.joined(separator: "/")
            let res = Self.resolve(URL(fileURLWithPath: lex))
            roots.append(Root(lexical: URL(fileURLWithPath: lex).standardized.path, resolved: res, strict: strict))
        }

        func matches(_ p: String, _ r: Root, using root: String) -> Bool {
            r.strict ? (Self.isInside(p, root) && p != root) : Self.isInside(p, root)
        }

        var lexicallyInRoot = false
        for r in roots {
            // A root that lives in home must not resolve outside home.
            if Self.isInside(r.lexical, homeLexical) || Self.isInside(r.lexical, homeResolved) {
                if !Self.isInside(r.resolved, homeResolved) { continue }
            }
            if matches(lexical, r, using: r.lexical) || matches(lexical, r, using: r.resolved) { lexicallyInRoot = true }
            if matches(resolved, r, using: r.resolved) { return }
        }
        if lexicallyInRoot { throw SafetyError.symlinkEscape(raw) }
        throw SafetyError.outsideAllowedRoots(raw)
    }
}

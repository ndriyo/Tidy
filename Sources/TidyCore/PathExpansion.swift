import Foundation

/// Expands "~" and single-component "*" globs into existing file URLs. Read-only.
public enum PathExpansion {
    public static func expand(_ pattern: String, home: URL) -> [URL] {
        var p = pattern
        if p == "~" { p = home.path }
        else if p.hasPrefix("~/") { p = home.path + "/" + p.dropFirst(2) }
        guard p.hasPrefix("/") else { return [] }
        let comps = p.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        var current: [String] = ["/"]
        for comp in comps {
            var next: [String] = []
            if comp.contains("*") || comp.contains("?") || comp.contains("[") {
                for base in current {
                    guard let names = try? FileManager.default.contentsOfDirectory(atPath: base) else { continue }
                    for n in names.sorted() where fnmatch(comp, n, FNM_PERIOD) == 0 {
                        next.append(join(base, n))
                    }
                }
            } else {
                next = current.map { join($0, comp) }
            }
            current = next
            if current.isEmpty { return [] }
        }
        var out: [URL] = []
        for path in current {
            var st = stat()
            if lstat(path, &st) == 0 { out.append(URL(fileURLWithPath: path)) }
        }
        return out
    }

    private static func join(_ base: String, _ name: String) -> String {
        base == "/" ? "/" + name : base + "/" + name
    }
}

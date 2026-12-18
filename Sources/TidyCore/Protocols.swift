import Foundation

/// Loads and filters the rule catalog. (Agent A)
public protocol RuleProviding: Sendable {
    func loadRules() throws -> [Rule]
}

/// Sizes rules against the file system. Streams results. (Agent B)
public protocol Scanning: Sendable {
    func scan(rules: [Rule], home: URL) -> AsyncStream<ScanItem>
    func diskUsage() -> DiskUsage
}

/// Guards every path/command before it runs. (Agent C)
public protocol SafetyChecking: Sendable {
    /// Throws if the path is outside the rule's allowed roots, a symlink escape, or on the deny list.
    func validate(_ url: URL, for rule: Rule, home: URL) throws
}

/// Executes cleanup for the chosen items. dryRun must change nothing. (Agent C)
public protocol Cleaning: Sendable {
    func clean(_ items: [ScanItem], dryRun: Bool, home: URL) async -> [ItemOutcome]
}

/// Finds cleanup candidates that aren't a fixed path: large files, node_modules folders, etc.
/// Yields ScanItems carrying synthetic Rules (action .trash, risk .checkFirst, paths = the exact files). (Agent D)
public protocol Discovering: Sendable {
    func discover(home: URL) -> AsyncStream<ScanItem>
}

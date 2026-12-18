import Foundation

/// How risky removing an item is. Drives preselection and UI badge.
public enum Risk: String, Codable, Sendable, CaseIterable {
    case safe        // rebuilds automatically; preselected
    case checkFirst  // user's own files; never preselected
    case careful     // may lose data; hidden under "Advanced"
}

/// Plain-language grouping shown on the Review screen.
public enum Category: String, Codable, Sendable, CaseIterable {
    case caches, logs, trash, downloads, largeFiles, apps, developer, mail, backups
}

/// What the cleaner does for a rule.
public enum ActionKind: Codable, Sendable, Equatable {
    case trash                       // move matched paths to Trash
    case delete                      // permanently delete matched paths (caches only)
    case command(String, [String])   // run a tool, e.g. ("npm", ["cache","clean","--force"])
    case emptyTrash
}

/// One entry of the data-driven rule catalog (Rules/*.json).
public struct Rule: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var title: String
    public var category: Category
    public var risk: Risk
    public var paths: [String]          // may contain ~ ; globs allowed (*)
    public var detectCommand: String?   // rule only shown if `which <cmd>` succeeds
    public var action: ActionKind
    public var summary: String          // one line, plain language
    public var impact: String           // what happens if removed
    public var regenerates: Bool
    public var requiresQuit: String?    // bundle id that must not be running

    public init(id: String, title: String, category: Category, risk: Risk, paths: [String],
                detectCommand: String? = nil, action: ActionKind, summary: String,
                impact: String, regenerates: Bool, requiresQuit: String? = nil) {
        self.id = id; self.title = title; self.category = category; self.risk = risk
        self.paths = paths; self.detectCommand = detectCommand; self.action = action
        self.summary = summary; self.impact = impact; self.regenerates = regenerates
        self.requiresQuit = requiresQuit
    }
}

/// A scanned, sized instance of a rule.
public struct ScanItem: Sendable, Identifiable, Equatable {
    public var id: String { rule.id }
    public var rule: Rule
    public var bytes: Int64
    public var resolvedPaths: [URL]
    public init(rule: Rule, bytes: Int64, resolvedPaths: [URL]) {
        self.rule = rule; self.bytes = bytes; self.resolvedPaths = resolvedPaths
    }
}

/// A file moved to the Trash, remembered so the user can put it back (Undo).
public struct TrashedFile: Sendable, Equatable, Codable {
    public var original: URL
    public var trashed: URL
    public init(original: URL, trashed: URL) { self.original = original; self.trashed = trashed }
}

public struct ItemOutcome: Sendable, Equatable {
    public var ruleID: String
    public var success: Bool
    public var bytesFreed: Int64
    public var message: String?
    public var trashed: [TrashedFile]
    public init(ruleID: String, success: Bool, bytesFreed: Int64, message: String? = nil,
                trashed: [TrashedFile] = []) {
        self.ruleID = ruleID; self.success = success; self.bytesFreed = bytesFreed
        self.message = message; self.trashed = trashed
    }
}

public struct DiskUsage: Sendable, Equatable {
    public var total: Int64
    public var used: Int64
    public var free: Int64 { total - used }
    public init(total: Int64, used: Int64) { self.total = total; self.used = used }
}

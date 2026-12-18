import Foundation

public struct HistoryItem: Codable, Sendable, Equatable {
    public var title: String
    public var bytes: Int64
    public var success: Bool
    public init(title: String, bytes: Int64, success: Bool) {
        self.title = title; self.bytes = bytes; self.success = success
    }
}

public struct HistoryRun: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var bytesFreed: Int64
    public var items: [HistoryItem]
    public var trashed: [TrashedFile]
    public var isDryRun: Bool
    public var restored: Bool
    public init(id: UUID = UUID(), date: Date = Date(), bytesFreed: Int64, items: [HistoryItem],
                trashed: [TrashedFile] = [], isDryRun: Bool = false, restored: Bool = false) {
        self.id = id; self.date = date; self.bytesFreed = bytesFreed; self.items = items
        self.trashed = trashed; self.isDryRun = isDryRun; self.restored = restored
    }
    /// Can this run still be undone?
    public var canUndo: Bool { !isDryRun && !restored && !trashed.isEmpty }
}

/// Persists past cleanups as JSON. Keeps the newest 50.
public struct HistoryStore: Sendable {
    public static let maxRuns = 50
    let fileURL: URL

    public static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Tidy", isDirectory: true)
    }

    public init(directory: URL = HistoryStore.defaultDirectory) {
        fileURL = directory.appendingPathComponent("history.json")
    }

    /// Newest first.
    public func load() -> [HistoryRun] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode([HistoryRun].self, from: data)) ?? []
    }

    @discardableResult
    public func append(_ run: HistoryRun) -> [HistoryRun] {
        var runs = load()
        runs.insert(run, at: 0)
        if runs.count > Self.maxRuns { runs = Array(runs.prefix(Self.maxRuns)) }
        save(runs)
        return runs
    }

    @discardableResult
    public func markRestored(_ id: UUID) -> [HistoryRun] {
        var runs = load()
        if let i = runs.firstIndex(where: { $0.id == id }) { runs[i].restored = true; save(runs) }
        return runs
    }

    private func save(_ runs: [HistoryRun]) {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? enc.encode(runs) { try? data.write(to: fileURL, options: .atomic) }
    }
}

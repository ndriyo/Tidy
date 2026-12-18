import Foundation

public struct HistoryItem: Codable, Sendable, Equatable {
    public var title: String
    public var bytes: Int64
    public var success: Bool
    public init(title: String, bytes: Int64, success: Bool) {
        self.title = title
        self.bytes = bytes
        self.success = success
    }
}

public struct HistoryRun: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var bytesFreed: Int64
    public var items: [HistoryItem]
    public var isDryRun: Bool
    public init(
        id: UUID = UUID(), date: Date = Date(), bytesFreed: Int64, items: [HistoryItem],
        isDryRun: Bool = false
    ) {
        self.id = id
        self.date = date
        self.bytesFreed = bytesFreed
        self.items = items
        self.isDryRun = isDryRun
    }

    private enum CodingKeys: String, CodingKey { case id, date, bytesFreed, items, isDryRun }

    /// Tolerant decoder: older history files may carry removed keys (trashed, restored), which are ignored.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        bytesFreed = try c.decode(Int64.self, forKey: .bytesFreed)
        items = try c.decodeIfPresent([HistoryItem].self, forKey: .items) ?? []
        isDryRun = try c.decodeIfPresent(Bool.self, forKey: .isDryRun) ?? false
    }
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
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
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

    private func save(_ runs: [HistoryRun]) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? enc.encode(runs) { try? data.write(to: fileURL, options: .atomic) }
    }
}

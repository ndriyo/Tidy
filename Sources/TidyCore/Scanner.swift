import Foundation

/// Read-only scanner. Sizes are allocated bytes on disk (st_blocks * 512),
/// symlinks are not followed, hard-linked inodes counted once.
public struct Scanner: Scanning {
    public let maxConcurrency: Int

    public init(maxConcurrency: Int = 5) {
        self.maxConcurrency = max(1, maxConcurrency)
    }

    public func scan(rules: [Rule], home: URL) -> AsyncStream<ScanItem> {
        let limit = maxConcurrency
        return AsyncStream { continuation in
            let task = Task {
                await withTaskGroup(of: ScanItem?.self) { group in
                    var iterator = rules.makeIterator()
                    var running = 0
                    func addNext(_ group: inout TaskGroup<ScanItem?>) -> Bool {
                        guard let rule = iterator.next() else { return false }
                        group.addTask { Scanner.scanRule(rule, home: home) }
                        return true
                    }
                    while running < limit, addNext(&group) { running += 1 }
                    while let result = await group.next() {
                        if let item = result { continuation.yield(item) }
                        if Task.isCancelled {
                            group.cancelAll()
                            break
                        }
                        if addNext(&group) {} else { running -= 1 }
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func diskUsage() -> DiskUsage {
        let url = URL(fileURLWithPath: "/")
        let v = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        let total = Int64(v?.volumeTotalCapacity ?? 0)
        let avail = v?.volumeAvailableCapacityForImportantUsage ?? 0
        return DiskUsage(total: total, used: max(0, total - avail))
    }

    // MARK: - Internals

    static func scanRule(_ rule: Rule, home: URL) -> ScanItem? {
        if Task.isCancelled { return nil }
        var paths: [URL] = []
        if case .emptyTrash = rule.action {
            paths = PathExpansion.expand("~/.Trash", home: home)
        } else {
            var seen = Set<String>()
            for p in rule.paths {
                for u in PathExpansion.expand(p, home: home) where seen.insert(u.path).inserted {
                    paths.append(u)
                }
            }
        }
        guard !paths.isEmpty else { return nil }
        let bytes = allocatedSize(of: paths)
        guard bytes > 0 else { return nil }
        return ScanItem(rule: rule, bytes: bytes, resolvedPaths: paths)
    }

    private struct Inode: Hashable {
        var dev: Int32
        var ino: UInt64
    }

    /// Total allocated bytes under the given roots, using fts(3) (no symlink following).
    static func allocatedSize(of roots: [URL]) -> Int64 {
        var total: Int64 = 0
        var seenLinks = Set<Inode>()
        for root in roots {
            let cpath = strdup(root.path)
            defer { free(cpath) }
            var argv: [UnsafeMutablePointer<CChar>?] = [cpath, nil]
            guard let fts = fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | ftsCrossDevices, nil) else { continue }
            defer { fts_close(fts) }
            while let ent = fts_read(fts) {
                if Task.isCancelled { return total }
                switch Int32(ent.pointee.fts_info) {
                case FTS_DP, FTS_DC, FTS_DNR, FTS_ERR, FTS_NS, FTS_DOT, FTS_NSOK:
                    // FTS_D (pre-order) is counted; post-order and errors are not.
                    continue
                default: break
                }
                guard let st = ent.pointee.fts_statp?.pointee else { continue }
                if st.st_nlink > 1 && (st.st_mode & S_IFMT) != S_IFDIR {
                    if !seenLinks.insert(Inode(dev: st.st_dev, ino: UInt64(st.st_ino))).inserted { continue }
                }
                total += Int64(st.st_blocks) * 512
            }
        }
        return total
    }
}

private let ftsCrossDevices: Int32 = 0

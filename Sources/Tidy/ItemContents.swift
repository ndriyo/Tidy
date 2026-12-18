import AppKit
import Foundation

/// One file or folder found inside a scanned item.
struct ContentEntry: Identifiable, Sendable, Equatable {
    var id: URL { url }
    let url: URL
    let bytes: Int64
    let isDirectory: Bool
    var name: String { url.lastPathComponent }
}

/// Reads (never writes) the biggest children inside an item's paths.
enum ItemContents {
    /// Returns up to `limit` entries sorted by allocated size, largest first.
    /// If a path is a file it is listed itself; if a directory, its children are listed.
    static func load(paths: [URL], limit: Int = 50) async -> [ContentEntry] {
        await Task.detached(priority: .userInitiated) {
            var entries: [ContentEntry] = []
            let fm = FileManager.default
            for root in paths {
                if Task.isCancelled { break }
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: root.path, isDirectory: &isDir) else { continue }
                if !isDir.boolValue {
                    entries.append(ContentEntry(url: root, bytes: allocatedSize(root), isDirectory: false))
                    continue
                }
                let kids =
                    (try? fm.contentsOfDirectory(
                        at: root, includingPropertiesForKeys: nil,
                        options: [])) ?? []
                for kid in kids {
                    if Task.isCancelled { break }
                    var d: ObjCBool = false
                    fm.fileExists(atPath: kid.path, isDirectory: &d)
                    entries.append(
                        ContentEntry(
                            url: kid, bytes: size(of: kid, isDirectory: d.boolValue),
                            isDirectory: d.boolValue))
                }
            }
            entries.sort { $0.bytes > $1.bytes }
            return Array(entries.prefix(limit))
        }.value
    }

    private static func allocatedSize(_ url: URL) -> Int64 {
        let v = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey])
        return Int64(v?.totalFileAllocatedSize ?? v?.fileAllocatedSize ?? 0)
    }

    private static func size(of url: URL, isDirectory: Bool) -> Int64 {
        guard isDirectory else { return allocatedSize(url) }
        var total: Int64 = 0
        guard
            let en = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey],
                options: [], errorHandler: { _, _ in true })
        else { return 0 }
        for case let f as URL in en {
            if Task.isCancelled { break }
            let v = try? f.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey])
            if v?.isRegularFile == true {
                total += Int64(v?.totalFileAllocatedSize ?? v?.fileAllocatedSize ?? 0)
            }
        }
        return total
    }
}

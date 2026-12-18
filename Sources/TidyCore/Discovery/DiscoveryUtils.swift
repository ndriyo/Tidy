import Foundation

/// Shared helpers for discoverers. Everything here is read-only.
enum DiscoveryUtils {
    /// Stable (cross-launch) 64-bit FNV-1a hash of a path, as 16 hex digits.
    static func pathHash(_ path: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in path.utf8 {
            h ^= UInt64(b)
            h = h &* 0x100_0000_01b3
        }
        let s = String(h, radix: 16)
        return String(repeating: "0", count: 16 - s.count) + s
    }

    static func days(from date: Date, to now: Date) -> Int {
        max(0, Int(now.timeIntervalSince(date) / 86_400))
    }

    static func daysPhrase(_ days: Int) -> String {
        switch days {
        case 0: return "today"
        case 1: return "1 day ago"
        default: return "\(days) days ago"
        }
    }

    static func byteString(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// True if the real path of `url` is inside (or equal to) any of the given folders.
    static func isUnder(_ path: String, _ folders: [String]) -> Bool {
        folders.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
}

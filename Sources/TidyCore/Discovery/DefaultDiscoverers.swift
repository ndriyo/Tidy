import Foundation

public enum DefaultDiscoverers {
    public static func all() -> [any Discovering] {
        [LargeFileDiscoverer(), NodeModulesDiscoverer()]
    }
}

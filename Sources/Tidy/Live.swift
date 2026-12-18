import Foundation
import TidyCore

enum Live {
    /// Real engine: bundled rule catalog, fts-based scanner, safety-guarded cleaner,
    /// plus discovery of large files and node_modules folders.
    @MainActor
    static func makeModel(home: URL) -> AppModel {
        AppModel(
            rules: RuleLoader(), scanner: Scanner(), cleaner: Cleaner(), home: home,
            discoverers: DefaultDiscoverers.all())
    }
}

import SwiftUI
import Observation
import TidyCore

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable { case home, scanning, review, cleaning, done }

    let rules: any RuleProviding
    let scanner: any Scanning
    let cleaner: any Cleaning
    let discoverers: [any Discovering]
    let home: URL

    var phase: Phase = .home
    var items: [ScanItem] = []
    var selection: Set<String> = []
    var disk: DiskUsage
    var rulesTotal = 0
    var errorMessage: String?
    var outcomes: [ItemOutcome] = []
    var freedBytes: Int64 = 0
    var lastRunWasDry = false
    var lastTrashed: [TrashedFile] = []
    var showFullDiskCard: Bool
    // Undo / history
    var historyStore = HistoryStore()
    /// Test/mock hook replacing the real Restorer.
    var restoreHandler: (@Sendable ([TrashedFile]) -> RestoreResult)?
    var freeBefore: Int64 = 0
    var lastRunID: UUID?
    var isUndoing = false
    var showHistory = false
    var undoResult: RestoreResult?
    var restoredRuleIDs: Set<String> = []
    var history: [HistoryRun] { historyStore.load() }
    var dryRunDefault: Bool {
        didSet { UserDefaults.standard.set(dryRunDefault, forKey: "dryRunDefault") }
    }

    private var scanTask: Task<Void, Never>?

    init(rules: any RuleProviding, scanner: any Scanning, cleaner: any Cleaning, home: URL,
         discoverers: [any Discovering] = []) {
        self.rules = rules; self.scanner = scanner; self.cleaner = cleaner; self.home = home
        self.discoverers = discoverers
        self.disk = scanner.diskUsage()
        self.dryRunDefault = UserDefaults.standard.bool(forKey: "dryRunDefault")
        self.showFullDiskCard = !UserDefaults.standard.bool(forKey: "fullDiskCardDismissed")
    }

    // MARK: Derived
    var scannedCount: Int { items.count }
    var progress: Double { rulesTotal == 0 ? 0 : min(1, Double(scanProgressCount) / Double(rulesTotal)) }
    private(set) var scanProgressCount = 0
    var foundTotal: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var selectedItems: [ScanItem] { items.filter { selection.contains($0.id) } }
    var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.bytes } }
    var regularItems: [ScanItem] { items.filter { $0.rule.risk != .careful } }
    var carefulItems: [ScanItem] { items.filter { $0.rule.risk == .careful } }

    func items(in category: TidyCore.Category) -> [ScanItem] {
        regularItems.filter { $0.rule.category == category }
    }
    func bytes(in category: TidyCore.Category) -> Int64 { items(in: category).reduce(0) { $0 + $1.bytes } }

    func refreshDisk() { disk = scanner.diskUsage() }

    func dismissFullDiskCard() {
        showFullDiskCard = false
        UserDefaults.standard.set(true, forKey: "fullDiskCardDismissed")
    }

    // MARK: Selection
    func toggle(_ item: ScanItem) {
        if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
    }
    func selectRecommended() { selection = Set(items.filter { $0.rule.risk == .safe }.map(\.id)) }
    func selectNone() { selection = [] }

    // MARK: Scan
    func startScan() {
        scanTask?.cancel()
        items = []; selection = []; errorMessage = nil; scanProgressCount = 0
        phase = .scanning
        refreshDisk()
        scanTask = Task { await runScan() }
    }

    func cancelScan() {
        scanTask?.cancel()
        phase = items.isEmpty ? .home : .review
    }

    private func runScan() async {
        let loaded: [Rule]
        do { loaded = try rules.loadRules() } catch {
            errorMessage = String(localized: "Tidy couldn't load its list of things to look for.")
            phase = .home
            return
        }
        rulesTotal = loaded.count
        let stream = scanner.scan(rules: loaded, home: home)
        for await item in stream {
            if Task.isCancelled { return }
            scanProgressCount += 1
            guard item.bytes > 0 else { continue }
            items.append(item)
            items.sort { $0.bytes > $1.bytes }
        }
        for d in discoverers {
            for await item in d.discover(home: home) {
                if Task.isCancelled { return }
                guard item.bytes > 0 else { continue }
                items.append(item)
                items.sort { $0.bytes > $1.bytes }
            }
        }
        if Task.isCancelled { return }
        scanProgressCount = rulesTotal
        selectRecommended()
        phase = .review
    }

    // MARK: Clean
    func clean(dryRun: Bool) {
        let chosen = selectedItems
        guard !chosen.isEmpty else { return }
        phase = .cleaning
        lastRunWasDry = dryRun
        undoResult = nil; restoredRuleIDs = []; lastRunID = nil
        Task {
            let before = scanner.diskUsage().free
            freeBefore = before
            let result = await cleaner.clean(chosen, dryRun: dryRun, home: home)
            outcomes = result
            lastTrashed = result.flatMap(\.trashed)
            let reported = result.filter(\.success).reduce(Int64(0)) { $0 + $1.bytesFreed }
            refreshDisk()
            let delta = disk.free - before
            // Prefer what the disk really gained; fall back to what the cleaner reports.
            freedBytes = dryRun ? 0 : (delta > 0 ? delta : reported)
            recordHistory(dryRun: dryRun, chosen: chosen)
            phase = .done
        }
    }

    private func recordHistory(dryRun: Bool, chosen: [ScanItem]) {
        let items = outcomes.map { HistoryItem(title: title(for: $0.ruleID), bytes: $0.bytesFreed, success: $0.success) }
        let run = HistoryRun(bytesFreed: freedBytes, items: items, trashed: lastTrashed, isDryRun: dryRun)
        lastRunID = run.id
        if !dryRun { historyStore.append(run) }
    }

    /// Puts back everything the last cleanup moved to the Trash.
    func undoLastRun() { undo(files: lastTrashed, runID: lastRunID) }

    /// Undo a past run from History.
    func undo(run: HistoryRun) -> RestoreResult {
        let r = (restoreHandler ?? { Restorer(home: self.home).restore($0) })(run.trashed)
        if r.isComplete { historyStore.markRestored(run.id) }
        refreshDisk()
        return r
    }

    private func undo(files: [TrashedFile], runID: UUID?) {
        guard !files.isEmpty, !isUndoing else { return }
        isUndoing = true
        let handler = restoreHandler ?? { [home] in Restorer(home: home).restore($0) }
        Task {
            let r = await Task.detached { handler(files) }.value
            undoResult = r
            let done = Set(r.restored.map(\.trashed))
            for o in outcomes where !o.trashed.isEmpty && o.trashed.allSatisfy({ done.contains($0.trashed) }) {
                restoredRuleIDs.insert(o.ruleID)
                freedBytes = max(0, freedBytes - o.bytesFreed)
            }
            lastTrashed = r.failed.map(\.file)
            if r.isComplete, let id = runID { historyStore.markRestored(id) }
            refreshDisk()
            isUndoing = false
        }
    }

    func title(for id: String) -> String {
        items.first { $0.id == id }?.rule.title ?? id
    }

    func reset() {
        items = []; selection = []; outcomes = []; freedBytes = 0
        refreshDisk()
        phase = .home
    }
}

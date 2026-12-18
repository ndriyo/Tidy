import SwiftUI
import TidyCore

enum LastScan {
    static var store: UserDefaults { LaunchOptions.mock ? (UserDefaults(suiteName: "org.tidy.Tidy.mock") ?? .standard) : .standard }
    static let dateKey = "lastScanDate", foundKey = "lastScanFound", freedKey = "lastScanFreed"
    static func recordScan(found: Int64) {
        let d = store
        d.set(Date().timeIntervalSince1970, forKey: dateKey)
        d.set(found, forKey: foundKey)
        d.set(0, forKey: freedKey)
    }
    static func recordFreed(_ bytes: Int64) { store.set(bytes, forKey: freedKey) }
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(LastScan.dateKey, store: LastScan.store) private var lastDate: Double = 0
    @AppStorage(LastScan.foundKey, store: LastScan.store) private var lastFound: Double = 0
    @AppStorage(LastScan.freedKey, store: LastScan.store) private var lastFreed: Double = 0
    @Local private var glow = false

    private var fraction: Double { model.disk.total == 0 ? 0 : Double(model.disk.used) / Double(model.disk.total) }
    private var low: Bool { fraction > 0.9 }

    private var headline: String {
        if low { return String(localized: "Running low: only \(Fmt.bytes(model.disk.free)) free") }
        if fraction > 0.75 { return String(localized: "Getting full: \(Fmt.bytes(model.disk.free)) free") }
        return String(localized: "Your Mac has \(Fmt.bytes(model.disk.free)) free")
    }
    private var subline: String {
        if low { return String(localized: "A quick tidy-up can give your Mac room to breathe.") }
        if fraction > 0.75 { return String(localized: "Let's find some things you no longer need.") }
        return String(localized: "Want to see what could be cleaned up? Scanning changes nothing.")
    }

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            Spacer(minLength: 0)
            hero
            trustRow
            lastScanLine
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.xl)
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { model.refreshDisk() }
    }

    private var hero: some View {
        HStack(spacing: 36) {
            StorageRing(disk: model.disk).frame(width: 230, height: 230)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Storage"))
                .accessibilityValue(String(localized: "\(Fmt.bytes(model.disk.free)) free of \(Fmt.bytes(model.disk.total))"))
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text(headline).font(Theme.Font.hero).foregroundStyle(low ? Theme.danger : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subline).font(.title3).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Theme.Space.l) {
                    stat(String(localized: "Used"), Fmt.bytes(model.disk.used))
                    stat(String(localized: "Free"), Fmt.bytes(model.disk.free))
                    stat(String(localized: "Total"), Fmt.bytes(model.disk.total))
                }
                if let err = model.errorMessage { Text(err).foregroundStyle(Theme.danger) }
                Button {
                    model.startScan()
                } label: {
                    Label("Scan my Mac", systemImage: "magnifyingglass")
                }
                .buttonStyle(.tidyPrimary)
                .keyboardShortcut(.defaultAction)
                .background(Capsule().fill(Theme.accent.opacity(glow ? 0.0 : 0.35)).scaleEffect(glow ? 1.25 : 1).blur(radius: 6))
                .padding(.top, Theme.Space.xs)
                .accessibilityLabel(String(localized: "Scan my Mac"))
                .accessibilityIdentifier("scanButton")
                .accessibilityHint(String(localized: "Looks for files you can safely remove. Nothing is deleted yet."))
            }
            Spacer(minLength: 0)
        }
        .tidyCard(padding: 32)
        .onAppear { withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: false)) { glow = true } }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
            Text(value).font(.system(.headline, design: .rounded))
        }
    }

    private var trustRow: some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            trust("wifi.slash", String(localized: "Works offline"), String(localized: "Nothing ever leaves your Mac."))
            trust(
                "eye", String(localized: "Clear about it"),
                String(localized: "Each item says if it goes to the Trash or is removed for good."))
            trust("checklist", String(localized: "You choose"), String(localized: "Nothing goes unless you tick it."))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func trust(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
                .frame(width: 40, height: 40)
                .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.headline, design: .rounded))
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .tidyCard()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var lastScanLine: some View {
        VStack(spacing: Theme.Space.xs) {
            if lastDate > 0 {
                let when = Date(timeIntervalSince1970: lastDate).formatted(.relative(presentation: .named))
                let found = Fmt.bytes(Int64(lastFound))
                let freed = Fmt.bytes(Int64(lastFreed))
                Label(
                    lastFreed > 0
                        ? String(localized: "Last scan: \(found) found, \(freed) freed, \(when)")
                        : String(localized: "Last scan: \(found) found, \(when)"), systemImage: "clock")
            } else {
                Label("You haven't scanned yet. Your first scan takes about a minute.", systemImage: "clock")
            }
            Text("Some space is managed by macOS itself (system files, purgeable storage), so it won't appear here.")
        }
        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
    }
}

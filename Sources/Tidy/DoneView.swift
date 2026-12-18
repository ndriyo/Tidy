import AppKit
import SwiftUI
import TidyCore

private enum DoneStyle {
    static let card = Color(nsColor: .controlBackgroundColor)
    static let radius: CGFloat = 14
}

/// Number that counts up smoothly when its value changes.
private struct CountingBytes: View, @preconcurrency Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    var body: some View {
        Text(Fmt.bytes(Int64(value))).monospacedDigit()
    }
}

struct DoneView: View {
    @Environment(AppModel.self) private var model
    @Local private var shown: Double = 0
    @Local private var appeared = false

    private var dry: Bool { model.lastRunWasDry }
    private var okCount: Int { model.outcomes.filter(\.success).count }
    private var failed: [ItemOutcome] { model.outcomes.filter { !$0.success } }
    private func rule(for o: ItemOutcome) -> Rule? { model.items.first { $0.id == o.ruleID }?.rule }
    /// Bytes moved to the Trash (not permanently removed) in a real run.
    private var trashedBytes: Int64 {
        model.outcomes.filter(\.success).reduce(0) { sum, o in
            guard let r = rule(for: o), !r.action.isPermanent else { return sum }
            return sum + o.bytesFreed
        }
    }
    private var skippedBytes: Int64 {
        failed.reduce(Int64(0)) { sum, o in sum + (model.items.first { $0.id == o.ruleID }?.bytes ?? 0) }
    }
    private var mustQuitNames: [String] {
        var names: [String] = []
        for o in failed {
            guard let id = rule(for: o)?.requiresQuit, (o.message ?? "").lowercased().contains("quit") else { continue }
            let n = Fmt.appName(id)
            if !names.contains(n) { names.append(n) }
        }
        return names
    }
    private var skippedNote: String {
        let y = Fmt.bytes(skippedBytes)
        let names = mustQuitNames
        if names.isEmpty { return String(localized: "\(y) skipped") }
        let list = ListFormatter.localizedString(byJoining: names)
        return names.count == 1
            ? String(localized: "\(y) skipped: \(list) needs to be closed")
            : String(localized: "\(y) skipped: \(list) need to be closed")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                hero
                if dry { previewBanner } else if trashedBytes > 0 { trashNote }
                if !dry { beforeAfter }
                results
            }
            .padding(28).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actions.padding(.vertical, 12).frame(maxWidth: .infinity).background(.bar)
        }
        .sheet(isPresented: Binding(get: { model.showHistory }, set: { model.showHistory = $0 })) {
            HistoryView().environment(model)
        }
        .onAppear {
            guard !appeared else { return }
            appeared = true
            let target = Double(dry ? previewTotal : model.freedBytes)
            withAnimation(.easeOut(duration: 1.1)) { shown = target }
        }
        .onChange(of: model.freedBytes) { _, new in
            if !dry { withAnimation(.easeOut(duration: 0.6)) { shown = Double(new) } }
        }
    }

    private var previewTotal: Int64 {
        model.outcomes.filter(\.success).reduce(0) { $0 + $1.bytesFreed }
    }

    // MARK: Hero
    private var hero: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(Theme.accent.opacity(0.14)).frame(width: 76, height: 76)
                Image(systemName: dry ? "eye.fill" : (failed.isEmpty ? "checkmark" : "checkmark.circle"))
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .accessibilityHidden(true)
            Text(dry ? "Tidy would free" : "All tidy")
                .font(.title3).foregroundStyle(.secondary)
            CountingBytes(value: shown)
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .accessibilityLabel(
                    dry
                        ? Text("Would free \(Fmt.bytes(previewTotal))\(failed.isEmpty ? "" : ", " + skippedNote)")
                        : Text("Freed \(Fmt.bytes(model.freedBytes))"))
            if dry {
                if !failed.isEmpty {
                    Text("(\(skippedNote))").foregroundStyle(.secondary).multilineTextAlignment(.center)
                } else {
                    Text("Nothing was changed on your Mac.").foregroundStyle(.secondary)
                }
            } else if failed.isEmpty {
                Text("\(okCount) \(okCount == 1 ? "item" : "items") cleaned").foregroundStyle(.secondary)
            } else {
                Text("\(okCount) cleaned, \(failed.count) need\(failed.count == 1 ? "s" : "") your attention")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }

    private var previewBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill").foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Preview only, nothing was changed.").fontWeight(.semibold)
                Text("Happy with the list? Choose 'Clean for real'.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14).background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: DoneStyle.radius))
        .accessibilityElement(children: .combine)
    }

    private var trashNote: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash.circle.fill").font(.title).foregroundStyle(.secondary)
            Text("Moved to the Trash: \(Fmt.bytes(trashedBytes)). You can put these back from the Trash in Finder.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button("Open Trash") { openTrash() }
                .buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(Theme.accent)
        }
        .padding(14)
        .background(DoneStyle.card, in: RoundedRectangle(cornerRadius: DoneStyle.radius))
        .overlay(RoundedRectangle(cornerRadius: DoneStyle.radius).strokeBorder(Color.primary.opacity(0.06)))
    }

    private func openTrash() { NSWorkspace.shared.open(model.home.appendingPathComponent(".Trash")) }

    // MARK: Before / after
    private var beforeAfter: some View {
        let before = model.freeBefore
        let after = before + model.freedBytes
        return HStack(spacing: 0) {
            stat("Free before", Fmt.bytes(before), .secondary)
            Image(systemName: "arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
            stat("Free now", Fmt.bytes(after), Theme.accent)
        }
        .padding(.vertical, 14)
        .background(DoneStyle.card, in: RoundedRectangle(cornerRadius: DoneStyle.radius))
        .accessibilityElement(children: .combine)
    }

    private func stat(_ label: LocalizedStringKey, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).foregroundStyle(color).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Results
    @ViewBuilder private var results: some View {
        let ok = model.outcomes.filter(\.success)
        if !ok.isEmpty {
            section(dry ? "What would be cleaned" : "What was cleaned") {
                ForEach(ok, id: \.ruleID) { o in ResultRow(model: model, outcome: o, dry: dry) }
            }
        }
        if !failed.isEmpty {
            section("Needs your attention") {
                ForEach(failed, id: \.ruleID) { o in ResultRow(model: model, outcome: o, dry: dry) }
            }
        }
    }

    private func section<C: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            VStack(spacing: 0) { content() }
                .background(DoneStyle.card)
                .clipShape(RoundedRectangle(cornerRadius: DoneStyle.radius))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Actions
    private var actions: some View {
        VStack(spacing: 10) {
            if dry {
                Button {
                    model.backToReview()
                } label: {
                    Text("Clean for real").fontWeight(.semibold).foregroundStyle(.white)
                        .frame(width: 240).padding(.vertical, 8)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            } else {
                Button {
                    model.reset()
                } label: {
                    Text("Done").fontWeight(.semibold).foregroundStyle(.white)
                        .frame(width: 240).padding(.vertical, 8)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
            HStack(spacing: 18) {
                if dry { Button("Done") { model.reset() } }
                Button("Scan again") { model.startScan() }
                Button("Open Trash") { openTrash() }
                if !dry { Button("History") { model.showHistory = true } }
            }
            .buttonStyle(.plain).foregroundStyle(Theme.accent)
        }
    }
}

// MARK: Row
private struct ResultRow: View {
    let model: AppModel
    let outcome: ItemOutcome
    let dry: Bool

    private var rule: Rule? { model.items.first { $0.id == outcome.ruleID }?.rule }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: outcome.success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title3).foregroundStyle(outcome.success ? Theme.accent : .orange).frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.title(for: outcome.ruleID)).fontWeight(.medium)
                if !outcome.success {
                    Text(ResultText.problem(outcome: outcome, rule: rule)).font(.callout)
                    Text(ResultText.advice(outcome: outcome, rule: rule)).font(.callout).foregroundStyle(.secondary)
                } else if !dry, let r = rule {
                    Text(r.action.isPermanent ? "Removed for good" : "Moved to the Trash")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if outcome.success {
                Text(Fmt.bytes(outcome.bytesFreed)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .overlay(alignment: .bottom) { Divider().padding(.leading, 50) }
        .accessibilityElement(children: .combine)
    }
}

/// Turns technical failure messages into plain language and a next step.
enum ResultText {
    static func appName(_ bundleID: String?) -> String {
        guard let id = bundleID else { return String(localized: "the app") }
        return Fmt.appName(id)
    }

    static func problem(outcome: ItemOutcome, rule: Rule?) -> String {
        let m = (outcome.message ?? "").lowercased()
        if m.contains("quit") || m.contains("is open") {
            return String(localized: "\(appName(rule?.requiresQuit)) is still open, so Tidy left these files alone.")
        }
        if m.contains("protected") || m.contains("outside") || m.contains("symbolic") || m.contains("path contains") {
            return String(localized: "Tidy skipped this to keep your files safe.")
        }
        if m.contains("permission") || m.contains("not permitted") || m.contains("couldn't be removed") {
            return String(localized: "macOS didn't allow Tidy to remove this.")
        }
        if m.contains("not allowed") || m.contains("exited") || m.contains("timed out") {
            return String(localized: "The cleanup tool didn't finish.")
        }
        return String(localized: "This couldn't be cleaned.")
    }

    static func advice(outcome: ItemOutcome, rule: Rule?) -> String {
        let m = (outcome.message ?? "").lowercased()
        if m.contains("quit") || m.contains("is open") {
            return String(localized: "Quit \(appName(rule?.requiresQuit)) and try again.")
        }
        if m.contains("protected") || m.contains("outside") || m.contains("symbolic") || m.contains("path contains") {
            return String(localized: "Nothing was changed. No action needed.")
        }
        if m.contains("permission") || m.contains("not permitted") || m.contains("couldn't be removed") {
            return String(localized: "Give Tidy Full Disk Access in System Settings > Privacy & Security, then try again.")
        }
        if m.contains("not allowed") || m.contains("exited") || m.contains("timed out") {
            return String(localized: "Try again, or skip this one. Nothing was lost.")
        }
        return String(localized: "Nothing was lost. You can try again.")
    }
}

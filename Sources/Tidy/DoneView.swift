import SwiftUI
import AppKit
import TidyCore

// Temporary local constants until Theme.swift is adopted.
private enum DoneStyle {
    static let accent = Color(red: 0.16, green: 0.62, blue: 0.56)
    static let card = Color(nsColor: .controlBackgroundColor)
    static let radius: CGFloat = 14
}

/// Number that counts up smoothly when its value changes.
private struct CountingBytes: View, @preconcurrency Animatable {
    var value: Double
    var animatableData: Double { get { value } set { value = newValue } }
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
    private var trashedTotal: Int { model.outcomes.flatMap(\.trashed).count }
    private var canShowUndo: Bool { !dry && (trashedTotal > 0) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                hero
                if dry { previewBanner } else if canShowUndo { UndoCard() }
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
                Circle().fill((dry ? Color.blue : DoneStyle.accent).opacity(0.14)).frame(width: 76, height: 76)
                Image(systemName: dry ? "eye.fill" : (failed.isEmpty ? "checkmark" : "checkmark.circle"))
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(dry ? Color.blue : DoneStyle.accent)
            }
            .accessibilityHidden(true)
            Text(dry ? "Here's what Tidy would free" : "All tidy")
                .font(.title3).foregroundStyle(.secondary)
            CountingBytes(value: shown)
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .accessibilityLabel(dry ? Text("Would free \(Fmt.bytes(previewTotal))")
                                        : Text("Freed \(Fmt.bytes(model.freedBytes))"))
            if dry {
                Text("Nothing was changed on your Mac.").foregroundStyle(.secondary)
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
                Text("Preview only, nothing was changed").fontWeight(.semibold)
                Text("Happy with the list? Go back, untick Dry run, and clean for real.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14).background(Color.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: DoneStyle.radius))
        .accessibilityElement(children: .combine)
    }

    // MARK: Before / after
    private var beforeAfter: some View {
        let before = model.freeBefore
        let after = before + model.freedBytes
        return HStack(spacing: 0) {
            stat("Free before", Fmt.bytes(before), .secondary)
            Image(systemName: "arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
            stat("Free now", Fmt.bytes(after), DoneStyle.accent)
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
        if !failed.isEmpty && !dry {
            section("Needs your attention") {
                ForEach(failed, id: \.ruleID) { o in
                    ResultRow(model: model, outcome: o, dry: dry, restored: false)
                }
            }
        }
        let ok = model.outcomes.filter(\.success)
        if !ok.isEmpty {
            section(dry ? "What would be cleaned" : "What was cleaned") {
                ForEach(ok, id: \.ruleID) { o in
                    ResultRow(model: model, outcome: o, dry: dry, restored: model.restoredRuleIDs.contains(o.ruleID))
                }
            }
        }
        if dry && !failed.isEmpty {
            section("Would be skipped") {
                ForEach(failed, id: \.ruleID) { o in
                    ResultRow(model: model, outcome: o, dry: dry, restored: false)
                }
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
            Button { model.reset() } label: {
                Text("Done").fontWeight(.semibold).foregroundStyle(.white)
                    .frame(width: 240).padding(.vertical, 8)
                    .background(DoneStyle.accent, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            HStack(spacing: 18) {
                Button("Scan again") { model.startScan() }
                Button("Open Trash") { NSWorkspace.shared.open(model.home.appendingPathComponent(".Trash")) }
                if !dry {
                    Button("History") { model.showHistory = true }
                }
            }
            .buttonStyle(.link)
        }
    }
}

// MARK: Undo
private struct UndoCard: View {
    @Environment(AppModel.self) private var model

    private var total: Int { model.outcomes.flatMap(\.trashed).count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let r = model.undoResult {
                HStack(spacing: 10) {
                    Image(systemName: r.isComplete ? "arrow.uturn.backward.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.title2).foregroundStyle(r.isComplete ? DoneStyle.accent : Color.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.isComplete ? "Everything is back where it was" : "Some items couldn't be put back")
                            .fontWeight(.semibold)
                        Text(r.restored.isEmpty ? "Nothing was restored."
                             : "\(r.restored.count) \(r.restored.count == 1 ? "item was" : "items were") put back.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                ForEach(Array(r.failed.enumerated()), id: \.offset) { _, f in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(f.file.original.lastPathComponent).font(.callout.weight(.medium))
                        Text(f.reason).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !r.isComplete && !model.lastTrashed.isEmpty {
                    Button("Try again") { model.undoLastRun() }.disabled(model.isUndoing)
                }
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "trash.circle.fill").font(.title).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Changed your mind?").fontWeight(.semibold)
                        Text("\(total) \(total == 1 ? "item was" : "items were") moved to the Trash, so you can put \(total == 1 ? "it" : "them") back.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button {
                        model.undoLastRun()
                    } label: {
                        if model.isUndoing {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Putting back…") }
                        } else {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                    }
                    .buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(Color.orange, in: RoundedRectangle(cornerRadius: 10))
                    .disabled(model.isUndoing)
                }
            }
        }
        .padding(14)
        .background(DoneStyle.card, in: RoundedRectangle(cornerRadius: DoneStyle.radius))
        .overlay(RoundedRectangle(cornerRadius: DoneStyle.radius).strokeBorder(Color.primary.opacity(0.06)))
    }
}

// MARK: Row
private struct ResultRow: View {
    let model: AppModel
    let outcome: ItemOutcome
    let dry: Bool
    let restored: Bool

    private var rule: Rule? { model.items.first { $0.id == outcome.ruleID }?.rule }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.title3).foregroundStyle(tint).frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.title(for: outcome.ruleID)).fontWeight(.medium)
                if restored {
                    Text("Put back where it was").font(.callout).foregroundStyle(.secondary)
                } else if !outcome.success {
                    Text(ResultText.problem(outcome: outcome, rule: rule)).font(.callout)
                    Text(ResultText.advice(outcome: outcome, rule: rule)).font(.callout).foregroundStyle(.secondary)
                } else if !dry, let r = rule {
                    Text(r.action.isPermanent ? "Cleared" : "Moved to the Trash")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if outcome.success && !restored {
                Text(Fmt.bytes(outcome.bytesFreed)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .overlay(alignment: .bottom) { Divider().padding(.leading, 50) }
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        if restored { return "arrow.uturn.backward.circle.fill" }
        return outcome.success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }
    private var tint: Color {
        if restored { return .secondary }
        return outcome.success ? DoneStyle.accent : .orange
    }
}

/// Turns technical failure messages into plain language and a next step.
enum ResultText {
    static func appName(_ bundleID: String?) -> String {
        guard let id = bundleID else { return String(localized: "the app") }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return id.split(separator: ".").last.map(String.init)?.capitalized ?? id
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

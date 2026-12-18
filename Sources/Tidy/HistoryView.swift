import SwiftUI
import TidyCore

/// Past cleanups. Present with `.sheet(isPresented: $model.showHistory) { HistoryView() }`
/// or put it in its own Window.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Local private var runs: [HistoryRun] = []
    @Local private var messages: [UUID: String] = [:]
    @Local private var expanded: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("History").font(.title2.bold())
                Spacer()
                Button("Close") { model.showHistory = false }.keyboardShortcut(.cancelAction)
            }
            .padding(20)
            Divider()
            if runs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 36)).foregroundStyle(.tertiary)
                    Text("No cleanups yet").font(.headline)
                    Text("When you clean your Mac, a summary appears here so you can undo it later.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(40).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(runs) { run in card(run) }
                    }
                    .padding(20)
                }
            }
        }
        .frame(minWidth: 480, minHeight: 420)
        .onAppear { runs = model.history }
    }

    private func card(_ run: HistoryRun) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(run.date.formatted(date: .abbreviated, time: .shortened)).fontWeight(.semibold)
                    Text(run.isDryRun ? "Preview only" : "Freed \(Fmt.bytes(run.bytesFreed))")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if run.restored {
                    Label("Put back", systemImage: "checkmark").font(.callout).foregroundStyle(.secondary)
                } else if run.canUndo {
                    Button("Undo") {
                        let r = model.undo(run: run)
                        messages[run.id] = r.isComplete
                            ? String(localized: "Put back \(r.restored.count) items.")
                            : String(localized: "Some items couldn't be put back: \(r.failed.first?.reason ?? "")")
                        runs = model.history
                    }
                }
            }
            if let m = messages[run.id] { Text(m).font(.callout).foregroundStyle(.secondary) }
            Button(expanded.contains(run.id) ? "Hide details" : "\(run.items.count) items") {
                if expanded.contains(run.id) { expanded.remove(run.id) } else { expanded.insert(run.id) }
            }
            .buttonStyle(.link)
            if expanded.contains(run.id) {
                ForEach(Array(run.items.enumerated()), id: \.offset) { _, i in
                    HStack {
                        Image(systemName: i.success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(i.success ? Color.green : Color.orange)
                        Text(i.title)
                        Spacer()
                        if i.success { Text(Fmt.bytes(i.bytes)).foregroundStyle(.secondary).monospacedDigit() }
                    }
                    .font(.callout)
                }
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }
}

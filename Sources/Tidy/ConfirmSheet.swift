import SwiftUI
import TidyCore

struct ConfirmSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Local private var dryRun: Bool = false

    private var items: [ScanItem] { model.selectedItems }
    private var trashBytes: Int64 { items.filter { !$0.rule.action.isPermanent }.reduce(0) { $0 + $1.bytes } }
    private var permBytes: Int64 { items.filter { $0.rule.action.isPermanent }.reduce(0) { $0 + $1.bytes } }
    private var quitApps: [String] { Array(Set(items.compactMap(\.rule.requiresQuit))).map(Fmt.appName).sorted() }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(Theme.accent)
                VStack(alignment: .leading) {
                    Text("Ready to free up \(Fmt.bytes(model.selectedBytes))?").font(.title2.bold())
                    Text("Here is exactly what will happen.").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("\(items.count) items, \(Fmt.bytes(model.selectedBytes)).").fontWeight(.semibold)
                if trashBytes > 0 {
                    Label("Moved to the Trash: \(Fmt.bytes(trashBytes)) (you can put these back from the Trash).", systemImage: "trash")
                }
                if permBytes > 0 {
                    Label(
                        "Removed for good: \(Fmt.bytes(permBytes)), mostly caches that rebuild automatically.",
                        systemImage: "exclamationmark.circle"
                    ).foregroundStyle(.orange)
                }
                if !quitApps.isEmpty {
                    Label("Please quit these apps first: \(quitApps.joined(separator: ", ")).", systemImage: "power")
                        .foregroundStyle(.red)
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            List(items) { item in
                HStack {
                    Image(systemName: item.rule.category.symbol).foregroundStyle(.secondary).frame(width: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.rule.title).fontWeight(.medium)
                        Text(item.rule.action.isPermanent ? String(localized: "Removed for good") : String(localized: "Moved to the Trash"))
                            .font(.caption).foregroundStyle(item.rule.action.isPermanent ? Color.orange : Color.secondary)
                    }
                    Spacer()
                    Text(Fmt.bytes(item.bytes)).monospacedDigit().foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("confirm.\(item.rule.id)")
            }
            .frame(minHeight: 160)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Toggle(isOn: $dryRun) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Dry run")
                    Text("Preview only, nothing is changed.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityLabel(String(localized: "Dry run"))
            .accessibilityHint(String(localized: "Preview only, nothing is changed."))
            .accessibilityIdentifier("dryRunToggle")
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).controlSize(.large)
                    .accessibilityLabel(String(localized: "Cancel"))
                    .accessibilityHint(String(localized: "Closes this window without changing anything"))
                    .accessibilityIdentifier("confirmCancelButton")
                Button(role: dryRun ? nil : .destructive) {
                    dismiss()
                    model.clean(dryRun: dryRun)
                } label: {
                    Text(dryRun ? String(localized: "Preview") : String(localized: "Clean \(Fmt.bytes(model.selectedBytes))"))
                        .padding(.horizontal, 0)
                }
                .buttonStyle(.plain).foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 9)
                .background(dryRun ? Theme.accent : Color.red, in: Capsule()).keyboardShortcut(.defaultAction)
                .accessibilityLabel(
                    dryRun
                        ? String(localized: "Preview what would be cleaned")
                        : String(localized: "Clean \(Fmt.bytes(model.selectedBytes)), \(items.count) items")
                )
                .accessibilityHint(
                    dryRun
                        ? String(localized: "Nothing will be changed")
                        : String(localized: "Moves or removes the selected items")
                )
                .accessibilityIdentifier("confirmCleanButton")
            }
        }
        .padding(22).frame(width: 540, height: 560)
        .onAppear { dryRun = model.dryRunDefault }
    }
}

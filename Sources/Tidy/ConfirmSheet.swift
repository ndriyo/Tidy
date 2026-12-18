import SwiftUI
import TidyCore

struct ConfirmSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Local private var dryRun: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ready to free up \(Fmt.bytes(model.selectedBytes))?").font(.title2.bold())
            Text("Here is exactly what will happen:").foregroundStyle(.secondary)
            List(model.selectedItems) { item in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(item.rule.title).fontWeight(.medium)
                        Spacer()
                        Text(Fmt.bytes(item.bytes)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Text(item.rule.action.wording).font(.callout)
                        .foregroundStyle(item.rule.action.isPermanent ? Color.red : Color.secondary)
                    if case .command = item.rule.action, let q = item.rule.requiresQuit {
                        Text("Needs \(q) to be closed.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .frame(minHeight: 180)
            Toggle("Dry run (show what would happen, change nothing)", isOn: $dryRun)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(dryRun ? String(localized: "Run dry run") : String(localized: "Clean")) {
                    dismiss()
                    model.clean(dryRun: dryRun)
                }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 520, height: 440)
        .onAppear { dryRun = model.dryRunDefault }
    }
}

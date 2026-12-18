import SwiftUI
import TidyCore

struct DoneView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: model.lastRunWasDry ? "eye.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 48)).foregroundStyle(.green).accessibilityHidden(true)
            if model.lastRunWasDry {
                Text("Dry run finished").font(.largeTitle.bold())
                Text("Nothing was changed on your Mac.").foregroundStyle(.secondary)
            } else {
                Text("You freed \(Fmt.bytes(model.freedBytes))").font(.largeTitle.bold())
                Text("\(Fmt.bytes(model.disk.free)) now available").foregroundStyle(.secondary)
            }
            List(model.outcomes, id: \.ruleID) { o in
                HStack(alignment: .top) {
                    Image(systemName: o.success ? "checkmark.circle" : "xmark.octagon")
                        .foregroundStyle(o.success ? Color.green : Color.red)
                        .accessibilityLabel(o.success ? String(localized: "Succeeded") : String(localized: "Failed"))
                    VStack(alignment: .leading) {
                        Text(model.title(for: o.ruleID)).fontWeight(.medium)
                        if let m = o.message { Text(m).font(.callout).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if o.success && !model.lastRunWasDry { Text(Fmt.bytes(o.bytesFreed)).monospacedDigit() }
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxHeight: 280)
            HStack {
                Button("Open Trash") {
                    NSWorkspace.shared.open(model.home.appendingPathComponent(".Trash"))
                }
                Button("Scan again") { model.startScan() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                Button("Done") { model.reset() }.buttonStyle(.borderless)
            }
        }
        .padding(28).frame(maxWidth: 560).frame(maxWidth: .infinity)
    }
}

import SwiftUI
import TidyCore

struct RiskBadge: View {
    let risk: Risk
    var body: some View {
        Text(risk.label).font(.caption.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(risk.color.opacity(0.18), in: Capsule())
            .foregroundStyle(risk.color)
            .accessibilityLabel(String(localized: "Risk: \(risk.label)"))
    }
}

struct ItemRow: View {
    @Environment(AppModel.self) private var model
    let item: ScanItem
    @Local private var showInfo = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Toggle(isOn: Binding(get: { model.selection.contains(item.id) },
                                 set: { _ in model.toggle(item) })) { EmptyView() }
                .toggleStyle(.checkbox).labelsHidden()
                .accessibilityLabel(item.rule.title)
                .accessibilityValue(Fmt.bytes(item.bytes))
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.rule.title).fontWeight(.medium)
                    RiskBadge(risk: item.rule.risk)
                    Spacer()
                    Text(Fmt.bytes(item.bytes)).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(item.rule.summary).font(.callout).foregroundStyle(.secondary)
            }
            Button { showInfo.toggle() } label: { Image(systemName: "info.circle") }
                .buttonStyle(.borderless)
                .accessibilityLabel(String(localized: "More about \(item.rule.title)"))
                .popover(isPresented: $showInfo) { InfoPopover(item: item) }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onTapGesture { model.toggle(item) }
    }
}

struct InfoPopover: View {
    let item: ScanItem
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.rule.title).font(.headline)
            Text(item.rule.impact)
            Label(item.rule.regenerates ? String(localized: "Comes back automatically when needed")
                  : String(localized: "Does not come back by itself"),
                  systemImage: item.rule.regenerates ? "arrow.triangle.2.circlepath" : "exclamationmark.circle")
                .foregroundStyle(.secondary)
            Text(item.rule.action.wording).font(.callout).foregroundStyle(.secondary)
            if !item.resolvedPaths.isEmpty {
                Divider()
                Text("Where it lives").font(.subheadline.weight(.semibold))
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(item.resolvedPaths, id: \.self) { url in
                            HStack {
                                Text(url.path).font(.caption.monospaced()).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Button("Show in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting([url])
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                }
                .frame(maxHeight: 140)
            }
        }
        .padding(16).frame(width: 400)
    }
}

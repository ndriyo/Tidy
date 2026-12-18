import SwiftUI
import TidyCore

struct RiskBadge: View {
    let risk: Risk
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: icon).font(.caption2).accessibilityHidden(true)
            Text(risk.label).font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(risk.color.opacity(0.16), in: Capsule())
        .foregroundStyle(risk.color)
        .accessibilityLabel(String(localized: "Risk: \(risk.label)"))
    }
    private var icon: String {
        switch risk {
        case .safe: "checkmark.shield"
        case .checkFirst: "eye"
        case .careful: "exclamationmark.triangle"
        }
    }
}

struct ItemRow: View {
    @Environment(AppModel.self) private var model
    let item: ScanItem
    @Local private var showDetail = false
    @Local private var hovering = false

    private var selected: Bool { model.selection.contains(item.id) }

    var body: some View {
        HStack(spacing: 12) {
            Toggle(isOn: Binding(get: { selected }, set: { _ in model.toggle(item) })) { EmptyView() }
                .toggleStyle(.checkbox).labelsHidden()
                .accessibilityLabel(item.rule.title)
                .accessibilityValue(String(localized: "\(Fmt.bytes(item.bytes)), \(item.rule.risk.label)"))
                .accessibilityHint(String(localized: "Choose whether to include this item"))
                .accessibilityIdentifier("item.\(item.rule.id)")
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.rule.title).font(.body.weight(.semibold))
                    RiskBadge(risk: item.rule.risk)
                }
                Text(item.rule.summary).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(Fmt.bytes(item.bytes)).font(.title3.weight(.semibold)).monospacedDigit()
            Button {
                showDetail = true
            } label: {
                Image(systemName: "info.circle").font(.title3)
            }
            .buttonStyle(.borderless)
            .help(String(localized: "See what's inside"))
            .accessibilityLabel(String(localized: "Details about \(item.rule.title)"))
            .accessibilityHint(String(localized: "Shows what is inside and what happens if you remove it"))
            .accessibilityIdentifier("info.\(item.rule.id)")
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Theme.accent.opacity(0.10) : Theme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Theme.accent.opacity(0.5) : (hovering ? Theme.accent.opacity(0.35) : Theme.cardStroke))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { model.toggle(item) }
        .sheet(isPresented: $showDetail) { ItemDetailSheet(item: item) }
        .accessibilityElement(children: .contain)
    }
}

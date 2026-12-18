import SwiftUI
import TidyCore

/// Section header: icon, title, selected/total size, tri-state checkbox, expand/collapse.
struct CategoryHeader: View {
    let title: String
    let symbol: String
    let items: [ScanItem]
    let selection: Set<String>
    @Binding var expanded: Bool
    var tint: Color = Theme.accent
    let setAll: (Bool) -> Void

    private var selectedCount: Int { items.filter { selection.contains($0.id) }.count }
    private var total: Int64 { items.reduce(0) { $0 + $1.bytes } }
    private var selectedBytes: Int64 { items.filter { selection.contains($0.id) }.reduce(0) { $0 + $1.bytes } }
    private var state: Int { selectedCount == 0 ? 0 : (selectedCount == items.count ? 2 : 1) }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                setAll(state != 2)
            } label: {
                Image(systemName: state == 2 ? "checkmark.square.fill" : (state == 1 ? "minus.square.fill" : "square"))
                    .font(.title3)
                    .foregroundStyle(state == 0 ? Color.secondary : tint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Select all in \(title), \(selectedCount) of \(items.count) selected"))
            .accessibilityValue(
                state == 2
                    ? String(localized: "All selected")
                    : (state == 1 ? String(localized: "Some selected") : String(localized: "None selected"))
            )
            .accessibilityHint(
                state == 2 ? String(localized: "Deselects every item in this group") : String(localized: "Selects every item in this group")
            )
            .accessibilityIdentifier("categoryCheckbox.\(title)")

            Image(systemName: symbol).font(.title3).foregroundStyle(tint).frame(width: 24)
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text("\(items.count)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 7).padding(.vertical, 1)
                .background(.quaternary, in: Capsule())
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(selectedBytes == 0 ? String(localized: "None selected") : Fmt.bytes(selectedBytes)).font(
                    .subheadline.weight(.semibold)
                ).monospacedDigit()
                Text("of \(Fmt.bytes(total))").font(.caption2).foregroundStyle(.secondary).monospacedDigit()
            }
            Button {
                withAnimation(.snappy) { expanded.toggle() }
            } label: {
                Image(systemName: "chevron.right").rotationEffect(.degrees(expanded ? 90 : 0))
                    .foregroundStyle(.secondary).frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? String(localized: "Collapse \(title)") : String(localized: "Expand \(title)"))
            .accessibilityIdentifier("categoryToggle.\(title)")
        }
        .padding(.horizontal, 4).padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { expanded.toggle() } }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }
}

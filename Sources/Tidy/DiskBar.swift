import SwiftUI
import TidyCore

struct DiskBar: View {
    let disk: DiskUsage
    private var fraction: Double { disk.total == 0 ? 0 : Double(disk.used) / Double(disk.total) }
    private var tint: Color { fraction > 0.9 ? .red : (fraction > 0.75 ? .orange : .accentColor) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(Fmt.bytes(disk.used)) of \(Fmt.bytes(disk.total)) used")
                .font(.title3.weight(.medium))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(tint).frame(width: geo.size.width * min(1, fraction))
                }
            }
            .frame(height: 14)
            Text("\(Fmt.bytes(disk.free)) available")
                .font(.callout).foregroundStyle(fraction > 0.9 ? tint : .secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Disk usage"))
        .accessibilityValue(String(localized: "\(Fmt.bytes(disk.used)) of \(Fmt.bytes(disk.total)) used, \(Fmt.bytes(disk.free)) available"))
    }
}

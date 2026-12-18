import SwiftUI
import TidyCore

/// Circular storage gauge: used space as an arc, free space in the middle.
struct StorageRing: View {
    let disk: DiskUsage
    var lineWidth: CGFloat = 18
    var showLabels = true
    @Local private var shown: Double = 0

    private var fraction: Double { disk.total == 0 ? 0 : min(1, Double(disk.used) / Double(disk.total)) }
    private var color: Color { Theme.fillColor(fraction) }

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.6), color], center: .center,
                        startAngle: .degrees(0), endAngle: .degrees(360 * max(shown, 0.01))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.35), radius: 6)
            if showLabels {
                VStack(spacing: 0) {
                    Text(Fmt.bytes(disk.free)).font(Theme.Font.number).minimumScaleFactor(0.6).lineLimit(1)
                    Text("free").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                }
                .padding(lineWidth + 8)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.0)) { shown = fraction } }
        .onChange(of: fraction) { _, new in withAnimation(.easeOut(duration: 0.6)) { shown = new } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Disk usage"))
        .accessibilityValue(
            String(localized: "\(Fmt.bytes(disk.used)) of \(Fmt.bytes(disk.total)) used, \(Fmt.bytes(disk.free)) available"))
    }
}

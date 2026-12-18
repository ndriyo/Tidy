import SwiftUI
import Combine
import TidyCore

struct ScanningView: View {
    @Environment(AppModel.self) private var model
    @Local private var pulse = false
    @Local private var tipIndex = 0
    private let tips = [
        String(localized: "Looking through caches and temporary files…"),
        String(localized: "Checking logs and leftovers…"),
        String(localized: "Measuring your Downloads and large files…"),
        String(localized: "Peeking into the Trash…"),
        String(localized: "Nothing is deleted during this step."),
    ]
    private let timer = Timer.publish(every: 2.2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle().fill(Theme.accent.opacity(0.12)).frame(width: 150, height: 150)
                    .scaleEffect(pulse ? 1.12 : 0.92)
                Circle().stroke(Theme.accent.opacity(0.25), lineWidth: 2).frame(width: 150, height: 150)
                    .scaleEffect(pulse ? 1.3 : 1.0).opacity(pulse ? 0 : 1)
                Image(systemName: "sparkle.magnifyingglass").font(.system(size: 56))
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.pulse)
            }
            .accessibilityHidden(true)

            Text("Looking around your Mac…").font(.title2.weight(.semibold))
            Text(Fmt.bytes(model.foundTotal)).font(.system(size: 46, weight: .bold, design: .rounded))
                .monospacedDigit().contentTransition(.numericText())
                .animation(.snappy, value: model.foundTotal)
                .accessibilityLabel(String(localized: "Found so far: \(Fmt.bytes(model.foundTotal))"))
            Text(tips[tipIndex % tips.count]).foregroundStyle(.secondary).id(tipIndex)
                .transition(.opacity)
            ProgressView(value: model.progress).frame(maxWidth: 320)
                .accessibilityLabel(String(localized: "Scan progress"))
                .accessibilityValue("\(Int(model.progress * 100))%")
            Text("\(model.items.count) places found so far").font(.callout).foregroundStyle(.secondary)
            Button("Cancel") { model.cancelScan() }
                .controlSize(.large).keyboardShortcut(.cancelAction)
                .accessibilityLabel(String(localized: "Cancel scan"))
                .accessibilityIdentifier("cancelScanButton")
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { pulse = true } }
        .onReceive(timer) { _ in withAnimation { tipIndex += 1 } }
    }
}

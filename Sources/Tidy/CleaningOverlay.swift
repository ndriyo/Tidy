import SwiftUI

/// Shown while a clean is running so the app never looks frozen.
struct CleaningOverlay: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.25)).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().controlSize(.large)
                Text(model.lastRunWasDry ? "Checking what would be cleaned..." : "Cleaning up...")
                    .font(.title3.weight(.semibold))
                Text("This can take a minute for large items. Please keep Tidy open.")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(28)
            .frame(maxWidth: 380)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            .accessibilityElement(children: .combine)
        }
    }
}

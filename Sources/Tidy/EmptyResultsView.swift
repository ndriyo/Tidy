import SwiftUI

struct EmptyResultsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                Circle().fill(Color.green.opacity(0.12)).frame(width: 150, height: 150)
                Image(systemName: "macbook").font(.system(size: 64)).foregroundStyle(.secondary)
                Image(systemName: "checkmark.seal.fill").font(.system(size: 40)).foregroundStyle(.green)
                    .offset(x: 46, y: 38)
                Image(systemName: "sparkle").font(.title2).foregroundStyle(.yellow).offset(x: -56, y: -50)
                Image(systemName: "sparkle").font(.callout).foregroundStyle(.yellow).offset(x: 58, y: -56)
            }
            .accessibilityHidden(true)
            Text("Your Mac is already tidy").font(.title.weight(.semibold))
            Text("We didn't find anything worth cleaning up right now. Check back in a few weeks.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 360)
            Button("Back to start") { model.reset() }.buttonStyle(.tidyPrimary)
                .keyboardShortcut(.defaultAction)
                .accessibilityLabel(String(localized: "Back to start"))
                .accessibilityIdentifier("backToStartButton")
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

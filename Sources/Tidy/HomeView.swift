import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "sparkles").font(.system(size: 44)).foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("Free up space on your Mac").font(.largeTitle.bold())
                DiskBar(disk: model.disk).frame(maxWidth: 460)

                if let err = model.errorMessage {
                    Text(err).foregroundStyle(.red)
                }

                Button {
                    model.startScan()
                } label: {
                    Text("Scan").font(.title2.weight(.semibold)).frame(width: 200, height: 36)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .accessibilityHint(String(localized: "Looks for files you can safely remove. Nothing is deleted yet."))

                if model.showFullDiskCard { FullDiskCard() }

                VStack(spacing: 6) {
                    Label("Tidy works offline and sends nothing anywhere.", systemImage: "lock.shield")
                    Text("Some space is managed by macOS itself (like system files and purgeable storage), so it won't appear here.")
                        .multilineTextAlignment(.center)
                }
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: 460)
            }
            .padding(32).frame(maxWidth: .infinity)
        }
        .onAppear { model.refreshDisk() }
    }
}

struct FullDiskCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Let Tidy see more (optional)", systemImage: "hand.raised").font(.headline)
            Text("macOS hides some folders, like Mail and Safari data, unless you allow Full Disk Access. Without it Tidy still works. It just finds a bit less.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Open Privacy Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Not now") { model.dismissFullDiskCard() }.buttonStyle(.borderless)
            }
        }
        .padding(16).frame(maxWidth: 460, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

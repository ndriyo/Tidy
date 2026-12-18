import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    private func show() {
        model.refreshDisk()
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.m) {
                StorageRing(disk: model.disk, lineWidth: 8, showLabels: false).frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Fmt.bytes(model.disk.free)) free").font(.system(.headline, design: .rounded))
                    Text("of \(Fmt.bytes(model.disk.total))").font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            Button { show() } label: { Text("Open Tidy").frame(maxWidth: .infinity) }.buttonStyle(.tidySecondary)
            Button {
                show()
                if model.phase == .home { model.startScan() }
            } label: { Text("Scan now").frame(maxWidth: .infinity) }.buttonStyle(.tidySecondary)
            Divider()
            Button("Quit Tidy") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut("q")
        }
        .padding(Theme.Space.m).frame(width: 240)
        .onAppear { model.refreshDisk() }
    }
}

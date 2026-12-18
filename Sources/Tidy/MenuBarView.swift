import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Text("\(Fmt.bytes(model.disk.free)) free of \(Fmt.bytes(model.disk.total))")
        Divider()
        Button("Open Tidy") {
            model.refreshDisk()
            openWindow(id: "main")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
        Button("Quit Tidy") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}

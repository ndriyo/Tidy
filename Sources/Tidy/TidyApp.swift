import SwiftUI
import AppKit
import TidyCore

@main
struct TidyApp: App {
    @Local private var model: AppModel

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let useMock = CommandLine.arguments.contains("--mock")
        _model = Local(wrappedValue: useMock ? Mock.makeModel(home: home) : Live.makeModel(home: home))
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        Window("Tidy", id: "main") {
            RootView().environment(model)
                .frame(minWidth: 640, minHeight: 560)
        }
        .defaultSize(width: 720, height: 640)

        MenuBarExtra {
            MenuBarView().environment(model)
        } label: {
            Label(String(localized: "\(Fmt.bytes(model.disk.free)) free"), systemImage: "sparkles")
        }

        Settings { SettingsView().environment(model) }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Group {
            switch model.phase {
            case .home: HomeView()
            case .scanning, .review, .cleaning: ReviewView()
            case .done: DoneView()
            }
        }
        .animation(.default, value: model.phase)
    }
}

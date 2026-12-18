import AppKit
import SwiftUI
import TidyCore

enum LaunchOptions {
    static let args = CommandLine.arguments
    static var mock: Bool { args.contains("--mock") }
    static var scheme: ColorScheme? { args.contains("--dark") ? .dark : (args.contains("--light") ? .light : nil) }
    static var screen: String? {
        guard let i = args.firstIndex(of: "--screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

@main
struct TidyApp: App {
    @Local private var model: AppModel

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        _model = Local(wrappedValue: LaunchOptions.mock ? Mock.makeModel(home: home) : Live.makeModel(home: home))
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        Window("Tidy", id: "main") {
            RootView().environment(model)
                .frame(minWidth: 760, minHeight: 560)
                .tint(Theme.accent)
                .preferredColorScheme(LaunchOptions.scheme)
                .onAppear { NSApplication.shared.activate(ignoringOtherApps: true) }
        }
        .defaultSize(width: 880, height: 640)
        .windowToolbarStyle(.unified(showsTitle: true))

        MenuBarExtra {
            MenuBarView().environment(model)
                .preferredColorScheme(LaunchOptions.scheme)
        } label: {
            Label(String(localized: "\(Fmt.bytes(model.disk.free)) free"), systemImage: "sparkles")
        }
        .menuBarExtraStyle(.window)

        Settings { SettingsView().environment(model).preferredColorScheme(LaunchOptions.scheme) }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("onboardingDone") private var onboardingDone = false
    @Local private var demoStarted = false

    private var showOnboarding: Bool {
        if LaunchOptions.mock && LaunchOptions.screen != "onboarding" { return false }
        return !onboardingDone
    }

    var body: some View {
        ZStack {
            TidyBackground()
            Group {
                switch model.phase {
                case .home: HomeView()
                case .scanning, .review, .cleaning: ReviewView()
                case .done: DoneView()
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
            .id(stage)

            if model.phase == .cleaning { CleaningOverlay().transition(.opacity) }

            if showOnboarding && model.phase == .home {
                OnboardingView { withAnimation(.smooth) { onboardingDone = true } }
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.35), value: stage)
        .animation(.smooth, value: showOnboarding)
        .onChange(of: model.phase) { old, new in
            if LaunchOptions.mock { return }
            if new == .review && old == .scanning { LastScan.recordScan(found: model.foundTotal) }
            if new == .done && !model.lastRunWasDry { LastScan.recordFreed(model.freedBytes) }
        }
        .task { await runDemoIfNeeded() }
    }

    /// Scanning, review and cleaning share one screen; only changing stage swaps the view.
    private var stage: Int {
        switch model.phase {
        case .home: 0
        case .scanning, .review, .cleaning: 1
        case .done: 2
        }
    }

    private func runDemoIfNeeded() async {
        guard LaunchOptions.mock, !demoStarted, let screen = LaunchOptions.screen else { return }
        demoStarted = true
        let d = LastScan.store
        d.set(Date().addingTimeInterval(-3 * 86400).timeIntervalSince1970, forKey: LastScan.dateKey)
        d.set(25_000_000_000, forKey: LastScan.foundKey)
        d.set(12_000_000_000, forKey: LastScan.freedKey)
        switch screen {
        case "scanning": model.startScan()
        case "review", "cleaning", "done":
            model.startScan()
            while model.phase != .review { try? await Task.sleep(for: .milliseconds(100)) }
            if screen != "review" {
                model.clean(dryRun: false)
                if screen == "done" { while model.phase != .done { try? await Task.sleep(for: .milliseconds(100)) } }
            }
        default: break
        }
    }
}

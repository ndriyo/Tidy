import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("onboardingDone") private var onboardingDone = false

    private var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "dev"
    }

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Cleaning") {
                Toggle("Practice mode (dry run) by default", isOn: $model.dryRunDefault)
                    .accessibilityHint(String(localized: "A dry run shows what would be cleaned without changing anything."))
                    .accessibilityIdentifier("dryRunDefaultToggle")
                Text("A dry run shows what would be cleaned without changing anything.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Permissions") {
                Button("Open Full Disk Access settings") { FullDiskAccess.openSettings() }
                    .accessibilityHint(String(localized: "Opens System Settings"))
                Text("Optional. Lets Tidy see folders macOS protects, like Mail and Safari data.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Welcome") {
                Button("Show welcome tour again") { onboardingDone = false }
            }
            Section("About") {
                LabeledContent("Tidy", value: "Version \(version)")
                LabeledContent("License", value: "MIT, free and open source")
                if let url = URL(string: "https://github.com/ndriyo/Tidy") {
                    Link("github.com/ndriyo/Tidy", destination: url)
                        .tint(Theme.accent)
                        .accessibilityLabel(String(localized: "Tidy on GitHub"))
                        .accessibilityHint(String(localized: "Opens the project page in your browser"))
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 440)
    }
}

import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        Form {
            Toggle("Dry run by default", isOn: $model.dryRunDefault)
            Text("A dry run shows what would be cleaned without changing anything.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 400)
    }
}

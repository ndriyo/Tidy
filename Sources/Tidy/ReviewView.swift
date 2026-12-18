import SwiftUI
import TidyCore

struct ReviewView: View {
    @Environment(AppModel.self) private var model
    @Local private var showAdvanced = false
    @Local private var showConfirm = false

    private var busy: Bool { model.phase == .scanning }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            List {
                ForEach(TidyCore.Category.allCases.filter { !model.items(in: $0).isEmpty }, id: \.self) { cat in
                    Section {
                        ForEach(model.items(in: cat)) { ItemRow(item: $0) }
                    } header: {
                        HStack {
                            Label(cat.title, systemImage: cat.symbol)
                            Spacer()
                            Text(Fmt.bytes(model.bytes(in: cat)))
                        }
                        .font(.headline)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
                if !model.carefulItems.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $showAdvanced) {
                            Text("These can lose data that can't be recreated. None are selected for you.")
                                .font(.callout).foregroundStyle(.secondary)
                            ForEach(model.carefulItems) { ItemRow(item: $0) }
                        } label: {
                            Label("Advanced", systemImage: "exclamationmark.triangle").font(.headline)
                        }
                    }
                }
                if !busy && model.items.isEmpty {
                    Text("Nothing to clean right now. Your Mac is tidy.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 40)
                }
            }
            .listStyle(.inset)
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .sheet(isPresented: $showConfirm) { ConfirmSheet() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if busy {
                    Text("Looking around… found \(Fmt.bytes(model.foundTotal)) so far").font(.title3.weight(.medium))
                } else {
                    Text("Found \(Fmt.bytes(model.foundTotal)) you can look at").font(.title3.weight(.medium))
                }
                Spacer()
                if busy {
                    Button("Stop") { model.cancelScan() }.keyboardShortcut(.cancelAction)
                } else {
                    Button("Recommended") { model.selectRecommended() }
                        .help(String(localized: "Ticks only items marked Safe"))
                    Button("Select none") { model.selectNone() }
                    Button("Back") { model.reset() }.buttonStyle(.borderless)
                }
            }
            if busy {
                ProgressView(value: model.progress)
                    .accessibilityLabel(String(localized: "Scan progress"))
            }
        }
        .padding(16)
    }

    private var bottomBar: some View {
        HStack {
            Text(model.selection.isEmpty ? String(localized: "Nothing selected")
                 : String(localized: "\(model.selection.count) selected"))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                showConfirm = true
            } label: {
                Text("Free up \(Fmt.bytes(model.selectedBytes))").fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .disabled(model.selection.isEmpty || model.phase != .review)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

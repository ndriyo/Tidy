import SwiftUI
import TidyCore

struct ReviewView: View {
    @Environment(AppModel.self) private var model
    @Local private var showAdvanced = false
    @Local private var showConfirm = false
    @Local private var search = ""
    @Local private var sortBySize = true
    @Local private var collapsed: Set<String> = []

    var body: some View {
        Group {
            if model.phase == .scanning {
                ScanningView()
            } else if model.items.isEmpty {
                EmptyResultsView()
            } else {
                content
            }
        }
        .sheet(isPresented: $showConfirm) { ConfirmSheet() }
    }

    // MARK: Data
    private func visible(_ list: [ScanItem]) -> [ScanItem] {
        let q = search.trimmingCharacters(in: .whitespaces)
        let f =
            q.isEmpty
            ? list
            : list.filter {
                $0.rule.title.localizedCaseInsensitiveContains(q) || $0.rule.summary.localizedCaseInsensitiveContains(q)
            }
        return sortBySize
            ? f.sorted { $0.bytes > $1.bytes } : f.sorted { $0.rule.title.localizedCompare($1.rule.title) == .orderedAscending }
    }
    private var groups: [(TidyCore.Category, [ScanItem])] {
        TidyCore.Category.allCases.compactMap { cat in
            let l = visible(model.items(in: cat))
            return l.isEmpty ? nil : (cat, l)
        }
        .sorted { a, b in
            sortBySize ? a.1.reduce(0) { $0 + $1.bytes } > b.1.reduce(0) { $0 + $1.bytes } : a.0.title < b.0.title
        }
    }
    private var recommendedBytes: Int64 { model.items.filter { $0.rule.risk == .safe }.reduce(0) { $0 + $1.bytes } }

    // MARK: Layout
    private var content: some View {
        VStack(spacing: 0) {
            summary
            toolbar
            Divider()
            ScrollView {
                LazyVStack(spacing: 6, pinnedViews: []) {
                    ForEach(groups, id: \.0) { cat, list in section(cat.title, cat.symbol, list, tint: Theme.accent, key: cat.rawValue) }
                    advanced
                    if groups.isEmpty && visible(model.carefulItems).isEmpty {
                        Text("No items match \"\(search)\"").foregroundStyle(.secondary).padding(.top, 40)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("We found \(Fmt.bytes(model.foundTotal)) you can free up")
                        .font(.title.weight(.bold))
                    Text("Recommended: \(Fmt.bytes(recommendedBytes)), safe items that rebuild automatically.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Back") { model.reset() }.buttonStyle(.borderless).foregroundStyle(Theme.accent)
                    .accessibilityLabel(String(localized: "Back to start"))
                    .accessibilityHint(String(localized: "Leaves this list without changing anything"))
                    .accessibilityIdentifier("backButton")
            }
        }
        .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $search).textFieldStyle(.plain)
                    .accessibilityLabel(String(localized: "Search items"))
                    .accessibilityIdentifier("searchField")
                if !search.isEmpty {
                    Button {
                        search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .accessibilityLabel(String(localized: "Clear search"))
                    .accessibilityIdentifier("clearSearchButton")
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
            .frame(maxWidth: 240)
            Picker("Sort", selection: $sortBySize) {
                Text("Size").tag(true).accessibilityLabel(String(localized: "Sort by size"))
                Text("Name").tag(false).accessibilityLabel(String(localized: "Sort by name"))
            }
            .pickerStyle(.segmented).frame(width: 130).labelsHidden()
            .accessibilityLabel(String(localized: "Sort by"))
            .accessibilityValue(sortBySize ? String(localized: "Size") : String(localized: "Name"))
            .accessibilityIdentifier("sortPicker")
            Spacer()
            Button("Recommended") { model.selectRecommended() }
                .help(String(localized: "Ticks only items marked Safe"))
                .accessibilityLabel(String(localized: "Select recommended items"))
                .accessibilityHint(String(localized: "Selects only items marked Safe, \(Fmt.bytes(recommendedBytes)) in total"))
                .accessibilityIdentifier("recommendedButton")
            Button("Select none") { model.selectNone() }
                .accessibilityLabel(String(localized: "Deselect all items"))
                .accessibilityIdentifier("selectNoneButton")
        }
        .padding(.horizontal, 20).padding(.bottom, 10)
    }

    private func section(_ title: String, _ symbol: String, _ list: [ScanItem], tint: Color, key: String) -> some View {
        let isOpen = Binding<Bool>(
            get: { !collapsed.contains(key) || !search.isEmpty },
            set: { if $0 { collapsed.remove(key) } else { collapsed.insert(key) } })
        return VStack(spacing: 6) {
            CategoryHeader(
                title: title, symbol: symbol, items: list, selection: model.selection,
                expanded: isOpen, tint: tint
            ) { on in
                for i in list where model.selection.contains(i.id) != on { model.toggle(i) }
            }
            if isOpen.wrappedValue {
                ForEach(list) { ItemRow(item: $0) }
            }
        }
        .padding(.bottom, 8)
    }

    @ViewBuilder private var advanced: some View {
        let list = visible(model.carefulItems)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    withAnimation(.snappy) { showAdvanced.toggle() }
                } label: {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        Text("Advanced").font(.headline)
                        Text("\(list.count)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                        Image(systemName: "chevron.right").rotationEffect(.degrees(showAdvanced ? 90 : 0))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Advanced, \(list.count) items"))
                .accessibilityHint(showAdvanced ? String(localized: "Collapse") : String(localized: "Expand"))
                .accessibilityIdentifier("advancedToggle")
                if showAdvanced || !search.isEmpty {
                    Label(
                        "Careful: these can lose data that can't be recreated. None are selected for you. Only continue if you know what they are.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.callout).foregroundStyle(.red)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    ForEach(list) { ItemRow(item: $0) }
                }
            }
            .padding(.top, 8)
        }
    }

    private var bottomBar: some View {
        let none = model.selection.isEmpty
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(none ? String(localized: "Nothing selected") : String(localized: "\(model.selection.count) selected"))
                    .fontWeight(.medium)
                if none {
                    Text("Tick something above to continue.").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("You'll review everything before anything happens.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                showConfirm = true
            } label: {
                Label("Free up \(Fmt.bytes(model.selectedBytes))", systemImage: "sparkles")
                    .font(.title3.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 2)
            }
            .buttonStyle(.tidyPrimary)
            .disabled(none || model.phase != .review)
            .keyboardShortcut(.defaultAction)
            .help(none ? String(localized: "Select at least one item first") : "")
            .accessibilityLabel(
                none
                    ? String(localized: "Free up space")
                    : String(localized: "Free up \(Fmt.bytes(model.selectedBytes)) from \(model.selection.count) items")
            )
            .accessibilityHint(
                none
                    ? String(localized: "Select at least one item first")
                    : String(localized: "Shows a summary to review before anything happens")
            )
            .accessibilityIdentifier("freeUpButton")
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

import AppKit
import Quartz
import SwiftUI
import TidyCore

struct ItemDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: ScanItem
    @Local private var entries: [ContentEntry] = []
    @Local private var loading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.rule.title).font(.title2.bold())
                    HStack(spacing: 8) {
                        RiskBadge(risk: item.rule.risk)
                        Text(Fmt.bytes(item.bytes)).font(.headline).monospacedDigit()
                    }
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).keyboardShortcut(.defaultAction)
                    .accessibilityLabel(String(localized: "Done"))
                    .accessibilityHint(String(localized: "Closes the details for \(item.rule.title)"))
                    .accessibilityIdentifier("detailDoneButton")
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    block("What is it?", "questionmark.circle", item.rule.summary)
                    block("If you remove it", "trash", item.rule.impact)
                    block(
                        item.rule.regenerates ? "It comes back" : "It does not come back",
                        item.rule.regenerates ? "arrow.triangle.2.circlepath" : "exclamationmark.circle",
                        item.rule.regenerates
                            ? String(localized: "It is rebuilt automatically when needed.")
                            : String(localized: "Once removed, it will not be recreated by itself."))
                    block("How it is removed", "gearshape", removalText)
                    if let q = item.rule.requiresQuit {
                        block("Quit first", "power", String(localized: "Close \(Fmt.appName(q)) before cleaning."))
                    }
                    Divider()
                    contents
                }
                .padding(20)
            }
        }
        .frame(width: 580, height: 520)
        .task {
            entries = await ItemContents.load(paths: item.resolvedPaths)
            loading = false
        }
    }

    private var removalText: String {
        item.rule.action.isPermanent
            ? String(localized: "Removed for good. It does not go to the Trash and cannot be put back.")
            : String(localized: "Moved to the Trash. You can put it back from the Trash in Finder.")
    }

    private func block(_ title: LocalizedStringKey, _ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Theme.accent).frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var contents: some View {
        Text("What's inside").font(.headline)
        Text("The biggest items first. Nothing here is changed by looking.")
            .font(.caption).foregroundStyle(.secondary)
        if loading {
            HStack {
                ProgressView().controlSize(.small)
                Text("Reading…").foregroundStyle(.secondary)
            }
        } else if entries.isEmpty {
            Text("Nothing to list, or Tidy isn't allowed to look inside.").foregroundStyle(.secondary)
        } else {
            VStack(spacing: 0) {
                ForEach(entries) { e in
                    EntryRow(entry: e, maxBytes: entries.first?.bytes ?? 1)
                    Divider()
                }
            }
        }
    }
}

private struct EntryRow: View {
    let entry: ContentEntry
    let maxBytes: Int64
    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: entry.url.path)).resizable().frame(width: 22, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name).lineLimit(1).truncationMode(.middle)
                GeometryReader { g in
                    Capsule().fill(Theme.accent.opacity(0.35))
                        .frame(width: max(3, g.size.width * CGFloat(Double(entry.bytes) / Double(max(maxBytes, 1)))))
                }.frame(height: 3)
            }
            Text(Fmt.bytes(entry.bytes)).monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 80, alignment: .trailing)
            Button {
                QuickLook.show(entry.url)
            } label: {
                Image(systemName: "eye")
            }
            .buttonStyle(.borderless).help(String(localized: "Quick Look"))
            .accessibilityLabel(String(localized: "Quick Look \(entry.name)"))
            .accessibilityIdentifier("quickLook.\(entry.name)")
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([entry.url])
            } label: {
                Image(systemName: "magnifyingglass.circle")
            }
            .buttonStyle(.borderless).help(String(localized: "Reveal in Finder"))
            .accessibilityLabel(String(localized: "Reveal \(entry.name) in Finder"))
            .accessibilityIdentifier("reveal.\(entry.name)")
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }
}

/// Simple Quick Look via the shared QLPreviewPanel.
@MainActor
final class QuickLook: NSObject, QLPreviewPanelDataSource {
    static let shared = QuickLook()
    private var url: URL?
    static func show(_ url: URL) {
        shared.url = url
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = shared
        panel.reloadData()
        panel.makeKeyAndOrderFront(nil)
    }
    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { 1 }
    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        MainActor.assumeIsolated { url as NSURL? } ?? NSURL()
    }
}

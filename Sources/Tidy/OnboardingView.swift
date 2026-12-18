import SwiftUI

struct OnboardingView: View {
    var finish: () -> Void
    @Local private var page = 0

    private struct Page {
        let symbol: String
        let title: String
        let body: String
    }
    private let pages: [Page] = [
        Page(
            symbol: "sparkles", title: String(localized: "Welcome to Tidy"),
            body: String(
                localized:
                    "Tidy looks for things your Mac doesn't need, like old caches, logs and forgotten downloads, and shows you how much space you could get back."
            )),
        Page(
            symbol: "hand.tap", title: String(localized: "You stay in control"),
            body: String(
                localized:
                    "Nothing is removed until you say so. Some things go to the Trash first, so you can put them back from Finder; others are removed for good, and Tidy always tells you which. Tidy works offline and never sends anything anywhere."
            )),
        Page(
            symbol: "hand.raised", title: String(localized: "See a little more (optional)"),
            body: String(
                localized:
                    "macOS hides some folders, like Mail and Safari data, unless you allow Full Disk Access. Tidy works fine without it, it just finds a bit less. You can change this later in Settings."
            )),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: Theme.Space.l) {
                ZStack {
                    Circle().fill(Theme.brandGradient).frame(width: 84, height: 84)
                        .shadow(color: Theme.accent.opacity(0.4), radius: 12, y: 4)
                    Image(systemName: pages[page].symbol).font(.system(size: 36, weight: .medium)).foregroundStyle(.white)
                }
                .id(page).transition(.scale.combined(with: .opacity))
                .accessibilityHidden(true)
                VStack(spacing: Theme.Space.s) {
                    Text(pages[page].title).font(Theme.Font.title)
                    Text(pages[page].body).font(.body).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                .id("t\(page)").transition(.opacity)

                HStack(spacing: 7) {
                    ForEach(0..<pages.count, id: \.self) { i in
                        Capsule().fill(i == page ? Theme.accent : Color.primary.opacity(0.15))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Page \(page + 1) of \(pages.count)"))
                HStack {
                    Button("Skip") { finish() }.buttonStyle(.plain).foregroundStyle(.secondary)
                        .accessibilityLabel(String(localized: "Skip the welcome tour"))
                        .accessibilityIdentifier("onboardingSkip")
                    Spacer()
                    if page == pages.count - 1 {
                        Button("Open Privacy Settings") {
                            FullDiskAccess.openSettings()
                            finish()
                        }
                        .buttonStyle(.tidySecondary)
                        .accessibilityLabel(String(localized: "Open Privacy Settings"))
                        .accessibilityHint(String(localized: "Opens System Settings so you can allow Full Disk Access"))
                        .accessibilityIdentifier("onboardingPrivacy")
                        Button("Get started") { finish() }.buttonStyle(.tidyPrimary)
                            .keyboardShortcut(.defaultAction)
                            .accessibilityLabel(String(localized: "Get started"))
                            .accessibilityIdentifier("onboardingGetStarted")
                    } else {
                        Button("Continue") { withAnimation(.smooth) { page += 1 } }
                            .buttonStyle(.tidyPrimary).keyboardShortcut(.defaultAction)
                            .accessibilityLabel(String(localized: "Continue to page \(page + 2) of \(pages.count)"))
                            .accessibilityIdentifier("onboardingContinue")
                    }
                }
            }
            .padding(Theme.Space.xl)
            .frame(width: 520)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.cardStroke))
            .shadow(color: .black.opacity(0.25), radius: 30, y: 10)
        }
    }
}

enum FullDiskAccess {
    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}

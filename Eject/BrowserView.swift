import SafariServices
import SwiftUI
import WebKit

struct BrowserView: View {
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var workspace: Workspace
    @ObservedObject var session: BrowserSession

    private var isSite: Bool { Site.matching(session.address) == session.site }

    var body: some View {
        VStack(spacing: 0) {
            toolbar

            if session.desktopSignIn || session.site.needsSignInHelp(at: session.address) {
                Button {
                    if session.desktopSignIn { session.visit(session.site.home) }
                    else { workspace.sheet = .signIn }
                } label: {
                    Label(session.desktopSignIn ? "Return to mobile Instagram" : "Passkey or sign-in trouble?",
                          systemImage: session.desktopSignIn ? "iphone" : "person.badge.key")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.eject.opacity(0.07))
                }
            }

            EmbeddedPage(page: session.page)
                // Extend only the background. Web controls stay above the home indicator.
                .background(bottomColor.ignoresSafeArea(.container, edges: .bottom))
                .overlay {
                    if let message = session.failure {
                        recovery(message)
                    }
                }
        }
        .sheet(item: $session.outsideLink) { link in
            ExternalBrowser(address: link.url).ignoresSafeArea()
        }
    }

    private var bottomColor: Color {
        guard session.site == .youtube, isSite, session.failure == nil else {
            return Color(uiColor: .systemBackground)
        }
        return scheme == .dark ? Color(white: 16.0 / 255.0) : .white
    }

    private var toolbar: some View {
        HStack(spacing: 0) {
            Button { workspace.select(.home) } label: {
                Image(systemName: "eject.fill").foregroundStyle(Color.eject)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back to Eject")
            Button { session.back() } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            .disabled(!session.backAvailable)
            Menu {
                ForEach(Destination.allCases.filter { $0 != .home }) { destination in
                    Button(destination.title, systemImage: destination.symbol) {
                        if destination.site == session.site && destination.address == nil {
                            session.visit(session.site.home)
                        } else {
                            workspace.select(destination)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(session.address.host ?? session.site.host)
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Switch site or jump to a page")
            Button {
                if session.failure == nil { session.page.reload() }
                else { session.retry() }
            } label: {
                Image(systemName: "arrow.clockwise").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Reload")
            Menu {
                Button("Forward", systemImage: "chevron.right") { session.page.goForward() }
                    .disabled(!session.canGoForward)
                if isSite {
                    ShareLink(item: session.address)
                    Button("Copy link", systemImage: "doc.on.doc") {
                        UIPasteboard.general.url = session.address
                    }
                }
                Button("Open a link", systemImage: "link") { workspace.sheet = .link }
                Button("Passkeys & sign-in help", systemImage: "person.badge.key") { workspace.sheet = .signIn }
                Button("Settings", systemImage: "gearshape") { workspace.sheet = .settings }
            } label: {
                Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
            }
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, 4)
        .font(.body.weight(.medium))
        .tint(.primary)
        .overlay(alignment: .bottom) {
            if session.progress > 0 && session.progress < 1 && session.failure == nil {
                ProgressView(value: session.progress).progressViewStyle(.linear).scaleEffect(y: 0.5)
            } else {
                Divider()
            }
        }
    }

    private func recovery(_ message: String) -> some View {
        ContentUnavailableView {
            Label("Can’t load \(session.site.title)", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            Button("Try again") { session.retry() }
                .buttonStyle(.borderedProminent)
            Button("Go to \(session.site.title) home") { session.visit(session.site.home) }
        }
        .background(.background)
    }
}

private struct EmbeddedPage: UIViewRepresentable {
    let page: WKWebView
    func makeUIView(context: Context) -> WKWebView { page }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct InstagramPasskeyBrowser: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    private enum FilterState: Equatable {
        case checking, setup(String?), ready
    }
    @State private var filter: FilterState = .checking

    var body: some View {
        Group {
            switch filter {
            case .ready:
                ExternalBrowser(address: Site.instagram.home).ignoresSafeArea()
            case .setup(let message):
                setup(message)
            case .checking:
                ProgressView("Checking Reels filter…")
            }
        }
        .task(id: phase) {
            // Never replace a live sign-in page when Face ID brings us back.
            guard phase == .active, filter != .ready else { return }
            await checkFilter()
        }
    }

    private func setup(_ message: String?) -> some View {
        NavigationStack {
            List {
                Section {
                    if #available(iOS 18, *) {
                        Label("Open Settings → Apps → Safari → Extensions.", systemImage: "1.circle.fill")
                    } else {
                        Label("Open Settings → Safari → Extensions.", systemImage: "1.circle.fill")
                    }
                    Label("Turn on Eject — Content Blocker, then return here.", systemImage: "2.circle.fill")
                    ExtensionSettingsButton(suffix: ".reels")
                } header: {
                    Text("Hide Reels in the Safari view")
                } footer: {
                    Text("This filter also hides the Reels tab in Safari. It can’t read your pages or stop swipes between clips.")
                }
                Section {
                    Button("Check again") { Task { await checkFilter(manual: true) } }
                    if let message { Text(message).font(.subheadline) }
                    Button("Open once without filtering") { filter = .ready }
                }
            }
            .navigationTitle("Instagram passkeys")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func checkFilter(manual: Bool = false) async {
        guard let id = Bundle.main.bundleIdentifier else { return }
        do {
            let state = try await SFContentBlockerManager.stateOfContentBlocker(withIdentifier: id + ".reels")
            guard !Task.isCancelled, filter != .ready else { return }
            filter = state.isEnabled ? .ready : .setup(manual ? "The content blocker is still off." : nil)
        } catch {
            guard !Task.isCancelled, filter != .ready else { return }
            filter = .setup("Couldn’t check the filter. Try turning the content blocker off and on again in Settings.")
        }
    }
}

private struct ExternalBrowser: UIViewControllerRepresentable {
    let address: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: address)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

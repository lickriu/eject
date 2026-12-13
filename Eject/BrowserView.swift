import SafariServices
import SwiftUI
import WebKit

struct BrowserView: View {
    @EnvironmentObject private var workspace: Workspace
    @ObservedObject var session: BrowserSession
    @Binding var sheet: EjectApp.Panel?

    private var isSite: Bool { Site.matching(session.address) == session.site }

    var body: some View {
        VStack(spacing: 0) {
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
                .disabled(!session.canGoBack && session.failure == nil)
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
                Button { session.page.reload() } label: {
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
                    Button("Open a link", systemImage: "link") { sheet = .link }
                    Button("Use in Safari", systemImage: "safari") { sheet = .safari }
                    Button("Settings", systemImage: "gearshape") { sheet = .settings }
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

            if session.address.host == "accounts.google.com" {
                Button { sheet = .safari } label: {
                    Label("Trouble signing in? Use Eject in Safari", systemImage: "safari")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.eject.opacity(0.07))
                }
            }

            EmbeddedPage(page: session.page)
                .overlay {
                    if let message = session.failure {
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
        }
        .sheet(item: $session.outsideLink) { link in
            ExternalBrowser(address: link.url).ignoresSafeArea()
        }
    }
}

private struct EmbeddedPage: UIViewRepresentable {
    let page: WKWebView
    func makeUIView(context: Context) -> WKWebView { page }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

private struct ExternalBrowser: UIViewControllerRepresentable {
    let address: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: address)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

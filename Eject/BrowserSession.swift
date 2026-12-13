import Combine
import WebKit

struct OutsideLink: Identifiable {
    let url: URL
    var id: URL { url }
}

/// One persistent tab per service. Every navigation is handled by its own web view.
@MainActor
final class BrowserSession: NSObject, ObservableObject, WKNavigationDelegate {
    let site: Site
    let page: WKWebView
    @Published private(set) var address: URL
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var progress = 0.0
    @Published private(set) var desktopSignIn = false
    @Published private(set) var failure: String?
    @Published var outsideLink: OutsideLink?
    var onSwitch: ((SiteLink) -> Void)?
    private var retryAddress: URL
    private var hasDocument = false
    var backAvailable: Bool { canGoBack || (failure != nil && hasDocument) }

    init(site: Site) throws {
        self.site = site
        page = try FilteredPage.make(for: site)
        address = site.home
        retryAddress = site.home
        super.init()
        page.navigationDelegate = self
        page.publisher(for: \.url).compactMap { $0 }.removeDuplicates().assign(to: &$address)
        page.publisher(for: \.canGoBack).removeDuplicates().assign(to: &$canGoBack)
        page.publisher(for: \.canGoForward).removeDuplicates().assign(to: &$canGoForward)
        page.publisher(for: \.estimatedProgress).removeDuplicates().assign(to: &$progress)
    }

    func visit(_ url: URL) {
        desktopSignIn = false
        load(url)
    }

    func startInstagramDesktopSignIn() {
        guard site == .instagram else { return }
        desktopSignIn = true
        // Start on Instagram's login page. Never replay a verification URL or POST.
        load(site.home.appendingPathComponent("accounts/login", isDirectory: true))
    }

    private func load(_ url: URL) {
        failure = nil
        retryAddress = url
        page.load(URLRequest(url: url))
    }

    func retry() {
        load(retryAddress)
    }

    func back() {
        if failure != nil && hasDocument {
            failure = nil
        } else if canGoBack {
            page.goBack()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        guard action.targetFrame?.isMainFrame != false, let url = action.request.url else {
            decisionHandler(.allow, preferences)
            return
        }
        switch PageRoute(url, in: site) {
        case .inside:
            if action.targetFrame == nil {
                decisionHandler(.cancel, preferences)
                page.load(action.request)
            } else {
                if desktopSignIn { preferences.preferredContentMode = .desktop }
                decisionHandler(.allow, preferences)
            }
        case .switchSite:
            decisionHandler(.cancel, preferences)
            if let link = SiteLink(url.absoluteString) { onSwitch?(link) }
        case .outside:
            decisionHandler(.cancel, preferences)
            if page.window != nil { outsideLink = OutsideLink(url: url) }
        case .blocked:
            decisionHandler(.cancel, preferences)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        failure = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        // Until commit, Back can uncover the previous document on a failed load.
        hasDocument = false
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        hasDocument = true
        failure = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        showError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }

    private func showError(_ error: Error) {
        let detail = error as NSError
        if detail.domain == NSURLErrorDomain && detail.code == NSURLErrorCancelled { return }
        // WebKit signals a policy hand-off (for instance, opening Safari) as 102.
        if detail.domain == WKError.errorDomain && detail.code == 102 { return }
        if let failed = detail.userInfo[NSURLErrorFailingURLErrorKey] as? URL,
           PageRoute(failed, in: site) == .inside {
            retryAddress = failed
        }
        failure = detail.localizedDescription
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        retryAddress = address
        hasDocument = false
        failure = "iOS closed this page to free up memory."
    }
}

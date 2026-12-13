import WebKit

@MainActor
enum FilteredPage {
    static func make(for site: Site) throws -> WKWebView {
        guard let script = Bundle.main.url(forResource: site.rawValue + ".user", withExtension: "js")
        else { throw CocoaError(.fileNoSuchFile) }

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.websiteDataStore = .default()
        configuration.userContentController.addUserScript(WKUserScript(
            source: try String(contentsOf: script, encoding: .utf8),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .defaultClient
        ))
        let page = WKWebView(frame: .zero, configuration: configuration)
        page.allowsBackForwardNavigationGestures = true
        page.scrollView.contentInsetAdjustmentBehavior = .never
        return page
    }
}

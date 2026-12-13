import Combine
import WebKit
import XCTest
@testable import Eject

@MainActor
final class WebViewTests: XCTestCase {
    func testBothFiltersRunInTheAppWithoutChangingOrdinaryLinks() async throws {
        for (site, card) in [
            (Site.youtube, "<ytm-reel-shelf-renderer id='short'>Shorts</ytm-reel-shelf-renderer>"),
            (Site.instagram, "<a href='/reels/' id='short'>Reels</a>")
        ] {
            let page = try FilteredPage.make(for: site)
            let html = "<!doctype html><body>\(card)<a href='/' id='home'>Home</a>"
            await load(html, on: page, site: site)
            let visible = try await page.evaluateJavaScript("""
                Array.from(document.querySelectorAll('[id]')).filter(el =>
                    getComputedStyle(el).display !== 'none').map(el => el.id)
            """)
            XCTAssertEqual(visible as? [String], ["home"], site.title)
        }
    }

    func testBackAfterWebContentTerminationNeverExposesAnUnloadedPage() async throws {
        let session = try BrowserSession(site: .youtube)
        await load("<body>Watch</body>", on: session.page, site: .youtube)
        session.webViewWebContentProcessDidTerminate(session.page)
        XCTAssertNotNil(session.failure)
        session.back()
        XCTAssertTrue(session.failure != nil || session.page.isLoading)
        session.webView(session.page, didStartProvisionalNavigation: nil)
        session.webView(session.page, didFailProvisionalNavigation: nil,
                        withError: URLError(.notConnectedToInternet))
        session.back()
        XCTAssertNotNil(session.failure, "A failed retry cannot restore the terminated page")
    }

    private func load(_ html: String, on page: WKWebView, site: Site) async {
        let loaded = expectation(description: "Document ready")
        let observation = page.publisher(for: \.isLoading)
            .drop(while: { !$0 }).first(where: { !$0 })
            .sink { _ in loaded.fulfill() }
        page.loadHTMLString(html, baseURL: site.home)
        await fulfillment(of: [loaded], timeout: 6)
        observation.cancel()
    }
}

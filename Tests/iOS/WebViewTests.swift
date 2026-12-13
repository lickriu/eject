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
            page.loadHTMLString(html, baseURL: site.home)
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                MainActor.assumeIsolated { !page.isLoading && page.url != nil }
            }, object: nil)
            await fulfillment(of: [loaded], timeout: 6)
            let visible = try await page.evaluateJavaScript("""
                Array.from(document.querySelectorAll('[id]')).filter(el =>
                    getComputedStyle(el).display !== 'none').map(el => el.id)
            """)
            XCTAssertEqual(visible as? [String], ["home"], site.title)
        }
    }
}

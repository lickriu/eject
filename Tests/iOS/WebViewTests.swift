import Combine
import WebKit
import XCTest
@testable import Eject

@MainActor
final class WebViewTests: XCTestCase {
    func testDesktopSignInUsesTheExistingPageOnlyUntilReturningToMobile() async throws {
        let session = try BrowserSession(site: .instagram)
        let page = session.page
        session.startInstagramDesktopSignIn()
        page.stopLoading()
        XCTAssertTrue(session.desktopSignIn)
        XCTAssertTrue(session.page === page)
        session.visit(Site.instagram.home)
        page.stopLoading()
        XCTAssertFalse(session.desktopSignIn)
        XCTAssertTrue(session.page === page)

        let youtube = try BrowserSession(site: .youtube)
        youtube.startInstagramDesktopSignIn()
        XCTAssertFalse(youtube.desktopSignIn)
        XCTAssertNil(youtube.page.url)
    }

    func testPasskeyBlockerHidesReelsWithoutRemovingSignInOrSharedLinks() async throws {
        let plugins = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let blocker = try XCTUnwrap(Bundle(url: plugins.appendingPathComponent("EjectReels.appex")))
        let file = try XCTUnwrap(blocker.url(forResource: "reels", withExtension: "json"))
        let rules = try String(contentsOf: file, encoding: .utf8)
        let compiled = try await WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "EjectReelsTest", encodedContentRuleList: rules
        )
        let config = WKWebViewConfiguration()
        config.userContentController.add(try XCTUnwrap(compiled))
        let html = """
            <!doctype html><body>
            <a id="feed" href="/reels/">Reels</a>
            <a id="profileFeed" href="/creator/reels/">Videos</a>
            <a id="feedQuery" href="/reels/?source=nav">Videos</a>
            <button id="tab" role="tab"><svg aria-label="Reels"></svg></button>
            <article id="clip"><a href="/creator/reel/ABC/"><time>Today</time></a></article>
            <article id="photo"><a href="/p/ABC/"><img></a><a href="/reel/ABC/">Caption</a></article>
            <a id="dm" href="/reel/ABC/">Shared clip</a>
            <a id="dmPlural" href="/reels/ABC/">Another shared clip</a>
            <div role="dialog"><article id="overlay"><a href="/reel/ABC/"><time>Now</time></a></article></div>
            <a id="inbox" href="/direct/inbox/">Direct</a>
            <button id="continue">Continue</button><button id="other">Try another way</button>
            """
        let tabs = ["feed", "profileFeed", "feedQuery", "tab"]
        for (address, expected) in [
            ("https://www.instagram.com/", tabs + ["clip"]),
            ("https://instagram.com/explore/?q=travel", tabs + ["clip"]),
            ("https://www.instagram.com/direct/inbox/", tabs),
            ("https://www.instagram.com/reel/ABC/", tabs),
            ("https://m.instagram.com/stories/user/", tabs),
            ("https://m.youtube.com/", [])
        ] {
            let page = WKWebView(frame: .zero, configuration: config)
            await load(html, on: page, baseURL: try XCTUnwrap(URL(string: address)))
            let hidden = try await page.evaluateJavaScript("""
                Array.from(document.querySelectorAll('[id]')).filter(el =>
                    getComputedStyle(el).display === 'none').map(el => el.id)
            """)
            XCTAssertEqual(hidden as? [String], expected, address)
        }
    }

    func testBothFiltersRunInTheAppWithoutChangingOrdinaryLinks() async throws {
        for (site, card) in [
            (Site.youtube, "<ytm-reel-shelf-renderer id='short'>Shorts</ytm-reel-shelf-renderer>"),
            (Site.instagram, "<a href='/reels/' id='short'>Reels</a>")
        ] {
            let page = try FilteredPage.make(for: site)
            let html = "<!doctype html><body>\(card)<a href='/' id='home'>Home</a>"
            await load(html, on: page, baseURL: site.home)
            let visible = try await page.evaluateJavaScript("""
                Array.from(document.querySelectorAll('[id]')).filter(el =>
                    getComputedStyle(el).display !== 'none').map(el => el.id)
            """)
            XCTAssertEqual(visible as? [String], ["home"], site.title)
        }
    }

    func testBackAfterWebContentTerminationNeverExposesAnUnloadedPage() async throws {
        let session = try BrowserSession(site: .youtube)
        await load("<body>Watch</body>", on: session.page, baseURL: Site.youtube.home)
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

    private func load(_ html: String, on page: WKWebView, baseURL: URL) async {
        let loaded = expectation(description: "Document ready")
        let observation = page.publisher(for: \.isLoading)
            .drop(while: { !$0 }).first(where: { !$0 })
            .sink { _ in loaded.fulfill() }
        page.loadHTMLString(html, baseURL: baseURL)
        await fulfillment(of: [loaded], timeout: 6)
        observation.cancel()
    }
}

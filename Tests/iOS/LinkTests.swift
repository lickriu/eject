import XCTest
@testable import Eject

final class LinkTests: XCTestCase {
    func testPasskeyViewRedirectsOnlyTheReelsFeed() throws {
        for (path, expected) in [
            ("/reels/?source=link", "/"), ("/Reel", "/"),
            ("/someone/reels/", "/someone/"), ("/reel/abc/", "/reel/abc/"),
            ("/direct/inbox/", "/direct/inbox/"), ("/p/reels/", "/p/reels/"),
            ("/stories/reels/", "/stories/reels/"), ("/explore/", "/explore/")
        ] {
            let url = try XCTUnwrap(URL(string: "https://www.instagram.com" + path))
            XCTAssertEqual(Site.instagram.passkeyDestination(url).absoluteString,
                           "https://www.instagram.com" + expected)
        }
        XCTAssertEqual(Site.instagram.passkeyDestination(Site.youtube.home), Site.instagram.home)
    }

    func testSharedYouTubeLinkOpensMobilePlayerAndKeepsTime() throws {
        let link = try XCTUnwrap(SiteLink(" https://youtu.be/L3-f_8?t=85\n"))
        XCTAssertEqual(link.site, .youtube)
        XCTAssertEqual(link.url.absoluteString, "https://m.youtube.com/watch?t=85&v=L3-f_8")
    }

    func testPastedLinksStayInsideTheFilteredSites() throws {
        let post = try XCTUnwrap(SiteLink("instagram.com/p/abcd/?x=1"))
        XCTAssertEqual(post.url.absoluteString, "https://www.instagram.com/p/abcd/?x=1")
        for input in ["http://instagram.com/", "https://m.youtube.com.example.org/",
                      "https://user@instagram.com/", "https://youtube.com:555/",
                      "https://youtu.be/", "javascript:alert(1)", "https://accounts.google.com"] {
            XCTAssertNil(SiteLink(input), input)
        }
    }

    func testShortcutsOnlyOpenKnownDestinations() {
        XCTAssertEqual(Destination(shortcut: URL(string: "eject://messages")!), .messages)
        XCTAssertNil(Destination(shortcut: URL(string: "eject://messages/remove")!))
        XCTAssertNil(Destination(shortcut: URL(string: "https://youtube")!))
        XCTAssertNil(Destination(shortcut: URL(string: "eject://unknown")!))
    }
}

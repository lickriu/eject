import XCTest
@testable import Eject

final class NavigationTests: XCTestCase {
    func testInstagramOffersPasskeyHelpOnlyDuringSignIn() {
        for path in ["/accounts/login/?next=/", "/challenge/abc/", "/accounts/two_factor_authentication"] {
            XCTAssertTrue(Site.instagram.needsSignInHelp(at: URL(string: "https://www.instagram.com" + path)!))
        }
        for url in ["https://www.instagram.com/direct/inbox/", "https://example.org/challenge/",
                    "https://www.instagram.com/p/abc/?next=/accounts/login/"] {
            XCTAssertFalse(Site.instagram.needsSignInHelp(at: URL(string: url)!))
        }
    }

    func testOnlyServiceAndItsSignInFlowStayInThePage() {
        func route(_ text: String) -> PageRoute {
            PageRoute(URL(string: text)!, in: .youtube)
        }
        XCTAssertEqual(route("https://www.youtube.com/watch?v=123"), .inside)
        XCTAssertEqual(route("https://accounts.google.com/ServiceLogin"), .inside)
        XCTAssertEqual(route("https://accounts.google.com.other.org/"), .outside)
        XCTAssertEqual(route("https://www.instagram.com/p/abc/"), .switchSite)
        XCTAssertEqual(route("https://accounts.google.com@other.org/"), .blocked)
        XCTAssertEqual(route("javascript:alert(1)"), .blocked)
        XCTAssertEqual(route("youtube://example"), .blocked)
    }
}

import XCTest
@testable import Eject

@MainActor
final class ShortcutTests: XCTestCase {
    func testInstagramPasskeyChoiceSurvivesRelaunchAndWorksForEveryEntryPoint() throws {
        let suite = UUID().uuidString
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        let first = Workspace(defaults: prefs)
        XCTAssertFalse(first.usesInstagramPasskeys)
        first.sheet = .safari
        first.setInstagramPasskeys(true)
        XCTAssertNil(first.sheet)
        XCTAssertNil(first.instagramPage, "Avoid presenting over the previous sheet")
        first.sheetDidDismiss()
        XCTAssertEqual(first.instagramPage?.url, Site.instagram.home)

        let reopened = Workspace(defaults: prefs)
        for destination in [Destination.instagram, .messages, .explore] {
            reopened.select(destination)
            XCTAssertEqual(reopened.instagramPage?.url, destination.address ?? Site.instagram.home)
            XCTAssertNil(reopened.active)
            reopened.select(.home)
            XCTAssertNil(reopened.instagramPage)
        }
        let post = try XCTUnwrap(SiteLink("instagram.com/p/test/?source=chat"))
        reopened.sheet = .link
        reopened.open(post)
        reopened.sheetDidDismiss()
        XCTAssertEqual(reopened.instagramPage?.url, post.url)
        reopened.setInstagramPasskeys(false)
        XCTAssertNil(reopened.instagramPage)
        XCTAssertFalse(Workspace(defaults: prefs).usesInstagramPasskeys)
    }

    func testHomeScreenActionsOpenTheSelectedServiceOrPage() async {
        let items = QuickActions.items
        let destinations = items.compactMap { Destination(rawValue: $0.type) }
        XCTAssertEqual(destinations, [.youtube, .instagram, .subscriptions, .messages])
        XCTAssertEqual(destinations.compactMap { $0.address?.absoluteString }, [
            "https://m.youtube.com/feed/subscriptions", "https://www.instagram.com/direct/inbox/"
        ])
    }
}

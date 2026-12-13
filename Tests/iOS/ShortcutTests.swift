import XCTest
@testable import Eject

@MainActor
final class ShortcutTests: XCTestCase {
    func testSafariOpensOnlyOnceFromASignInOrSettingsSheet() async {
        let workspace = Workspace()
        for panel in [Workspace.Panel.signIn, .settings] {
            workspace.sheet = panel
            workspace.openInstagramInSafariOnce()
            XCTAssertNil(workspace.sheet)
            XCTAssertFalse(workspace.showsInstagramSafari)
            workspace.sheetDidDismiss()
            XCTAssertTrue(workspace.showsInstagramSafari)
            workspace.showsInstagramSafari = false
            workspace.sheetDidDismiss()
            XCTAssertFalse(workspace.showsInstagramSafari)
        }
        workspace.sheet = .settings
        workspace.openInstagramInSafariOnce()
        workspace.select(.home)
        workspace.sheetDidDismiss()
        XCTAssertFalse(workspace.showsInstagramSafari)
    }

    func testInstagramDestinationsKeepEjectAndTheSameTabAfterSafari() async throws {
        let workspace = Workspace()
        workspace.select(.instagram)
        let original = try XCTUnwrap(workspace.active)
        original.page.stopLoading()
        XCTAssertEqual(original.site, .instagram)
        XCTAssertFalse(workspace.showsInstagramSafari)
        workspace.sheet = .signIn
        workspace.openInstagramInSafariOnce()
        workspace.sheetDidDismiss()
        XCTAssertTrue(workspace.active === original)
        workspace.showsInstagramSafari = false
        for destination in [Destination.messages, .explore, .instagram] {
            workspace.select(destination)
            original.page.stopLoading()
            XCTAssertTrue(workspace.active === original)
            XCTAssertFalse(workspace.showsInstagramSafari)
        }
        workspace.open(try XCTUnwrap(SiteLink("instagram.com/p/test/")))
        original.page.stopLoading()
        XCTAssertTrue(workspace.active === original)
        XCTAssertFalse(workspace.showsInstagramSafari)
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

import XCTest
@testable import Eject

@MainActor
final class ShortcutTests: XCTestCase {
    func testHomeScreenActionsOpenTheSelectedServiceOrPage() async {
        let items = QuickActions.items
        let destinations = items.compactMap { Destination(rawValue: $0.type) }
        XCTAssertEqual(destinations, [.youtube, .instagram, .subscriptions, .messages])
        XCTAssertEqual(destinations.compactMap { $0.address?.absoluteString }, [
            "https://m.youtube.com/feed/subscriptions", "https://www.instagram.com/direct/inbox/"
        ])
    }
}

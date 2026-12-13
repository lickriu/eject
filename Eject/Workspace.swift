import SwiftUI
import WebKit

@MainActor
final class Workspace: ObservableObject {
    @Published private(set) var active: BrowserSession?
    @Published var missingFilter = false
    @Published private(set) var isClearing = false
    private var sessions: [Site: BrowserSession] = [:]

    func select(_ destination: Destination) {
        guard let site = destination.site else {
            active?.page.pauseAllMediaPlayback(completionHandler: nil)
            active = nil
            return
        }
        show(site, address: destination.address)
    }

    func open(_ link: SiteLink) {
        show(link.site, address: link.url)
    }

    private func show(_ site: Site, address: URL?) {
        guard !isClearing else { return }
        do {
            let session = try sessions[site] ?? BrowserSession(site: site)
            if sessions[site] == nil {
                session.onSwitch = { [weak self, weak session] link in
                    guard let self, self.active === session else { return }
                    self.open(link)
                }
                sessions[site] = session
                session.visit(address ?? site.home)
            } else if let address {
                session.visit(address)
            }
            if active !== session {
                active?.page.pauseAllMediaPlayback(completionHandler: nil)
                active = session
            }
        } catch {
            missingFilter = true
        }
    }

    func releaseInactivePages() {
        sessions = sessions.filter { $0.value === active }
    }

    func clearData() async {
        guard !isClearing else { return }
        isClearing = true
        select(.home)
        for session in sessions.values { session.page.stopLoading() }
        sessions.removeAll()
        await WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast
        )
        isClearing = false
    }
}

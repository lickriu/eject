import SafariServices
import SwiftUI
import WebKit

@MainActor
final class Workspace: ObservableObject {
    enum Panel: String, Identifiable {
        case settings, link, safari
        var id: Self { self }
    }

    @Published var sheet: Panel?
    @Published var instagramPage: OutsideLink?
    @Published private(set) var usesInstagramPasskeys: Bool
    @Published private(set) var active: BrowserSession?
    @Published var missingFilter = false
    @Published private(set) var isClearing = false
    private var sessions: [Site: BrowserSession] = [:]
    private var pendingInstagramPage: OutsideLink?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        usesInstagramPasskeys = defaults.bool(forKey: "instagramPasskeys")
    }

    func setInstagramPasskeys(_ enabled: Bool) {
        usesInstagramPasskeys = enabled
        defaults.set(enabled, forKey: "instagramPasskeys")
        if enabled {
            // Start fresh. A challenge URL belongs to the original WebKit session.
            sessions[.instagram]?.page.stopLoading()
            sessions[.instagram] = nil
            select(.instagram)
        } else {
            instagramPage = nil
            pendingInstagramPage = nil
        }
    }

    func sheetDidDismiss() {
        guard let pendingInstagramPage else { return }
        instagramPage = pendingInstagramPage
        self.pendingInstagramPage = nil
    }

    func select(_ destination: Destination) {
        guard let site = destination.site else {
            sheet = nil
            instagramPage = nil
            pendingInstagramPage = nil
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
        pendingInstagramPage = nil
        defer { sheet = nil }
        if site == .instagram && usesInstagramPasskeys {
            active?.page.pauseAllMediaPlayback(completionHandler: nil)
            active = nil
            let link = OutsideLink(url: Site.instagram.passkeyDestination(address))
            // Wait for Settings, sign-in help or the link sheet to finish dismissing.
            if sheet == nil { instagramPage = link }
            else { pendingInstagramPage = link }
            return
        }
        instagramPage = nil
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
        active?.page.pauseAllMediaPlayback(completionHandler: nil)
        active = nil
        for session in sessions.values { session.page.stopLoading() }
        sessions.removeAll()
        await WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast
        )
        await SFSafariViewController.DataStore.default.clearWebsiteData()
        isClearing = false
    }
}

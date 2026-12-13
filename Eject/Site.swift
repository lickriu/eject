import Foundation

enum Site: String, CaseIterable, Identifiable {
    case youtube, instagram
    var id: Self { self }
    var title: String { self == .youtube ? "YouTube" : "Instagram" }
    var host: String { self == .youtube ? "m.youtube.com" : "www.instagram.com" }
    var home: URL { URL(string: "https://\(host)/")! }

    // The Safari view can't run the script that redirects a pasted Reels feed.
    func passkeyDestination(_ url: URL?) -> URL {
        guard let url, Site.matching(url) == self else { return home }
        let parts = url.pathComponents.dropFirst()
        guard self == .instagram, let last = parts.last?.lowercased(),
              last == "reels" || last == "reel" else { return url }
        if parts.count == 1 { return home }
        if parts.count == 2, let user = parts.first,
           !["direct", "stories", "share", "p"].contains(user.lowercased()) {
            return home.appendingPathComponent(user, isDirectory: true)
        }
        return url
    }

    func needsSignInHelp(at url: URL) -> Bool {
        if self == .youtube { return url.host == "accounts.google.com" }
        guard Site.matching(url) == .instagram else { return false }
        let path = url.path.lowercased() + "/"
        return ["/accounts/login/", "/accounts/two_factor_authentication/", "/challenge/",
                "/checkpoint/", "/auth_platform/", "/accounts/onetap/", "/accounts/passkey/"]
            .contains { path.hasPrefix($0) }
    }

    static func matching(_ url: URL) -> Site? {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else { return nil }
        switch url.host?.lowercased() {
        case "youtube.com", "www.youtube.com", "m.youtube.com", "youtu.be": return .youtube
        case "instagram.com", "www.instagram.com", "m.instagram.com": return .instagram
        default: return nil
        }
    }
}

/// Incoming links are limited to the same origins as the built-in filters.
struct SiteLink {
    let site: Site
    let url: URL

    init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard var parts = URLComponents(string: input), let address = parts.url,
              let site = Site.matching(address) else { return nil }

        if parts.host?.lowercased() == "youtu.be" {
            let id = String(parts.path.dropFirst())
            guard id.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil else { return nil }
            parts.path = "/watch"
            parts.queryItems = (parts.queryItems ?? []).filter { $0.name != "v" } + [URLQueryItem(name: "v", value: id)]
        }
        parts.host = site.host
        guard let destination = parts.url else { return nil }
        self.site = site
        url = destination
    }
}

enum Destination: String, CaseIterable, Identifiable {
    case home, youtube, subscriptions, library, instagram, messages, explore

    var id: Self { self }
    var title: String { details.title }
    var symbol: String { details.symbol }
    var site: Site? { details.site }
    var address: URL? {
        guard let site, let path = details.path else { return nil }
        return URL(string: path, relativeTo: site.home)?.absoluteURL
    }

    private var details: (title: String, symbol: String, site: Site?, path: String?) {
        switch self {
        case .home: ("Eject", "eject.fill", nil, nil)
        case .youtube: (Site.youtube.title, "play.rectangle", .youtube, nil)
        case .subscriptions: ("Subscriptions", "rectangle.stack", .youtube, "feed/subscriptions")
        case .library: ("Library", "play.square.stack", .youtube, "feed/you")
        case .instagram: (Site.instagram.title, "camera", .instagram, nil)
        case .messages: ("Messages", "paperplane", .instagram, "direct/inbox/")
        case .explore: ("Explore", "safari", .instagram, "explore/")
        }
    }

    init?(shortcut: URL) {
        guard shortcut.scheme == "eject", let name = shortcut.host,
              shortcut.path.isEmpty || shortcut.path == "/" else { return nil }
        self.init(rawValue: name)
    }
}

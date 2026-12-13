import Foundation

enum Site: String, CaseIterable, Identifiable {
    case youtube, instagram
    var id: Self { self }
    var title: String { self == .youtube ? "YouTube" : "Instagram" }
    var host: String { self == .youtube ? "m.youtube.com" : "www.instagram.com" }
    var home: URL { URL(string: "https://\(host)/")! }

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
    var title: String {
        switch self {
        case .home: "Eject"
        case .youtube: "YouTube"
        case .instagram: "Instagram"
        case .subscriptions: "Subscriptions"
        case .library: "Library"
        case .messages: "Messages"
        case .explore: "Explore"
        }
    }

    var site: Site? {
        switch self {
        case .home: nil
        case .youtube, .subscriptions, .library: .youtube
        case .instagram, .messages, .explore: .instagram
        }
    }

    var address: URL? {
        switch self {
        case .home, .youtube, .instagram: nil
        case .subscriptions: Site.youtube.home.appending(path: "feed/subscriptions")
        case .library: Site.youtube.home.appending(path: "feed/you")
        case .messages: Site.instagram.home.appending(path: "direct/inbox/")
        case .explore: Site.instagram.home.appending(path: "explore/")
        }
    }

    init?(shortcut: URL) {
        guard shortcut.scheme == "eject", let name = shortcut.host,
              shortcut.path.isEmpty || shortcut.path == "/" else { return nil }
        self.init(rawValue: name)
    }
}

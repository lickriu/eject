import Foundation

enum PageRoute {
    case inside, switchSite, outside, blocked

    init(_ url: URL, in site: Site) {
        guard url.user == nil, url.password == nil, let host = url.host?.lowercased(),
              url.scheme?.lowercased() == "https" else {
            self = .blocked
            return
        }
        if let linkedSite = Site.matching(url) {
            self = linkedSite == site ? .inside : .switchSite
            return
        }
        let signInHosts: Set<String> = site == .youtube
            ? ["accounts.google.com", "accounts.youtube.com", "consent.youtube.com", "consent.google.com"]
            : ["accountscenter.instagram.com", "www.facebook.com", "m.facebook.com", "accountscenter.facebook.com"]
        self = signInHosts.contains(host) && (url.port == nil || url.port == 443) ? .inside : .outside
    }
}

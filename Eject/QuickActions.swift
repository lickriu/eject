import SwiftUI

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = QuickActions.self
        return config
    }
}

final class QuickActions: NSObject, UIWindowSceneDelegate, ObservableObject {
    @Published var pending: Destination?

    static var items: [UIApplicationShortcutItem] {
        [Destination.youtube, .instagram, .subscriptions, .messages].map {
            UIApplicationShortcutItem(type: $0.rawValue, localizedTitle: $0.title,
                                      localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: $0.symbol))
        }
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        UIApplication.shared.shortcutItems = Self.items
        if let action = options.shortcutItem { pending = Destination(rawValue: action.type) }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        pending = Destination(rawValue: shortcutItem.type)
        completionHandler(pending != nil)
    }
}

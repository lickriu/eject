import Foundation

final class ContentBlocker: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        guard let url = Bundle.main.url(forResource: "reels", withExtension: "json"),
              let rules = NSItemProvider(contentsOf: url) else {
            context.cancelRequest(withError: CocoaError(.fileReadNoSuchFile))
            return
        }
        let item = NSExtensionItem()
        item.attachments = [rules]
        context.completeRequest(returningItems: [item])
    }
}

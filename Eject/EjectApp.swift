import SwiftUI

@main
struct EjectApp: App {
    @StateObject private var workspace = Workspace()
    @AppStorage("startPage") private var startPage: Destination = .home
    @State private var started = false
    @State private var sheet: Panel?

    enum Panel: String, Identifiable {
        case settings, link, safari
        var id: Self { self }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let session = workspace.active {
                    BrowserView(session: session, sheet: $sheet)
                        .id(session.site)
                } else {
                    HomeView(sheet: $sheet)
                }
            }
            .onAppear {
                guard !started else { return }
                started = true
                workspace.select(startPage)
            }
            .onOpenURL { url in
                guard let destination = Destination(shortcut: url) else { return }
                started = true
                sheet = nil
                workspace.select(destination)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                workspace.releaseInactivePages()
            }
            .sheet(item: $sheet) { panel in
                switch panel {
                case .settings: SettingsView(startPage: $startPage)
                case .link: LinkView()
                case .safari: SafariGuide()
                }
            }
            .environmentObject(workspace)
            .tint(.eject)
            .alert("Can’t start the filter", isPresented: $workspace.missingFilter) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The filter file is missing. Reinstall Eject to restore it.")
            }
        }
    }
}

extension Color {
    static let eject = Color(red: 0.91, green: 0.13, blue: 0.37)
}

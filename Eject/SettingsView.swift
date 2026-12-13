import SafariServices
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var workspace: Workspace
    @Binding var startPage: Destination
    @State private var confirmingClear = false
    @State private var cleared = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Start page", selection: $startPage) {
                        ForEach(Destination.allCases) { page in
                            Label(page.title, systemImage: page.symbol).tag(page)
                        }
                    }
                } footer: {
                    Text("Choose where Eject starts. You can also press and hold the app icon for shortcuts.")
                }
                Section {
                    NavigationLink {
                        SafariInstructions()
                    } label: {
                        Label("Use in Safari", systemImage: "safari")
                    }
                } footer: {
                    Text("Use the same filters with your Safari logins. Use Safari if Instagram or Google requires a passkey.")
                }
                Section("How it works") {
                    Text("Eject hides Shorts and Reels on the mobile websites. A clip someone sends you can still open on its own.")
                    Text("The official apps are unchanged. Some features are only available in those apps.")
                }
                .font(.subheadline)
                Section {
                    Button(role: .destructive) {
                        confirmingClear = true
                    } label: {
                        HStack {
                            Text(cleared ? "Website data cleared" : "Clear website data")
                            Spacer()
                            if workspace.isClearing { ProgressView() }
                        }
                    }
                    .disabled(workspace.isClearing || cleared)
                } footer: {
                    Text("Clearing website data signs you out of both sites in Eject. Your Safari sessions stay signed in.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Sign out of both sites and clear Eject’s website data?",
                                isPresented: $confirmingClear, titleVisibility: .visible) {
                Button("Clear website data", role: .destructive) {
                    Task {
                        await workspace.clearData()
                        cleared = true
                    }
                }
            }
        }
    }
}

struct SafariGuide: View {
    let site: Site?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            SafariInstructions(site: site)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
        }
    }
}

private struct SafariInstructions: View {
    var site: Site? = nil
    @State private var openFailed = false
    @State private var copied: Site?

    var body: some View {
        List {
            if let site {
                Section("Sign in to \(site.title)") {
                    Text("If you see “Try another way”, choose a verification method you already set up to stay in Eject.")
                    Text("Passkey required? Enable the Safari extension below, then sign in again in Safari. You’ll keep browsing there with the same filters.")
                    Button {
                        UIPasteboard.general.string = site.home.absoluteString
                        copied = site
                    } label: {
                        Label(copied == site ? "Address copied" : "Copy \(site.host) for Safari",
                              systemImage: copied == site ? "checkmark" : "doc.on.doc")
                    }
                }
            }
            Section {
                Label("In Settings, go to Apps → Safari → Extensions → Eject. On iOS 17, Safari is directly under Settings.", systemImage: "1.circle.fill")
                Label("Turn on Eject. Set each YouTube and Instagram entry to Allow, including m.youtube.com.", systemImage: "2.circle.fill")
                Label("Visit the sites in Safari and reload any open tabs. Sign in there as usual.", systemImage: "3.circle.fill")
            } footer: {
                Text("Your Safari login stays in Safari. The filters run there whenever you visit either website with the extension enabled.")
            }
            #if compiler(>=6.3)
            if #available(iOS 26.2, *), let id = Bundle.main.bundleIdentifier {
                Button("Open extension settings") {
                    Task {
                        do {
                            try await SFSafariSettings.openExtensionsSettings(forIdentifiers: [id + ".safari"])
                        } catch { openFailed = true }
                    }
                }
                if openFailed { Text("Open Settings manually and follow the steps above.") }
            }
            #endif
            if site == nil {
                Section {
                    ForEach(Site.allCases) { site in
                        Button {
                            UIPasteboard.general.string = site.home.absoluteString
                            copied = site
                        } label: {
                            HStack {
                                Text(site.host).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: copied == site ? "checkmark" : "doc.on.doc")
                            }
                        }
                        .accessibilityLabel(copied == site ? "Copied \(site.host)" : "Copy \(site.host)")
                    }
                } header: {
                    Text("Copy a website address")
                } footer: {
                    Text("Paste the address in Safari to avoid opening the official app.")
                }
            }
        }
        .navigationTitle(site == nil ? "Use in Safari" : "Sign-in help")
        .navigationBarTitleDisplayMode(.inline)
    }
}

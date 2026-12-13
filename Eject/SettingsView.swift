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
                InstagramPasskeySection()
                Section {
                    NavigationLink {
                        SafariInstructions()
                    } label: {
                        Label("Use in Safari", systemImage: "safari")
                    }
                } footer: {
                    Text("Use the full filters with your Safari logins, including Google passkeys.")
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
                    Text("Clears all sites opened inside Eject, including the Safari view and external links. Your logins in the Safari app stay separate.")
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

private struct InstagramPasskeySection: View {
    @EnvironmentObject private var workspace: Workspace

    var body: some View {
        Section {
            Button("Open Instagram in Safari view", systemImage: "safari") {
                workspace.openInstagramInSafariOnce()
            }
            .disabled(workspace.isClearing)
        } header: {
            Text("Instagram passkeys")
        } footer: {
            Text("Use a passkey in Apple’s Safari view for this visit. Its login stays separate from Eject. The content blocker can hide the Reels tab but can’t stop swipes between clips.")
        }
    }
}

struct SignInGuide: View {
    let site: Site?
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var workspace: Workspace

    var body: some View {
        NavigationStack {
            Group {
                if site == .instagram {
                    instagramHelp
                } else {
                    SafariInstructions(site: site)
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var instagramHelp: some View {
        List {
            Section("Stay in Eject") {
                Text("If Instagram offers a login request, approve only the request you just made on a device where you’re signed in. Come back here without reloading.")
                Text("If “Try another way” returns to the password screen, Instagram may still require a passkey. Eject’s browser can’t use Instagram passkeys.")
            }
            Section {
                Button("Try desktop sign-in", systemImage: "desktopcomputer") {
                    workspace.active?.startInstagramDesktopSignIn()
                    dismiss()
                }
            } footer: {
                Text("Starts a new sign-in in this tab. Instagram’s desktop page may offer Facebook login for linked accounts. After signing in, tap Return to mobile Instagram.")
            }
            InstagramPasskeySection()
        }
        .navigationTitle("Instagram sign-in")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SafariInstructions: View {
    var site: Site? = nil
    @State private var copied: Site?

    var body: some View {
        List {
            if let site {
                Section("Other sign-in options") {
                    Text("To keep the standard view, choose “Try another way” on the sign-in page and use a method you already set up.")
                    Text("You can also sign in with a passkey in the Safari app. Enable the extension below to keep the full filters there.")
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
            ExtensionSettingsButton(suffix: ".safari")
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

struct ExtensionSettingsButton: View {
    let suffix: String
    @State private var openFailed = false

    var body: some View {
        #if compiler(>=6.3)
        if #available(iOS 26.2, *), let id = Bundle.main.bundleIdentifier {
            Button("Open extension settings") {
                Task {
                    do {
                        try await SFSafariSettings.openExtensionsSettings(forIdentifiers: [id + suffix])
                    } catch { openFailed = true }
                }
            }
            if openFailed { Text("Open Settings manually and follow the steps above.") }
        }
        #else
        EmptyView()
        #endif
    }
}

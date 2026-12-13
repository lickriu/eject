import SwiftUI

struct LinkView: View {
    @EnvironmentObject private var workspace: Workspace
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var text = ""
    private var link: SiteLink? { SiteLink(text) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Paste a YouTube or Instagram link", text: $text)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .submitLabel(.go)
                        .onSubmit(open)
                        .onAppear { focused = true }
                } footer: {
                    if !text.isEmpty && link == nil {
                        Text("Use a link from youtube.com, youtu.be or instagram.com.")
                    }
                }
                Button(link.map { "Open in \($0.site.title)" } ?? "Open") { open() }
                    .disabled(link == nil)
            }
            .navigationTitle("Open a link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func open() {
        guard let link else { return }
        dismiss()
        workspace.open(link)
    }
}

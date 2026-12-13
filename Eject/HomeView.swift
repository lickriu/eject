import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var workspace: Workspace
    @Binding var sheet: EjectApp.Panel?

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 9) {
                    Image(systemName: "eject.fill")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.eject.gradient)
                        .accessibilityHidden(true)
                    Text("Eject")
                        .font(.largeTitle.bold())
                        .tracking(-1.4)
                    Spacer()
                    Button { sheet = .settings } label: {
                        Image(systemName: "gearshape")
                            .font(.title3.weight(.medium))
                            .frame(width: 44, height: 44)
                            .background(Color.primary.opacity(0.055), in: Circle())
                    }
                    .accessibilityLabel("Settings")
                }
                .padding(.vertical, 14)

                ServiceCard(site: .youtube, destination: .youtube,
                            shortcuts: [.subscriptions, .library])
                ServiceCard(site: .instagram, destination: .instagram,
                            shortcuts: [.messages, .explore])

                Button { sheet = .link } label: {
                    Label("Open a link", systemImage: "link")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 22)
                        .frame(minHeight: 48)
                        .background(Color.primary.opacity(0.055), in: Capsule())
                }
                .padding(.top, 8)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 520)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemBackground))
        .disabled(workspace.isClearing)
    }
}

private struct ServiceCard: View {
    @EnvironmentObject private var workspace: Workspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    let site: Site
    let destination: Destination
    let shortcuts: [Destination]

    private var youtube: Bool { site == .youtube }
    private var dark: Bool { scheme == .dark }
    private var ink: Color {
        youtube ? Color(red: 1, green: 0.20, blue: 0.19) : Color(red: 0.63, green: 0.23, blue: 0.93)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Button { workspace.select(destination) } label: {
                VStack(alignment: .leading, spacing: 17) {
                    HStack {
                        ServiceMark(site: site)
                            .frame(width: 44, height: 40, alignment: .leading)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.body.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .background(.background.opacity(0.78), in: Circle())
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(site.title).font(.title.bold()).tracking(-0.8)
                        Text(youtube ? "Shorts hidden" : "Reels hidden")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Opens \(site.title) in Eject")

            let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(shortcuts) { shortcut in
                    Button { workspace.select(shortcut) } label: {
                        Label(shortcut.title, systemImage: shortcut.symbol)
                            .font(.subheadline.weight(.semibold))
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 44)
                            .background(.background.opacity(dark ? 0.43 : 0.84), in: Capsule())
                    }
                }
            }
        }
        .padding(22)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [ink.opacity(dark ? 0.16 : 0.07),
                    (youtube ? Color.orange : Color.pink).opacity(dark ? 0.22 : 0.13)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                // Thin contours echo each service's mark without a bitmap or animation.
                ForEach(0..<8) { index in
                    let width = 88 + 17 * CGFloat(index)
                    RoundedRectangle(cornerRadius: width * (youtube ? 0.19 : 0.31), style: .continuous)
                        .stroke(ink.opacity(dark ? 0.17 : 0.115), lineWidth: 1.3)
                        .frame(width: width, height: width * (youtube ? 0.73 : 1))
                }
                .frame(width: 144, height: 144)
                .rotationEffect(.degrees(youtube ? -24 : 26))
                .offset(x: 30, y: -7)
                .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}

struct ServiceMark: View {
    let site: Site
    var body: some View {
        if site == .youtube {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(red: 1, green: 0.04, blue: 0.10))
                .frame(width: 44, height: 31)
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(lineWidth: 3.7)
                Circle().stroke(lineWidth: 3.5).frame(width: 16)
                Circle().frame(width: 4.4).offset(x: 10, y: -10)
            }
            .frame(width: 34, height: 34)
            .padding(2)
            .foregroundStyle(LinearGradient(colors: [.indigo, .purple, .pink, .orange, .yellow],
                                            startPoint: .topTrailing, endPoint: .bottomLeading))
        }
    }
}

extension Destination {
    var symbol: String {
        switch self {
        case .home: "eject.fill"
        case .youtube: "play.rectangle"
        case .instagram: "camera"
        case .subscriptions: "rectangle.stack"
        case .library: "play.square.stack"
        case .messages: "paperplane"
        case .explore: "safari"
        }
    }
}

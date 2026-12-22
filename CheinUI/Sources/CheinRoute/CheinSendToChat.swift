import SwiftUI
import CheinDesign

// u3 · 12-22: 发给朋友 from any lane's share sheet. The app root installs `cheinSendToChat`; the friend picker itself
// lives in L06Messages. Not for share buttons inside games: nothing from inside a game leaves the game.

/// The one item a share sheet hands to 发给朋友.
public struct CheinSendToChatRequest: Sendable, Equatable {
    public enum Kind: String, Sendable { case theme, event, club }

    public let kind: Kind
    /// The server id. A sample id never leaves the phone.
    public let id: String
    public let title: String
    public let line: String
    /// A bundled picture path or an https address.
    public let picture: String?
    public let link: String?

    public init(kind: Kind, id: String, title: String, line: String = "", picture: String? = nil, link: String? = nil) {
        self.kind = kind
        self.id = id
        self.title = title
        self.line = line
        self.picture = picture
        self.link = link
    }

    /// The friend can open what arrives: a theme goes as a card, an event or a club only as its name and link.
    public var opensForFriend: Bool { kind == .theme || link != nil }

    /// Plain positive digits, as the server issues them.
    public static func isServerID(_ raw: String) -> Bool {
        (1...18).contains(raw.utf8.count) && raw.utf8.first != 48 && raw.utf8.allSatisfy { (48...57).contains($0) }
    }
}

/// What the app root installs. `isReady` is asked each time a share sheet is drawn: signed in, with chats to read.
public struct CheinSendToChatAction: Sendable {
    public let isReady: @MainActor @Sendable () -> Bool
    public let open: @MainActor @Sendable (CheinSendToChatRequest) -> Void

    public init(isReady: @escaping @MainActor @Sendable () -> Bool,
                open: @escaping @MainActor @Sendable (CheinSendToChatRequest) -> Void) {
        self.isReady = isReady
        self.open = open
    }
}

private enum CheinSendToChatKey: EnvironmentKey {
    static let defaultValue: CheinSendToChatAction? = nil
}

extension EnvironmentValues {
    /// Nil where no app root is above the page (previews of one lane): the share sheet then has no 发给朋友.
    public var cheinSendToChat: CheinSendToChatAction? {
        get { self[CheinSendToChatKey.self] }
        set { self[CheinSendToChatKey.self] = newValue }
    }
}

/// 发给朋友 in a share sheet, beside `CheinShareTargets` and drawn like its tiles. Nothing is drawn without a request,
/// for an item a friend could not open, or while the picker could not show a chat.
public struct CheinShareFriendTarget: View {
    public static let label = CheinCopy(zh: "发给朋友", en: "Send to friend")

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSendToChat) private var sendToChat
    @State private var chosen = false

    private let request: CheinSendToChatRequest?
    private let close: () -> Void

    /// `close` closes the share sheet. The picker opens once this tile is off screen: the app root cannot present it
    /// while the page's own sheet is still up.
    public init(_ request: CheinSendToChatRequest?, close: @escaping () -> Void) {
        self.request = request
        self.close = close
    }

    public var body: some View {
        if let request, request.opensForFriend, let sendToChat, sendToChat.isReady() {
            Button {
                chosen = true
                close()
            } label: {
                tile
            }
            .buttonStyle(.plain)
            .onDisappear {
                guard chosen else { return }
                chosen = false
                Task { @MainActor in sendToChat.open(request) }
            }
        }
    }

    private var tile: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: "paperplane")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            Text(Self.label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

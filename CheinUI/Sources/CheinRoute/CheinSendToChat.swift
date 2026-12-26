import SwiftUI
import CheinDesign

// u3 · 12-22: 发给朋友 from any lane's share sheet. The app root installs `cheinSendToChat` with the friend picker of
// L06Messages; the page that showed the share sheet presents it (`cheinShareSheet`), so it also opens on a page inside
// a full-screen cover. Not for share buttons inside games: nothing from inside a game leaves the game.

/// The one item a share sheet hands to 发给朋友.
public struct CheinSendToChatRequest: Sendable, Equatable, Identifiable {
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
/// `picker` builds the friend picker for one request; it reports 已发送 and 链接已复制 through its second argument.
public struct CheinSendToChatAction: Sendable {
    public typealias Say = @MainActor (CheinCopy) -> Void

    public let isReady: @MainActor @Sendable () -> Bool
    public let picker: @MainActor @Sendable (CheinSendToChatRequest, @escaping Say) -> AnyView

    public init(isReady: @escaping @MainActor @Sendable () -> Bool,
                picker: @escaping @MainActor @Sendable (CheinSendToChatRequest, @escaping Say) -> AnyView) {
        self.isReady = isReady
        self.picker = picker
    }
}

/// From the share sheet to the picker: the choice waits while the share sheet closes, then the page opens the picker.
struct CheinSendToChatHandover: Equatable {
    private(set) var chosen: CheinSendToChatRequest?
    /// The request the picker is open for; the picker sets it back to nil.
    var open: CheinSendToChatRequest?

    mutating func choose(_ request: CheinSendToChatRequest) { chosen = request }

    mutating func shareSheetClosed() {
        guard let chosen else { return }
        self.chosen = nil
        open = chosen
    }
}

private enum CheinSendToChatKey: EnvironmentKey {
    static let defaultValue: CheinSendToChatAction? = nil
}

#if DEBUG
private struct CheinTapsSendToFriendKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// CheinHost pictures only: 发给朋友 taps itself, so a picture can show the picker over the page.
    public var cheinTapsSendToFriend: Bool {
        get { self[CheinTapsSendToFriendKey.self] }
        set { self[CheinTapsSendToFriendKey.self] = newValue }
    }
}

extension View {
    /// CheinHost pictures only: opens something over the page by itself. Presentations are not animated, because the
    /// picture is taken three seconds after launch.
    public func cheinOpensForPicture(_ open: @escaping @MainActor () -> Void) -> some View {
        task {
            #if os(iOS)
            UIView.setAnimationsEnabled(false)
            #endif
            try? await Task.sleep(for: .milliseconds(300))
            open()
        }
    }
}

extension CheinSendToChatRequest {
    /// The item of the picture states `share`, `menu` and `cover-share`; it is never sent.
    public static func picture(_ kind: Kind, title: String, line: String) -> CheinSendToChatRequest {
        CheinSendToChatRequest(kind: kind, id: "990101", title: title, line: line, link: "https://share.example/990101")
    }
}
#endif

private struct CheinChooseFriendKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (CheinSendToChatRequest) -> Void)? = nil
}

extension EnvironmentValues {
    /// Nil where no app root is above the page (previews of one lane): the share sheet then has no 发给朋友.
    public var cheinSendToChat: CheinSendToChatAction? {
        get { self[CheinSendToChatKey.self] }
        set { self[CheinSendToChatKey.self] = newValue }
    }

    /// Set inside a sheet shown by `cheinShareSheet`; without it nothing could open the picker, so the tile is left out.
    var cheinChooseFriend: (@MainActor @Sendable (CheinSendToChatRequest) -> Void)? {
        get { self[CheinChooseFriendKey.self] }
        set { self[CheinChooseFriendKey.self] = newValue }
    }
}

/// 发给朋友 in a share sheet, beside `CheinShareTargets` and drawn like its tiles. Nothing is drawn without a request,
/// for an item a friend could not open, or while the picker could not show a chat.
public struct CheinShareFriendTarget: View {
    public static let label = CheinCopy(zh: "发给朋友", en: "Send to friends")

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSendToChat) private var sendToChat
    @Environment(\.cheinChooseFriend) private var choose
    #if DEBUG
    @Environment(\.cheinTapsSendToFriend) private var tapsItself
    #endif

    private let request: CheinSendToChatRequest?
    private let close: () -> Void

    /// `close` closes the share sheet; the page opens the picker once that sheet is gone.
    public init(_ request: CheinSendToChatRequest?, close: @escaping () -> Void) {
        self.request = request
        self.close = close
    }

    public var body: some View {
        if let request, request.opensForFriend, let choose, let sendToChat, sendToChat.isReady() {
            Button {
                choose(request)
                close()
            } label: {
                tile
            }
            .buttonStyle(.plain)
            #if DEBUG
            .task {
                guard tapsItself else { return }
                try? await Task.sleep(for: .milliseconds(300))
                choose(request)
                close()
            }
            #endif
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

import SwiftUI
import CheinDesign
import CheinRoute

// u3 · 12-22 send-to-chat: the one modifier a page calls. Set `item` from the page's share button; nil closes.
//
//     @State private var sendItem: U3SendToChatItem?
//     Button { sendItem = U3SendToChatItem(kind: .theme, id: topicID, title: name, line: line,
//                                          picture: .asset("midlife-day.jpg"), link: CheinShareLink.link("t/\(topicID)")) } label: { … }
//     .u3SendToChat(item: $sendItem)
//
// Lanes that cannot import L06Messages show `CheinShareSheet` with `cheinShareSheet` (CheinRoute): that page presents
// the same picker, which the app root hands over once (CheinApp/U3SendToChatAppHost.swift).
// Share buttons inside games and on export pages keep their own sheet: nothing from inside a game leaves the game.

extension View {
    /// Presents 发给朋友 for `item` as a tall sheet; after a send it closes and 已发送 appears.
    public func u3SendToChat(item: Binding<U3SendToChatItem?>) -> some View {
        modifier(U3SendToChatPresenter(item: item))
    }
}

/// What the app root asks before a share sheet draws 发给朋友: signed in, with chats to read. Without it the picker
/// would show no people, so the item is left out.
@MainActor
public enum U3SendToChat {
    public static var isReady: Bool { U3SendToChatSource.resolve()?.isSignedIn == true }

    /// The picker for one item, without its presentation. `say` gets 已发送 and 链接已复制 for the page's toast.
    public static func picker(_ item: U3SendToChatItem, say: @escaping @MainActor (CheinCopy) -> Void) -> some View {
        U3SendToChatSheet(
            model: U3SendToChatModel(item: item, data: U3SendToChatSource.resolve()),
            onSent: { say(U3SendToChatCopy.sent) },
            onCopied: { say(CheinShareTargets.copied) }
        )
    }
}

struct U3SendToChatPresenter: ViewModifier {
    @Binding var item: U3SendToChatItem?
    @Environment(\.cheinLang) private var lang
    @State private var toasts: [CheinToast] = []

    func body(content: Content) -> some View {
        content
            .sheet(item: $item) { item in
                U3SendToChat.picker(item) { toasts.append(CheinToast(title: $0.text(lang), kind: .success)) }
                    .cheinPresentation(.tall)
            }
            // The kit toast (success haptic included). 打开聊天 on it needs an action slot in CheinToast (PR: Needs).
            .overlay(alignment: .top) {
                CheinToastStack(toasts: $toasts)
            }
    }
}

/// Live data when the app registered it; samples only while `CheinData.showsSample` allows them (never in Release); otherwise nil, and the sheet
/// shows only the system share targets (no people, nothing faked).
@MainActor
enum U3SendToChatSource {
    static func resolve() -> (any U3SendToChatData)? {
        if let live = CheinData.resolve((any U3SendToChatData).self) { return live }
        #if DEBUG
        if CheinData.showsSample("send-to-chat") { return U3SendToChatSampleData() }
        #endif
        return nil
    }
}

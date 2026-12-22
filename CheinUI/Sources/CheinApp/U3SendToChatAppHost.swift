import CheinRoute
import L06Messages
import SwiftUI

/// Every lane's share sheet reaches 发给朋友 (L06Messages) through `cheinSendToChat`. `CheinAppRoot` installs it inside
/// its language, so the picker reads the app's language.
struct U3SendToChatAppHost: ViewModifier {
    @State private var item: U3SendToChatItem?

    func body(content: Content) -> some View {
        content
            .environment(\.cheinSendToChat, CheinSendToChatAction(isReady: { U3SendToChat.isReady }, open: { request in
                item = Self.item(request)
            }))
            .u3SendToChat(item: $item)
    }

    static func item(_ request: CheinSendToChatRequest) -> U3SendToChatItem {
        let kind: U3SendToChatKind
        switch request.kind {
        case .theme: kind = .theme
        case .event: kind = .event
        case .club: kind = .club
        }
        return U3SendToChatItem(kind: kind, id: request.id, title: request.title, line: request.line,
                                picture: U3SendToChatPicture.parse(request.picture), link: request.link)
    }
}

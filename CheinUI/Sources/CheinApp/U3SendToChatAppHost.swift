import CheinRoute
import L06Messages
import SwiftUI

/// Every lane's share sheet reaches the friend picker (L06Messages) through `cheinSendToChat`. Only the builder is
/// installed here: the page with the share sheet presents the picker, also inside a full-screen cover.
struct U3SendToChatAppHost: ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.cheinSendToChat, Self.action)
    }

    static let action = CheinSendToChatAction(isReady: { U3SendToChat.isReady }, picker: { request, say in
        AnyView(U3SendToChat.picker(item(request), say: say))
    })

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

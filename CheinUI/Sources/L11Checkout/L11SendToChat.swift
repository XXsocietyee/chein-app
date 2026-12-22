import CheinRoute
import SwiftUI
import CheinDesign

// u3 · 12-22 connect: the live event pages (`activity-detail`, `official-detail`) hand the event to 发给朋友
// (`cheinSendToChat`, the app root's sheet). Only a server read reaches here: the preview pages keep `L11ShareTargets`.

enum L11SendToChat {
    /// The event's own inbound link (`pages/activity/detail/index?id=` / `pages/activity/official-detail/index?id=`).
    static func link(id: String, official: Bool) -> String? {
        guard let id = L11LiveIDs.valid(id) else { return nil }
        return CheinShareLink.link((official ? "pages/activity/official-detail/index?id=" : "pages/activity/detail/index?id=") + id)
    }

    static func request(_ activity: L11LiveActivity) -> CheinSendToChatRequest? {
        make(id: activity.id, title: activity.name, line: [activity.dateText, activity.place], cover: activity.coverURL, official: false)
    }

    static func request(_ event: L11LiveOfficialEvent) -> CheinSendToChatRequest? {
        make(id: event.id, title: event.title, line: [event.dateText, event.city], cover: event.coverURL, official: true)
    }

    private static func make(id: String, title: String, line: [String?], cover: String?, official: Bool) -> CheinSendToChatRequest? {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let id = L11LiveIDs.valid(id), !name.isEmpty else { return nil }
        let text = line.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: " · ")
        return CheinSendToChatRequest(kind: .event, id: id, title: name, line: text,
                                      picture: L11LiveCover.remote(cover)?.absoluteString, link: link(id: id, official: official))
    }
}

/// The share icon of a loaded live event; nothing without the app root's 发给朋友. No sheet of the page is open
/// while the toolbar is tapped, so the request goes at once.
struct L11LiveShareButton: View {
    let request: CheinSendToChatRequest?
    @Environment(\.cheinSendToChat) private var sendToChat
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let request, let sendToChat {
            L11GlassIcon(systemImage: "square.and.arrow.up", label: L11TextPair.text(lang, zh: "分享", en: "Share")) {
                sendToChat(request)
            }
        }
    }
}

import CheinDesign
import CheinRoute

/// What `topic-detail` hands to 发给朋友 (`CheinShareFriendTarget` in the theme's share sheet).
enum L17SendToChat {
    /// The theme's own public link, the form the app and the mini-program open; nil without a share base.
    static func link(serverID: Int) -> String? {
        guard serverID > 0 else { return nil }
        return CheinShareLink.link("pages/topic/index/index?id=\(serverID)")
    }

    static func request(serverID: Int, title: String, line: String, picture: String?) -> CheinSendToChatRequest? {
        guard serverID > 0, !title.isEmpty else { return nil }
        return CheinSendToChatRequest(kind: .theme, id: String(serverID), title: title, line: line, picture: picture,
                                      link: link(serverID: serverID))
    }
}

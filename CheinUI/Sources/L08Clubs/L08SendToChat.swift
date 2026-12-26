import CheinDesign
import CheinRoute
import Foundation

/// What `club-detail` hands to 发给朋友 (`CheinShareFriendTarget` in the club's share sheet).
enum L08SendToChat {
    /// The club's own public link, the form the app and the mini-program open; nil without a share base.
    static func link(clubID: String) -> String? {
        guard CheinSendToChatRequest.isServerID(clubID) else { return nil }
        return CheinShareLink.link("pages/club/detail/index?id=\(clubID)")
    }

    /// 城市 · 类型 · N 位成员 under the club's name.
    static func request(clubID: String, club: L08Club, picture: String?, lang: CheinLang) -> CheinSendToChatRequest? {
        let title = club.name.text(lang).trimmingCharacters(in: .whitespacesAndNewlines)
        guard CheinSendToChatRequest.isServerID(clubID), !title.isEmpty else { return nil }
        let members = club.members > 0 ? CheinCopy(zh: "\(club.members) 位成员", en: "\(cheinCount(club.members, "member", "members"))").text(lang) : ""
        let line = [club.city.text(lang), club.type.text(lang), members].filter { !$0.isEmpty }.joined(separator: " · ")
        return CheinSendToChatRequest(kind: .club, id: clubID, title: title, line: line, picture: picture, link: link(clubID: clubID))
    }
}

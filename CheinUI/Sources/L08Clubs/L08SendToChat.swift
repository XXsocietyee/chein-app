import Foundation
import CheinDesign
import CheinRoute

// u3 · 12-22 connect: what `club-detail` hands to 发给朋友 (`cheinSendToChat`, the app root's sheet).
// Only a live club (server id); a fixture club keeps `session.showShare` (a sample id never leaves the phone).

enum L08SendToChat {
    /// The club's own inbound link (`pages/club/detail/index?id=`).
    static func link(clubID: String) -> String? {
        guard isServerID(clubID) else { return nil }
        return CheinShareLink.link("pages/club/detail/index?id=\(clubID)")
    }

    /// kind club; `line` = 「城市 · 类型 · N 位成员」, `picture` = the cover the page shows (https or bundled).
    static func request(clubID: String, club: L08Club, picture: String?, lang: CheinLang) -> CheinSendToChatRequest? {
        let title = club.name.text(lang).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isServerID(clubID), !title.isEmpty else { return nil }
        let members = club.members > 0 ? CheinCopy(zh: "\(club.members) 位成员", en: "\(club.members) members").text(lang) : ""
        let line = [club.city.text(lang), club.type.text(lang), members].filter { !$0.isEmpty }.joined(separator: " · ")
        return CheinSendToChatRequest(kind: .club, id: clubID, title: title, line: line, picture: picture, link: link(clubID: clubID))
    }

    static func isServerID(_ raw: String) -> Bool {
        (1...19).contains(raw.utf8.count) && raw.utf8.first != 48 && raw.utf8.allSatisfy { (48...57).contains($0) }
    }
}

import Foundation
import CheinDesign
import CheinRoute

// u3 · 12-22 connect: what the theme pages hand to 发给朋友 (`cheinSendToChat`) and to 本局战报 (`journey-report`).
// Plain functions so the tests can read them without a view.

enum U3TopicConnect {
    /// The theme's own public link (the inbound link `pages/topic/index/index?id=`); nil without a share base or a server id.
    static func themeLink(serverID: Int) -> String? {
        guard serverID > 0 else { return nil }
        return CheinShareLink.link("pages/topic/index/index?id=\(serverID)")
    }

    /// kind theme with the server id. Nil for a sample or missing id (a sample id never leaves the phone).
    /// The record page passes only the theme, never the name of the ending.
    static func themeRequest(serverID: Int, title: String, line: String = "", picture: String?) -> CheinSendToChatRequest? {
        guard serverID > 0, !title.isEmpty else { return nil }
        return CheinSendToChatRequest(kind: .theme, id: String(serverID), title: title, line: line,
                                      picture: picture, link: themeLink(serverID: serverID))
    }

    /// A ⋯ menu is a system action sheet with no onDismiss: hand over once it has finished closing, so the
    /// app root's send sheet is not refused while the menu is still on screen.
    @MainActor static func afterMenu(_ step: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            step()
        }
    }

    /// `journey-report` params for one finished run (`JourneyReportAsk.paramKeys`: topicId, runId, activityId).
    /// Nil for an unfinished run or a missing id. `activityId` only when above 0.
    static func reportParams(topicID: Int, runID: Int, activityID: Int? = nil, unfinished: Bool) -> [String: String]? {
        guard !unfinished, topicID > 0, runID > 0 else { return nil }
        var params = ["topicId": String(topicID), "runId": String(runID)]
        if let activityID, activityID > 0 { params["activityId"] = String(activityID) }
        return params
    }
}

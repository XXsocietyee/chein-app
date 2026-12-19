import SwiftUI
import CheinDesign
import CheinRoute

/// Lane L04. Page order matches `Tests/L04PassportTests/Contract.swift`.
/// Titles and states come from the prototype registrations.
/// `roam-passport` is rewritten in `proto/pages/roam-journey/passport.js` before boot,
/// so its states are `normal`, `mist`, `loading`, `error`, `signed-out`.
public enum L04Passport {
    public static var pages: [CheinPageSpec] { basePages + (CheinFeature.v4Review1219 ? seasonPages : []) }

    static let basePages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "roam-passport",
            title: "漫游护照",
            states: ["normal", "mist", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "roam-history",
            title: "漫游记录",
            states: ["normal", "loading", "error", "partial", "empty", "in-progress", "signed-out"]
        ),
        CheinPageSpec(
            id: "roam-record",
            title: "本次漫游",
            states: [
                "normal", "loading", "error", "missing-param", "shared-loading", "gone",
                "share-open-error", "share-drawing", "share-no-track", "share-private",
                "share-nolink", "share-fail", "share-unmade", "share-denied"
            ]
        ),
        CheinPageSpec(
            id: "city-stamp",
            title: "今日城市签",
            states: [
                "cam", "normal", "sending", "print", "print-empty", "cam-denied",
                "album-denied", "mail-fail", "save-miss", "exchange-fail", "print-guard", "print-noimg"
            ]
        ),
        CheinPageSpec(
            id: "citynode-code",
            title: "核销码",
            states: ["normal", "loading", "error", "missing-param", "signed-out"]
        ),
        CheinPageSpec(
            id: "tools-monthly-recap",
            title: "月度回顾",
            states: ["normal", "loading", "empty", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "tools-goals",
            title: "探索目标",
            states: ["normal", "creating", "detail", "loading", "empty", "error", "pending", "signed-out"]
        ),
        CheinPageSpec(
            id: "tools-anniversary",
            title: "那年今日",
            states: ["normal", "loading", "empty", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "tools-export",
            title: "导出探索记录",
            states: [
                "normal", "prepared", "reading", "ready", "no-records", "error", "signed-out",
                "stale", "incomplete"
            ]
        )
    ]

    /// 季节印章 (owner review 12-19, prototype `proto/pages/bets-passport/passport.js`); Debug review build only.
    static let seasonPages: [CheinPageSpec] = [
        CheinPageSpec(id: "passport-sets", title: "季节印章", states: ["normal", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(
            id: "stamp-set",
            title: "冬季·老城",
            states: [
                "normal", "complete", "complete-hidden", "ended", "signed-out", "loading",
                "sheet-base", "sheet-merchant", "sheet-empty", "sheet-hidden", "sheet-hidden-found"
            ]
        ),
        CheinPageSpec(
            id: "stamp-earn",
            title: "盖章",
            states: ["locating", "normal", "scan", "earned", "merchant", "far", "already", "bad-code", "loc-denied"]
        ),
        CheinPageSpec(
            id: "set-reward",
            title: "集齐奖励",
            states: ["normal", "claim-gold", "locked", "claimed", "picked-up", "sold-out", "expired"]
        )
    ]
}

public struct L04PassportScreen: View {
    public let pageID: String
    public let state: String

    private let params: [String: String]

    public init(pageID: String, state: String, params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.params = params
    }

    public var body: some View {
        L04Host(pageID: pageID, state: state, params: params)
    }
}

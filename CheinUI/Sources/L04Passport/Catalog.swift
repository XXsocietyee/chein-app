import SwiftUI
import CheinDesign

/// Lane L04. Page order matches `Tests/L04PassportTests/Contract.swift`.
/// Titles and states come from the prototype registrations.
/// `roam-passport` is rewritten in `proto/pages/roam-journey/passport.js` before boot,
/// so its states are `normal`, `mist`, `loading`, `error`, `signed-out`.
public enum L04Passport {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "roam-passport",
            title: "漫游护照",
            states: ["normal", "mist", "loading", "error", "signed-out", "live"]
        ),
        CheinPageSpec(
            id: "roam-history",
            title: "漫游记录",
            states: ["normal", "loading", "error", "partial", "local", "empty", "in-progress", "signed-out", "more", "live"]
        ),
        CheinPageSpec(
            id: "roam-record",
            title: "本次漫游",
            states: [
                "normal", "loading", "error", "missing-param", "notfound", "shared-loading", "gone",
                "no-track", "server-fact", "no-places", "no-rewards",
                "share-open-error", "share-drawing", "share-no-track", "share-private",
                "share-nolink", "share-fail", "share-unmade", "share-denied",
                // ui-1 walk-share (proto zzzzz-ui1-walk-share.js `roam-record-share`): the 分享这次漫游 sheet over the record.
                "walk-share",
                // `@live` (DEBUG): the live record page with a scripted walk (L04LiveSample.swift).
                "live"
            ]
        ),
        CheinPageSpec(
            id: "city-stamp",
            title: "今日城市签",
            states: [
                "cam", "cam-denied", "cam-fail", "cam-full", "normal", "sending", "print", "print-empty",
                "album-denied", "mail-fail", "save-miss", "exchange-fail", "print-guard", "print-noimg"
            ]
        ),
        CheinPageSpec(
            id: "citynode-code",
            title: "核销码",
            // `live` (DEBUG): the live code page on a scripted code that arrives late (L04CityCodeData.swift).
            states: ["normal", "loading", "error", "error-issue", "error-qr", "error-ttl", "missing-param", "signed-out", "live"]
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
        ),
        // 季节印章 (proto bets-passport/passport.js, owner bet 1). Season stamps are Debug-only in v1 (owner
        // decision 52): live sessions show the unavailable state; samples only in previews and CheinHost.
        CheinPageSpec(
            id: "passport-sets",
            title: "季节印章",
            states: ["normal", "loading", "empty", "error", "signed-out"]
        ),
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
        #if DEBUG
        // `<page>@live`: the live page with scripted answers (PAGE-STANDARD "Pictures for 27"); never in Release.
        if state == "live" {
            L04LiveSampleRoot(pageID: pageID, params: params)
        } else {
            let _ = L04LiveSampleStore.reset()
            L04Host(pageID: pageID, state: state, params: params)
        }
        #else
        L04Host(pageID: pageID, state: state, params: params)
        #endif
    }
}

#if DEBUG
#Preview("漫游记录") { L04PassportScreen(pageID: "roam-history", state: "normal").preferredColorScheme(.dark) }
#Preview("本次漫游") { L04PassportScreen(pageID: "roam-record", state: "normal", params: ["ts": "s1"]).preferredColorScheme(.dark) }
#Preview("漫游护照") { L04PassportScreen(pageID: "roam-passport", state: "normal").preferredColorScheme(.dark) }
#endif

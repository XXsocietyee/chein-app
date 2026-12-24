import CheinDesign
import CheinRoute
import L19Games
import SwiftUI

public enum L20Play {
    /// Titles and states are the prototype page registrations. Do not invent ids.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "play-kit", title: "玩法", states: PlayKits.order),
        CheinPageSpec(id: "play-arrive", title: "到达核验", states: ["approaching", "in-range", "too-far", "weak-gps", "guard", "blocked", "appeal", "appeal-sent", "reverify", "rejected", "pending", "passed", "offline", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]),
        CheinPageSpec(id: "play-scan", title: "扫码到达", states: ["normal", "torch", "manual", "success", "invalid", "denied"]),
        CheinPageSpec(id: "play-proof", title: "拍照证明", states: ["consent", "capture", "scoring", "pass", "fail", "pending"]),
        CheinPageSpec(id: "play-lead", title: "领队台", states: ["leader", "not-started", "member", "broadcast", "verify", "settle", "settled"]),
        CheinPageSpec(id: "play-sensor", title: "体感小游戏", states: ["list", "compass", "shake", "quiet", "steps", "facedown", "tilt", "done", "denied"]),
        CheinPageSpec(id: "play-merchant", title: "商家", states: ["normal", "loading", "arrived", "photo", "done", "receipt-unknown", "supply-exited", "empty", "signed-out"]),
        CheinPageSpec(id: "play-circle", title: "自由探索", states: ["missing-param", "loading", "normal"]),
        CheinPageSpec(id: "play-hub", title: "开始漫游", states: ["normal", "active", "no-active", "loading", "signed-out"]),
        CheinPageSpec(id: "play-recap", title: "本局回顾", states: ["normal", "explore", "orient", "score", "monopoly"]),
        CheinPageSpec(id: "fe-play", title: "自由探索", states: ["pack", "dealt", "station", "station-done", "all-done", "empty", "expired", "loading", "offline", "signed-out"]),
        CheinPageSpec(id: "free-explore", title: "自由探索权益", states: ["normal", "loading", "catalog", "unsold", "reserve", "pending", "swap-pending", "review-pending", "empty", "error", "signed-out", "missing-param"]),
        CheinPageSpec(id: "poi-challenge", title: "地点挑战", states: [
            "photo", "quiz", "done", "repeat", "too-far", "loading", "error", "missing-param", "offline", "signed-out",
            "too-far-block", "offline-poi", "node-offline", "no-location", "unconfigured", "pending", "wrong",
            "photo-missing", "photo-addr", "photo-account", "photo-check",
            // `@live` (DEBUG): the live challenge on scripted answers that arrive late (L20PoiLiveSample.swift).
            "live"
        ]),
        CheinPageSpec(id: "playkit-holder", title: "玩法", states: ["normal"]),
        CheinPageSpec(id: "studio2-test", title: "试玩", states: ["gate", "walking", "game", "playing", "completed", "skipped", "report", "report-clean", "empty", "loading", "error", "signed-out"]),
        // proto topic-template/ar-3d.js (R2 rebuild zzz-r2-1219f-b.js; f-* import form zzzzz-forms-1219g).
        CheinPageSpec(id: "station-reveal", title: "显形", states: [
            "normal", "off", "marker", "privacy", "uploading", "converting", "review", "usdz", "heavy", "too-big",
            "approved", "rejected", "shared", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"
        ]),
        CheinPageSpec(id: "ar-reveal", title: "显形 · AR", states: ["normal", "plane-find", "plane-found", "plane-placed", "marker-find", "marker-tracked", "fallback"])
    ]

    /// L20 has prototype shop indexes, not authenticated activity, team or order IDs.
    /// `live`: the app registered `L20PlayData`, so play-circle and poi-challenge render natively with real data.
    /// `fixture` (QA-290, Debug `--fixture-world` only): every L20 page id renders its own native view; ids this lane
    /// does not own (roam-history, participation-list) keep going to the host.
    static func entry(for pageID: String, hosted: Bool, live: Bool = false, fixture: Bool = L19FixtureWorld.opensPages) -> String? {
        guard hosted else { return nil }
        if L19FixtureWorld.opensNative(hosted: hosted, fixture: fixture), ownPages.contains(pageID) { return nil }
        if live, pageID == "play-circle" || pageID == "poi-challenge" { return nil }
        switch pageID {
        case "play-arrive", "play-scan", "play-proof", "play-merchant": return "participation-list"
        case "play-lead": return "my-teams"
        case "play-circle", "poi-challenge", "roam-history", "participation-list": return pageID
        case "play-recap": return "roam-history"
        case "fe-play", "free-explore": return "order-list"
        // A real play starts from its ticket (开始游戏 carries the activity/topic scope); the hub's game cards and
        // run are sample content.
        case "play-hub": return CheinData.samplesAllowed ? nil : "ticket-wallet"
        default: return nil
        }
    }

    /// The native page for a borrowed id once it reads live data (`CheinSessionPage.nativeWhenLive`), through the app
    /// resolver. nil without a resolver (previews, tests) or for an id that still has only an old screen.
    @MainActor
    static func nativeEntry(_ entry: String) -> AnyView? {
        guard CheinSessionPage.nativeWhenLive.contains(entry) else { return nil }
        return CheinRoute.view(entry)
    }

    /// Pages that only script their result on the phone (practice kits, sensor games, the arrival and photo-proof
    /// walkthroughs): previews only. A real arrival goes through the L19 live run (server `/api/play/arrive`,
    /// the scan-entry scanner and `/api/play/checkin`).
    static let previewOnly: Set<String> = ["play-kit", "play-sensor", "play-arrive", "play-proof"]

    /// This lane's page ids.
    static let ownPages: Set<String> = Set(pages.map(\.id))

    /// The pages a live player sees (poi-challenge from the place page, play-circle by an old link, studio2-test from
    /// the story editor). Opened from the app's router inside its stack, they use the kit's frame: the system bar with
    /// its back and swipe, and every page they open is a real push. Previews keep the lane's own frame.
    static let kitFramed: Set<String> = ["poi-challenge", "play-circle", "studio2-test"]

    static func usesKitFrame(_ pageID: String, hosted: Bool, inStack: Bool) -> Bool {
        hosted && inStack && kitFramed.contains(pageID)
    }

    /// lane-back-1224: inside a stack every native L20 page opens the next one as a real push (`L20Session.framed`), so
    /// the system back and swipe pop one page and no drawn back stands beside the system one. A borrowed page
    /// (`entry` names another screen) and a host outside any stack (previews) still swap in place.
    static func pushesInStack(inStack: Bool, entry: String?) -> Bool {
        inStack && entry == nil
    }

    /// A layer drawn over a pushed page (dialog card, seal ceremony, fe-play station card) holds the edge swipe; native
    /// sheets hold it themselves.
    static func blocksSwipe(dialog: Bool, seal: Bool, hero: Bool) -> Bool {
        dialog || seal || hero
    }

    /// play-scan without the live scanner and checkin can only pretend to read a code.
    /// `hosted` + `fixture` (QA-290, Debug `--fixture-world` only): the preview-only pages render natively.
    @MainActor
    static func showsUnavailable(_ pageID: String, hosted: Bool = false, fixture: Bool = L19FixtureWorld.opensPages) -> Bool {
        guard !CheinData.samplesAllowed, !L19FixtureWorld.opensNative(hosted: hosted, fixture: fixture) else { return false }
        return previewOnly.contains(pageID) || (pageID == "play-scan" && CheinData.resolve(L20PlayData.self) == nil)
    }

    static func sensorState(_ state: String, hosted: Bool, completed: Bool) -> String {
        hosted && state == "done" && !completed ? "list" : state
    }

    /// `fixture` (QA-290, Debug `--fixture-world` only): the scan and photo kits run as local practice.
    static func needsStation(_ kit: String, hosted: Bool, fixture: Bool = L19FixtureWorld.opensPages) -> Bool {
        hosted && !L19FixtureWorld.opensNative(hosted: hosted, fixture: fixture) && (kit == "scan" || kit == "photo")
    }
}

public struct L20PlayHost: View {
    @StateObject private var session: L20Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinStackHost) private var stackHost
    @Environment(\.cheinPushedPage) private var pushedPage
    @Environment(\.dismiss) private var dismiss
    private let rootID: String

    public init(pageID: String = "play-hub", state: String = "normal", params: [String: String] = [:]) {
        self.init(pageID: pageID, state: state, params: params, log: nil)
    }

    /// `log`: the play records of the page that pushed this one (`L20PlayLog`), so a run started or finished on one
    /// page of the chain shows on the others, as it did when the pages swapped in place.
    init(pageID: String, state: String, params: [String: String], log: L20PlayLog?) {
        rootID = pageID
        #if DEBUG
        // `poi-challenge@live`: the live page on scripted answers (L20PoiLiveSample.swift); never in Release.
        let start = L20PoiLiveSample.prepare(pageID: pageID, state: state, params: params)
        _session = StateObject(wrappedValue: L20Session(pageID: pageID, state: start.state, params: start.params, log: log))
        #else
        _session = StateObject(wrappedValue: L20Session(pageID: pageID, state: state, params: params, log: log))
        #endif
    }

    @ViewBuilder public var body: some View {
        // Only where the router shows the native page (no redirect, no old screen).
        if L20Play.pushesInStack(inStack: stackHost != nil,
                                 entry: L20Play.entry(for: rootID, hosted: sessionPage != nil, live: CheinData.resolve(L20PlayData.self) != nil)) {
            pushing(kit: L20Play.usesKitFrame(rootID, hosted: sessionPage != nil, inStack: stackHost != nil))
        } else {
            swapped
        }
    }

    /// Inside a stack (lane-back-1224): the page sits on the app's stack under the system bar (back and swipe from the
    /// stack); what it opens is pushed on the same stack and pops one page at a time. `kit`: the kit's frame
    /// (`L20Play.kitFramed`, system title and toolbar); otherwise the page keeps its drawn row, without its back on a push.
    private func pushing(kit: Bool) -> some View {
        L20Router()
            .environmentObject(session)
            .environment(\.l20KitFrame, kit)
            // On a push the title and tool join the system back in the one bar (no drawn row under it).
            .environment(\.l20SystemBar, pushedPage && !kit)
            // The system bar shows the back on a pushed page; the page's own back steps aside (NATIVE-RULES R1).
            .environment(\.cheinSystemBack, pushedPage)
            .navigationDestination(item: $session.pushed) { [log = session.log] push in
                L20PushedPage(push: push, log: log) { [weak session] in session?.pushed = nil }
            }
            // A dialog, the seal or the station card over the page: the edge swipe must not pop the page under it.
            .cheinSystemSwipeBack(L20Play.blocksSwipe(dialog: session.dialog != nil, seal: session.seal != nil,
                                                      hero: session.heroID != nil && session.pageID == "fe-play") ? false : nil)
            .onAppear {
                session.framed = true
                let pop = localBack
                let dismiss = dismiss
                session.leave = {
                    MainActor.assumeIsolated {
                        if let pop { pop() } else { dismiss() }
                    }
                }
            }
    }

    @ViewBuilder private var swapped: some View {
        Group {
            // Gate the entire router: a direct broadcast link also seeds a sheet.
            if let entry = L20Play.entry(for: session.pageID, hosted: sessionPage != nil, live: CheinData.resolve(L20PlayData.self) != nil) {
                if let sessionPage, let path = CheinSessionPage.pathUnlessNative(for: entry) {
                    sessionPage(path)
                        .environment(\.cheinLocalBack, back.map { action in { @MainActor @Sendable in action() } })
                } else if let native = L20Play.nativeEntry(entry) {
                    // Wave 2: signed in with live data, the borrowed list (participation-list, my-teams, roam-history,
                    // order-list) is a native live page — open it instead of the old screen.
                    native
                        .environment(\.cheinLocalBack, back.map { action in { @MainActor @Sendable in action() } })
                } else {
                    StateBox(system: "link", title: "链接已失效", action: "返回") {
                        if let back { back() } else { session.back() }
                    }
                }
            } else {
                L20Router()
                    .environmentObject(session)
            }
        }
        .preference(key: CheinInnerNavigation.self, value: session.canGoBack)
        // Pages swap in place, so a system swipe would leave the whole lane; the back control pops one page.
        .cheinSystemSwipeBack(session.canGoBack ? false : nil)
    }

    private var back: (@MainActor @Sendable () -> Void)? {
        guard session.canGoBack else { return localBack }
        return { [weak session] in
            guard session?.canGoBack == true else { return }
            session?.back()
        }
    }
}

/// A page that a framed L20 page pushed: an L20 page in its own host (framed again when it is a live page), or another
/// lane's page through the app's router. The system back and swipe pop it; its own back runs `pop`.
private struct L20PushedPage: View {
    let push: L20Push
    let log: L20PlayLog
    let pop: @MainActor @Sendable () -> Void

    @ViewBuilder var body: some View {
        Group {
            if L20Play.ownPages.contains(push.pageID) {
                L20PlayHost(pageID: push.pageID, state: push.state, params: push.params, log: log)
            } else {
                CheinRoutedPage(id: push.pageID, state: push.state, params: push.params) {
                    StateBox(system: "link", title: "链接已失效", action: "返回") { pop() }
                }
            }
        }
        .environment(\.cheinLocalBack, pop)
        .environment(\.cheinPushedPage, true)
    }
}

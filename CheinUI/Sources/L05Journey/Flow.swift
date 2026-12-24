import CheinRoute
import SwiftUI
import CheinDesign

struct L05Frame: Identifiable {
    let id = UUID()
    var pageID: String
    var state: String
    var params: [String: String] = [:]

    /// `"template-detail?id=t2"` → id + params (the prototype's `data-push` + `data-params`).
    static func parse(_ raw: String) -> (id: String, params: [String: String]) {
        let parts = raw.split(separator: "?", maxSplits: 1).map(String.init)
        guard let id = parts.first else { return (raw, [:]) }
        var params: [String: String] = [:]
        if parts.count > 1 {
            for pair in parts[1].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
                if kv.count == 2 { params[kv[0]] = kv[1] }
            }
        }
        return (id, params)
    }
}

// Verified invite tokens, owned badge images and run scopes belong to the native
// session. Neither a prototype state nor a card index authorizes a real action.
enum L05Entry: Equatable {
    case local, session(String), missing(String)

    @MainActor static func resolve(_ id: String, hosted: Bool) -> Self {
        guard hosted else { return .local }
        // With live data (L05JourneyData) these pages read the session themselves; the 3D badge opens only
        // for a badge of the live wall the player just loaded.
        let live = CheinData.resolve(L05JourneyData.self) != nil
        // journey-xmas-city opens from the live city grid with a catalogue city id (never from a link's params).
        if live && (id == "journey-xmas" || id == "journey-xmas-city" || id == "p3-badge-wall") { return .local }
        if live && id == "p3-badge-3d" && !L05JourneyLiveCache.badges.isEmpty { return .local }
        // ui-1 live-report: with the report provider the new 本局战报 page reads the run itself (its own
        // missing-param / signed-out states cover a link without ids or a signed-out account).
        if id == "journey-report" && CheinData.resolve(JourneyReportData.self) != nil { return .local }
        // batch 28: with the invite provider journey-landing is the live page. It takes the link's values from the
        // app's one-time hand-over when it opens; without one (no link, another account) it shows 链接已失效 itself.
        if id == "journey-landing" && CheinData.resolve(L05JourneyInviteData.self) != nil { return .local }
        // batch 28: with the seats provider journey-seats is the live lobby. It reads `registrationId` (digits) from its
        // own params; without one it shows 链接已失效 itself.
        if id == "journey-seats" && CheinData.resolve(L05JourneySeatsData.self) != nil { return .local }
        // batch 28: with the settle provider journey-settle is the live page. It reads the run of its own link ids;
        // a link without them shows 链接已失效 itself, a signed-out account 登录后查看结算.
        if id == "journey-settle" && CheinData.resolve(L05JourneySettleData.self) != nil { return .local }
        switch id {
        case "journey-landing", "journey-report", "journey-seats", "journey-settle", "p3-badge-3d":
            return .missing("missing-param")
        case "journey-xmas-city":
            return .missing("notfound")
        case "journey-xmas", "p3-badge-wall":
            return .session(id)
        // order-list (from the seats page's 查看我的订单) is L13's page: it goes through the central router
        // (`L05ExternalPage` → `CheinRoutedPage`), which opens the native list once live data is registered and
        // the same old screen as before otherwise — never a direct bridge from this lane.
        default:
            return .local
        }
    }
}

public struct L05JourneyFlow: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @State private var stack: [L05Frame]
    @State private var cityID: String
    @State private var badgeIndex: Int
    @State private var toast: CheinCopy?

    /// `params`: the root page's link params. Only `journey-report` (`JourneyReportAsk.paramKeys`), `journey-seats`
    /// (`L05SeatsAsk.paramKeys`) and `journey-settle` (`JourneySettleAsk.paramKeys`, digits only) read them.
    public init(pageID: String, state: String = "normal", cityID: String = "sh", badgeIndex: Int = 0, params: [String: String] = [:]) {
        var start = state
        var link = params
        #if DEBUG
        // `<page>@live` (CheinHost / previews): the real live view with scripted answers (`L05LiveSample`).
        if MainActor.assumeIsolated({ L05LiveSample.isLive(pageID: pageID, state: state) || L05LiveSample.isSettleLive(pageID: pageID, state: state) }) {
            start = MainActor.assumeIsolated { L05LiveSample.start(pageID: pageID, state: state) }
            if pageID == "journey-report" && start != state { link = L05LiveSample.reportParams }
            if pageID == "journey-seats" && start != state { link = L05LiveSample.seatsParams(state: state) }
            if pageID == "journey-settle" { link = L05LiveSample.settleParams }
        }
        #endif
        _stack = State(initialValue: [L05Frame(pageID: pageID, state: start, params: Self.rootParams(pageID, link))])
        _cityID = State(initialValue: cityID)
        _badgeIndex = State(initialValue: badgeIndex)
    }

    /// The root page's link params: only the keys its page reads (journey-report's and journey-settle's run,
    /// journey-seats' registration).
    static func rootParams(_ pageID: String, _ link: [String: String]) -> [String: String] {
        switch pageID {
        case "journey-report": JourneyReportAsk.params(link)
        case "journey-seats": L05SeatsAsk.params(link)
        case "journey-settle": JourneySettleAsk.params(link)
        default: [:]
        }
    }

    public var body: some View {
        // Each frame above the first is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            if let root = stack.first { framed(root, index: 0) }
        } destination: { push in
            L05PushedFrame(push: push, stack: $stack) { index, frame in framed(frame, index: index) }
        }
        .preference(key: CheinInnerNavigation.self, value: stack.count > 1)
        .l05Toast($toast)
    }

    /// The frames above the first, as the lane path; a system pop drops those frames.
    private var pushes: Binding<[L05Push]> {
        let stack = $stack
        return Binding(
            get: { stack.wrappedValue.dropFirst().map { L05Push(id: $0.id) } },
            set: { next in
                let kept: Set<UUID> = Set(next.map(\.id))
                let left: [L05Frame] = stack.wrappedValue.enumerated().filter { $0.offset == 0 || kept.contains($0.element.id) }.map(\.element)
                if left.count != stack.wrappedValue.count { stack.wrappedValue = left }
            }
        )
    }

    private func framed(_ frame: L05Frame, index: Int) -> some View {
        page(frame.pageID, params: frame.params, state: binding(index, frame), root: index == 0)
            .environment(\.l05, bridge(isRoot: index == 0))
    }

    private func bridge(isRoot: Bool) -> L05Bridge {
        L05Bridge(
            open: { raw in
                let link = L05Frame.parse(CheinLink.to(raw))
                stack.append(L05Frame(pageID: link.id, state: "normal", params: link.params))
            },
            back: {
                guard stack.count > 1 else {
                    if isRoot {
                        if let localBack { localBack() } else { CheinRoute.exitRoute() }
                    }
                    return
                }
                stack.removeLast()
            },
            swap: { raw in
                let link = L05Frame.parse(CheinLink.to(raw))
                let last = stack.count - 1
                guard stack[last].pageID != link.id else { return }
                stack[last].pageID = link.id
                stack[last].params = link.params
                stack[last].state = "normal"
            },
            cityID: cityID,
            badgeIndex: badgeIndex,
            chooseCity: { cityID = $0 },
            chooseBadge: { badgeIndex = $0 },
            notice: { toast = $0 },
            isRoot: isRoot,
            pushed: !isRoot
        )
    }

    private func binding(_ index: Int, _ frame: L05Frame) -> Binding<String> {
        Binding(
            get: {
                guard stack.indices.contains(index), stack[index].id == frame.id else { return frame.state }
                return stack[index].state
            },
            set: { value in
                guard stack.indices.contains(index), stack[index].id == frame.id,
                      stack[index].pageID == frame.pageID else { return }
                stack[index].state = value
            }
        )
    }

    @ViewBuilder
    private func page(_ id: String, params: [String: String], state: Binding<String>, root: Bool) -> some View {
        switch L05Entry.resolve(id, hosted: sessionPage != nil) {
        case .session(let key):
            if let sessionPage, let path = CheinSessionPage.path(for: key) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, { bridge(isRoot: root).back() })
            } else {
                CheinBackButton { bridge(isRoot: root).back() }
            }
        case .missing(let reason):
            localPage(id, params: [:], state: .constant(reason))
        case .local:
            localPage(id, params: params, state: state)
        }
    }

    @ViewBuilder
    private func localPage(_ id: String, params: [String: String], state: Binding<String>) -> some View {
        switch id {
        case "journey-report": JourneyReportPage(state: state, params: JourneyReportAsk.params(params))
        case "journey-landing":
            if let invite = CheinData.resolve(L05JourneyInviteData.self) {
                JourneyLandingLivePage(provider: invite)
            } else {
                JourneyLandingPage(state: state)
            }
        case "journey-seats":
            if let seats = CheinData.resolve(L05JourneySeatsData.self) {
                JourneySeatsLivePage(provider: seats, registrationID: L05SeatsAsk.registration(params))
            } else {
                JourneySeatsPage(state: state)
            }
        case "journey-promo": JourneyPromoPage(state: state)
        case "journey-settle":
            if let settle = CheinData.resolve(L05JourneySettleData.self) {
                JourneySettleLivePage(provider: settle, ask: JourneySettleAsk.from(params), start: JourneySettleLivePage.Step.start(state.wrappedValue))
            } else {
                JourneySettlePage(state: state)
            }
        case "journey-xmas": JourneyXmasPage(state: state)
        case "journey-xmas-city": JourneyXmasCityPage(state: state)
        case "p3-badge-wall": BadgeWallPage(state: state)
        case "p3-badge-3d": Badge3DPage(state: state)
        case "p3-stamp-album": StampAlbumPage(state: state)
        case "p3-stamp-camera": StampCameraPage(state: state)
        case "p3-object-cards": ObjectCardsPage(state: state)
        case "game-recap": GameRecapCover(state: state)
        case "crew-diary": CrewDiaryPage(state: state)
        case "quest-cert": QuestCertView(state: state, params: params)
        default: L05ExternalPage(pageID: id, params: params)
        }
    }
}

struct L05ExternalPage: View {
    let pageID: String
    var params: [String: String] = [:]

    var body: some View {
        CheinRoutedPage(id: pageID, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        L05Screen(title: L05Outside.title(pageID)) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05Text(
                    copy: CheinCopy(zh: "此页面暂不可用", en: "This page isn't available"),
                    style: .title3,
                    weight: .semibold
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            Spacer(minLength: 0)
        }
    }
}

#Preview("Report") {
    L05JourneyFlow(pageID: "journey-report")
}

#Preview("Invite") {
    L05JourneyFlow(pageID: "journey-landing", state: "claimed")
}

#Preview("Christmas") {
    L05JourneyFlow(pageID: "journey-xmas")
}

#Preview("Album") {
    L05JourneyFlow(pageID: "p3-badge-wall")
}

struct L05Push: Hashable {
    let id: UUID
}

/// A pushed frame, read live from the lane's stack so a swap or state change re-renders it in place.
private struct L05PushedFrame<Content: View>: View {
    let push: L05Push
    @Binding var stack: [L05Frame]
    let content: (Int, L05Frame) -> Content

    var body: some View {
        if let index = stack.firstIndex(where: { $0.id == push.id }) {
            content(index, stack[index])
        }
    }
}

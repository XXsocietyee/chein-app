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
    @State private var drag: CGFloat = 0
    @State private var swiping = false
    @State private var finishing = false
    @State private var popTask: Task<Void, Never>?
    @State private var snapIn = false
    @State private var snapTick = 0

    public init(pageID: String, state: String = "normal", cityID: String = "sh", badgeIndex: Int = 0) {
        _stack = State(initialValue: [L05Frame(pageID: pageID, state: state)])
        _cityID = State(initialValue: cityID)
        _badgeIndex = State(initialValue: badgeIndex)
    }

    public var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack {
                ForEach(Array(stack.enumerated()), id: \.element.id) { index, frame in
                    page(frame.pageID, params: frame.params, state: binding(index, frame), root: index == 0)
                        .environment(\.l05, bridge(isRoot: index == 0))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .offset(x: travel(index: index, width: width))
                        .zIndex(Double(index))
                        .allowsHitTesting(index == stack.count - 1)
                        .accessibilityHidden(index != stack.count - 1)
                        .transition(.move(edge: .trailing))
                }
            }
            .preference(key: CheinInnerNavigation.self, value: stack.count > 1)
            .simultaneousGesture(backSwipe(width: width))
            .cheinHaptic(.selection, trigger: snapTick)
        }
        .l05Toast($toast)
    }

    private func bridge(isRoot: Bool) -> L05Bridge {
        L05Bridge(
            open: { raw in
                let link = L05Frame.parse(CheinLink.to(raw))
                withAnimation(CheinMotion.push) {
                    stack.append(L05Frame(pageID: link.id, state: "normal", params: link.params))
                }
            },
            back: {
                guard !swiping else { return }
                popTask?.cancel()
                guard stack.count > 1 else {
                    if isRoot {
                        if let localBack { localBack() } else { CheinRoute.exitRoute() }
                    }
                    return
                }
                withAnimation(CheinMotion.swipeBackFinish) { stack.removeLast() }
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
            isRoot: isRoot
        )
    }

    private func travel(index: Int, width: CGFloat) -> CGFloat {
        let last = stack.count - 1
        if index == last { return drag }
        if index == last - 1 {
            let progress = min(1, max(0, drag / width))
            return -width * 0.3 * (1 - progress)
        }
        return -width
    }

    private func backSwipe(width: CGFloat) -> some Gesture {
        let limit = max(width, 1)
        return DragGesture(minimumDistance: 18, coordinateSpace: .local)
            .onChanged { value in
                guard stack.count > 1 else { return }
                if !swiping {
                    let horizontal = value.translation.width > 12 && abs(value.translation.width) > abs(value.translation.height)
                    guard value.startLocation.x < CheinSpace.side + CheinRadius.s, horizontal else { return }
                    swiping = true
                }
                popTask?.cancel()
                finishing = false
                let inside = value.translation.width > limit * 0.5
                if inside && !snapIn {
                    snapIn = true
                    snapTick += 1
                } else if !inside {
                    snapIn = false
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    drag = L05Feel.resist(value.translation.width, range: 0...limit)
                }
            }
            .onEnded { value in
                guard swiping else { return }
                swiping = false
                snapIn = false
                let velocity = value.velocity.width
                if value.predictedEndTranslation.width > limit * 0.5 {
                    finishing = true
                    withAnimation(L05Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)) { drag = limit }
                    popTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 340_000_000)
                        guard !Task.isCancelled else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            if stack.count > 1 { stack.removeLast() }
                            drag = 0
                            finishing = false
                        }
                    }
                } else {
                    withAnimation(L05Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)) { drag = 0 }
                }
            }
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
        case "journey-report": JourneyReportPage(state: state)
        case "journey-landing": JourneyLandingPage(state: state)
        case "journey-seats": JourneySeatsPage(state: state)
        case "journey-promo": JourneyPromoPage(state: state)
        case "journey-settle": JourneySettlePage(state: state)
        case "journey-xmas": JourneyXmasPage(state: state)
        case "journey-xmas-city": JourneyXmasCityPage(state: state)
        case "p3-badge-wall": BadgeWallPage(state: state)
        case "p3-badge-3d": Badge3DPage(state: state)
        case "p3-stamp-album": StampAlbumPage(state: state)
        case "p3-stamp-camera": StampCameraPage(state: state)
        case "p3-object-cards": ObjectCardsPage(state: state)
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
                    copy: CheinCopy(zh: "已打开这一页", en: "This page is open"),
                    style: .title3,
                    weight: .semibold
                )
                L05Text(
                    copy: CheinCopy(zh: "它属于别的分区，从这里返回。", en: "It lives in another section. Go back from here."),
                    style: .body,
                    color: CheinColor.textSecondary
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

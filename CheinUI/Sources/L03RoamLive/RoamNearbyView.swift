import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
import MapKit

enum NearbySheet: Identifiable {
    case team(String), range, style, pin(String), apply(String), fail(String)
    var id: String {
        switch self {
        case .team(let id): "team-\(id)"
        case .range: "range"
        case .style: "style"
        case .pin(let id): "pin-\(id)"
        case .apply(let id): "apply-\(id)"
        case .fail(let id): "fail-\(id)"
        }
    }
    /// The team a team or apply sheet draws from the read.
    var teamID: String? {
        switch self {
        case .team(let id), .apply(let id): id
        case .range, .style, .pin, .fail: nil
        }
    }
}

struct RoamNearbyPage: View {
    var state: String
    var isRoot: Bool
    /// lane-back-1224: this lane was pushed by another lane (the frame), so the first page can be swiped back too.
    @Environment(\.cheinPushedPage) private var pushed
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode: String?
    @State private var filter = 0
    @State private var range = 1
    @State private var style = 0
    @State private var sheet: NearbySheet?
    @State private var joining = false
    @State private var applyNote = ""
    @State private var agreeing = false
    @State private var menu: L03Menu?
    @State private var confirm: L03Confirm?
    @State private var zoomTarget: String?
    private var zoomPlace: Bool { zoomTarget == "poi-detail" }
    private var zoomActivity: Bool { zoomTarget == "activity-detail" }
    @State private var panelDrag: CGFloat = 0
    @State private var dragging = false
    @State private var snapTaps = 0
    @State private var releaseV: CGFloat = 0
    @State private var dockIn = false
    @State private var dockGave = false
    /// Live teams around the search point (nil = sample data: previews, CheinHost, tests).
    @State private var live: L03LiveNearby?
    /// QA-194: why the live read failed, shown inside the error box (a toast there covered the error text).
    @State private var failureReason: String?
    @State private var liveSeq = 0
    @State private var liveStarted = false
    /// The place card (prototype `poi*` state) while it is open; nil = closed.
    @State private var placeStage: String?
    @State private var placeGame = false
    @State private var placeDetent: PresentationDetent = .medium
    /// The fallback viewfinder (`cam` / `cam-full`) where there is no camera; nil = closed.
    @State private var camStage: String?
    @State private var cameraOpen = false
    /// Sample teams' join state (prototype `team-*`); live teams use their server status.
    @State private var sampleJoin: [String: String] = [:]
    /// The strip lists every sample result behind the `cam` / `fail` states.
    @State private var stripAll = false
    @State private var withdrawing = false
    @State private var appliedState: String?

    private var shown: String { mode ?? state }
    private var isLive: Bool { L03Wire.data != nil }
    /// Radius per range option (1 km · 3 km · 5 km · 全城 = the 20 km team read cap).
    private static let radii: [Int] = [1000, 3000, 5000, 20000]
    private var teams: [L03Team] {
        guard let live else { return isLive ? [] : L03Data.teams }
        return live.teams.map { L03NearbyLive.team($0, around: live) }
    }
    private func liveTeam(_ id: String) -> L03LiveTeam? { live?.teams.first { $0.id == id } }
    /// The activity 去买这场的票 / 去买票 open for team `id`: the live team's own (nil hides the button), the sample's
    /// `a1` in previews (the same sample activity the team pages open).
    private func ticketActivity(_ id: String) -> String? {
        L03NearbyTicket.activity(isLive: isLive, live: liveTeam(id))
    }
    /// Each live team's own coordinate (the first team with an id wins, as `liveTeam`).
    private var liveTeamCoordinates: [String: CLLocationCoordinate2D] {
        var out: [String: CLLocationCoordinate2D] = [:]
        for team in live?.teams ?? [] where out[team.id] == nil {
            if let lat = team.latitude, let lng = team.longitude { out[team.id] = CLLocationCoordinate2D(latitude: lat, longitude: lng) }
        }
        return out
    }
    /// The map centre: the live search point, else the lane's sample city centre (previews, CheinHost, tests).
    private var nearbyArea: CLLocationCoordinate2D {
        if let live { return CLLocationCoordinate2D(latitude: live.latitude, longitude: live.longitude) }
        return L03NearbyMap.sampleCentre
    }
    private var nearbyRadius: Double {
        if let live, live.radiusMeters > 0 { return Double(live.radiusMeters) }
        // `wide`: 全部距离, the zoomed-out map.
        if shown == "wide" { return 30_000 }
        return Double(Self.radii[min(max(range, 0), Self.radii.count - 1)])
    }
    private var expanded: Bool { shown == "list" || shown == "list-empty" }
    /// Leader docks use the tall height; only `list` flips the grabber label.
    private var tallDock: Bool { expanded || shown == "leader" || shown == "leader-empty" }
    private var showTeams: Bool { shown == "normal" || shown == "list" }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                // R4 reference: a real street map (MapKit), not the drawn fog city.
                L03NearbyMap(
                    area: nearbyArea,
                    radiusMeters: nearbyRadius,
                    // The empty strip (prototype `normal`) leaves the map empty around the viewer.
                    pins: isLive || (usesStrip && stripTeams.isEmpty) ? [] : ["p1", "p2", "p6"].map(L03Data.poi),
                    showDot: shown != "no-permission" && shown != "signed-out",
                    systemDot: isLive,
                    teams: usesStrip ? stripTeams : (showTeams ? teams : []),
                    liveCoordinates: liveTeamCoordinates,
                    onPin: { _ in openPlace(game: false, stage: "poi") },
                    onTeam: { sheet = .team($0.id) }
                )
                // O6: the dock drag changes this page's state every frame; the map (and every annotation) only
                // re-renders when what it draws changes.
                .equatable()
                .ignoresSafeArea()
                // QA-194: the street map is light; a short scrim under the status bar keeps the (player-dark) status bar
                // and the back control legible over it.
                LinearGradient(colors: [CheinColor.ground.opacity(0.72), CheinColor.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.safeAreaInsets.top + CheinHit.minimum + CheinSpace.cardGap)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                if shown == "filter" || shown == "filter-shop" {
                    Button { mode = "normal" } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .ignoresSafeArea()
                    .accessibilityLabel(L03NearbyStateCopy.foldOptions.text(lang))
                }
                VStack(spacing: CheinSpace.cardGap) {
                    // R4 reference: the filter row sits directly under the back control.
                    Color.clear.frame(height: CheinHit.minimum - CheinSpace.cardGap)
                    topRow
                        .opacity(placeStage == nil ? 1 : 0)
                        .allowsHitTesting(placeStage == nil)
                    if shown == "filter" || shown == "filter-shop" {
                        HStack {
                            filterDropdown
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    if shown == "no-permission" {
                        L03Banner(text: L03Text.needNearby.text(lang), actionTitle: L03Text.turnOn.text(lang)) {
                            confirm = L03Confirm(title: L03Text.allowTitle, message: nil, confirm: L03Text.allow, destructive: false) {
                                if let data = L03Wire.data {
                                    Task {
                                        // Allowed but without a fix: the read has its own fallback point and says so.
                                        let located = await data.requestLocation()
                                        if located || data.locationAllowed { await loadLive() }
                                    }
                                } else {
                                    mode = "normal"
                                }
                            }
                        }
                    }
                    if shown == "error" {
                        // Reference roam-nearby@error: one dark card under the filters, the map stays clear below.
                        VStack(spacing: CheinSpace.cardGap) {
                            Text(L03Text.nearbyFail.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .l03Fit()
                            CheinButton(L03Text.retry.text(lang)) {
                                if isLive {
                                    Task { await loadLive() }
                                } else {
                                    mode = "loading"
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity)
                        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Spacer(minLength: 0)
                    if shown == "loading" || shown == "error" {
                        // Reference roam-nearby@loading / @error: no dock, only the 附近 corner pill over the map.
                        corners
                            .task(id: mode) {
                                // Live reads leave `loading` themselves.
                                guard mode == "loading", !isLive else { return }
                                try? await Task.sleep(for: .milliseconds(700))
                                guard !Task.isCancelled, mode == "loading" else { return }
                                mode = "normal"
                            }
                    } else if usesStrip {
                        // `.xcxn-corners` + `.xcxn-strip`: range / style / my teams over the result strip.
                        corners
                        strip
                    } else if isLive && shown == "no-permission" {
                        // Live: nothing was read yet, so no dock with an empty list; the banner above has the one action.
                        EmptyView()
                    } else if usesStatusCard {
                        // QA-194: a status box (重试 / 登录 / 返回) is sized to its content, so its pill is never cut off
                        // by the 40 % dock once the failure reason adds a line; it scrolls only if it can't fit at all.
                        ViewThatFits(in: .vertical) {
                            statusCard
                            ScrollView { statusCard }
                                .scrollBounceBehavior(.basedOnSize)
                        }
                    } else {
                        panel
                            .frame(maxHeight: panelHeight(geo.size.height), alignment: .top)
                            .animation(dragging || reduceMotion ? nil : dockMotion, value: tallDock)
                            .animation(dragging || reduceMotion ? nil : dockMotion, value: panelDrag)
                    }
                }
                navBar
            }
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed))
        .overlay {
            // Team, fail and picker sheets open at medium; the apply form is tall.
            L03SheetStack(items: sheet.map { [$0] } ?? [], tall: { $0.id.hasPrefix("apply") }, onPop: { sheet = nil }) { item in
                sheetBody(item)
            } above: {
                if let menu {
                    L03PopMenuBox(menu: menu) { self.menu = nil }
                }
                if let confirm {
                    L03ConfirmBox(confirm: confirm) { self.confirm = nil }
                }
            }
        }
        .overlay(alignment: .top) {
            if let camStage {
                viewfinder(full: camStage == "cam-full")
            }
        }
        .sheet(isPresented: Binding(get: { placeStage != nil }, set: { if !$0 { placeStage = nil } })) {
            L03SheetNav {
                L03NearbyPlaceCard(
                    place: L03NearbyPlace.sample,
                    stage: placeStage ?? "poi",
                    game: placeGame,
                    hint: isLive && !(L03Wire.data?.locationAllowed ?? true),
                    onStage: { setPlace($0) },
                    onGoHere: { placeStage = nil },
                    onStart: startChallenge,
                    onNavigate: {
                        placeStage = nil
                        chrome.maps(for: L03NearbyPlace.sample.name.text(lang), address: L03NearbyPlace.sample.address.text(lang), lang: lang)
                    },
                    say: { chrome.say($0, lang) },
                    onClose: { placeStage = nil }
                )
            }
            .modifier(L03NearbyPlaceDetents(selection: $placeDetent))
        }
        .cheinCover(isPresented: $cameraOpen, showsClose: false, onDismiss: { openPlace(game: true, stage: "poi-game") }) {
            L03NearbyCameraScreen { _ in cameraOpen = false }
        }
        .onChange(of: placeDetent) { _, detent in
            guard let stage = placeStage else { return }
            let front = stage == "poi" || stage == "poi-back"
            if detent == .large && front { placeStage = placeGame ? "poi-game" : "poi-expand" }
            if detent == .medium && !front { placeStage = "poi-back" }
        }
        .cheinHaptic(.selection, trigger: filter)
        .cheinHaptic(.light, trigger: snapTaps)
        .onChange(of: state) { _, _ in
            mode = nil
            zoomTarget = nil
        }
        .task(id: state) {
            // Sheet, card and camera states open their surface once the page is on screen.
            guard appliedState != state else { return }
            appliedState = state
            openFromState(state)
        }
        .onChange(of: filter) { _, _ in zoomTarget = nil }
        .onChange(of: sheet?.id) { _, _ in zoomTarget = nil }
        .onDisappear {
            if mode == "loading", !isLive { mode = nil }
            zoomTarget = nil
        }
        .task {
            // Runs again when the page comes back on screen: a read that was cut off by leaving, and the sign-in box
            // after 登录, are read then.
            guard isLive, let data = L03Wire.data else { return }
            guard !liveStarted || L03NearbyRule.readsOnReturn(mode: mode, signedIn: data.isSignedIn) else { return }
            liveStarted = true
            if state == "leader" || state == "leader-empty" { return }
            await loadLive()
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from Settings with the location allowed.
            guard phase == .active, isLive, mode == "no-permission", L03Wire.data?.locationAllowed == true else { return }
            Task { await loadLive() }
        }
    }

    /// Gate (sign-in, location) first, then `GET /api/team/nearby` around the viewer at the picked radius.
    private func loadLive() async {
        guard let data = L03Wire.data else { return }
        switch data.nearbyGate() {
        case .signedOut:
            mode = "signed-out"
            return
        case .noLocation:
            mode = "no-permission"
            return
        case .ready:
            break
        }
        liveSeq += 1
        let seq = liveSeq
        failureReason = nil
        mode = "loading"
        let radius = Self.radii[min(max(range, 0), Self.radii.count - 1)]
        let result: CheinLoad<L03LiveNearby> = await data.nearbyTeams(radiusMeters: radius)
        guard seq == liveSeq else { return }
        switch result {
        case .loading:
            mode = L03CutRead.mode(left: Task.isCancelled)
        case .loaded(let value):
            live = value
            mode = value.teams.isEmpty ? "empty" : "normal"
            // The team of the open sheet is no longer in the answer: an empty sheet would stay behind.
            if let id = sheet?.teamID, liveTeam(id) == nil { sheet = nil }
            if let hint = value.locationHint, !hint.isEmpty { chrome.say(hint) }
        case .empty:
            live = nil
            mode = "empty"
        case .failed(let message):
            // QA-172: the reason the read did not run or failed (sign-in, account, availability), never a silent failure.
            // QA-194: it is the error box's detail line, not a toast laid over the box.
            failureReason = message.isEmpty ? nil : message
            mode = "error"
        }
    }

    private func applyLive(_ team: L03Team) {
        guard let data = L03Wire.data else { return }
        if let status = liveTeam(team.id)?.status, status == .needsTicket {
            sheet = .fail(team.id)
            return
        }
        guard !joining else { return }
        joining = true
        let note = applyNote.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            let result: L03JoinResult = await data.applyToTeam(id: team.id, note: note)
            joining = false
            switch result {
            case .applied:
                if case .apply = sheet { sheet = .team(team.id) }
                chrome.say(L03Text.joined, lang)
                await loadLive()
            case .needsTicket:
                sheet = .fail(team.id)
            case .signIn:
                sheet = nil
                chrome.go(CheinLink.to("login"))
            case .failed(let message):
                chrome.say(message.isEmpty ? L03NearbyLive.applyFailed.text(lang) : message)
            }
        }
    }
    /// `.xcxn-back`: the map page has no title bar, only the back control (top-leading).
    private var navBar: some View {
        HStack {
            if !isRoot || chrome.canExit {
                // QA-194: the back control sits on glass so it stays visible over the bright map.
                CheinBackButton { chrome.pop() }
                    .background(.regularMaterial, in: Circle())
            }
            Spacer()
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        // The controls over the map stop growing, as a system bar does (and as on `RoamMapPage`): they have one row.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// `.xcxn-top`: 全部 / 主题队伍 / 地点玩法 ▾ / 商家 ▾ chips, then the map | list switch.
    private var topRow: some View {
        HStack(spacing: L03Measure.tight) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip(L03Text.all.text(lang), index: 0)
                    chip(L03Text.themeTeams.text(lang), index: 1)
                    // Live: this page has no reader for places or shops yet, so their chips are not offered (their
                    // list could only ever say 附近暂无节点).
                    if !isLive {
                        menuChip(L03Text.placeGame.text(lang), index: 2, options: L03NearbyCopy.placeKinds)
                        menuChip(L03NearbyCopy.shops.text(lang), index: 3, options: [L03NearbyCopy.allShops])
                    }
                }
            }
            // Pictures 27: the chips are clipped at the switch, so at larger text they scroll and never run under it.
            modeSwitch
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .padding(.horizontal, CheinSpace.side)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// 主题队伍 is the `teams` state; 全部 goes back to `normal` (prototype chips' `data-state`).
    private var activeFilter: Int { shown == "teams" ? 1 : filter }

    private func chip(_ title: String, index: Int) -> some View {
        Button {
            filter = index
            stripAll = false
            if !isLive && usesStrip { mode = index == 1 ? "teams" : "normal" }
        } label: {
            chipFace(title, on: activeFilter == index, caret: false)
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityAddTraits(activeFilter == index ? .isSelected : [])
    }

    /// The two dropdown chips are system menus (prototype `.xcxn-mdd` listbox).
    private func menuChip(_ title: String, index: Int, options: [CheinCopy]) -> some View {
        Menu {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button(option.text(lang)) { filter = index }
            }
        } label: {
            chipFace(title, on: activeFilter == index, caret: true, open: shown == (index == 2 ? "filter" : "filter-shop"))
        }
        .menuStyle(.button)
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityAddTraits(activeFilter == index ? .isSelected : [])
    }

    /// `.xcxn-chip`: 35 tall, 11 pt sides, dark glass; selected is the white pill.
    private func chipFace(_ title: String, on: Bool, caret: Bool, open: Bool = false) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.chein(.footnote, weight: on ? .semibold : .regular))
                .lineLimit(1)
            if caret {
                Image(systemName: open ? "chevron.up" : "chevron.down")
                    .font(.chein(.caption, weight: .semibold))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
        .padding(.horizontal, 11)
        .frame(minHeight: 35)
        .background(on ? CheinColor.primaryFill : CheinColor.ground.opacity(0.88), in: Capsule())
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    /// `.xcxn-mode`: map | list, the active one a white thumb.
    private var modeSwitch: some View {
        HStack(spacing: 0) {
            modeButton(symbol: "map", label: L03NearbyCopy.mapMode, on: !expanded) {
                snapTaps += 1
                releaseV = 0
                mode = "normal"
            }
            modeButton(symbol: "list.bullet", label: L03NearbyCopy.listMode, on: expanded) {
                snapTaps += 1
                releaseV = 0
                mode = "list"
            }
        }
        .padding(2)
        .background(CheinColor.ground.opacity(0.92), in: Capsule())
        .frame(minHeight: CheinHit.minimum)
        // Live: without an answer there is nothing to show as a list or on the map.
        .disabled(isLive && !L03NearbyRule.answered(mode: mode))
    }

    private func modeButton(symbol: String, label: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L03Glyph(symbol, .subhead, weight: .semibold)
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary.opacity(0.6))
                .frame(width: 34, height: 31)
                .background(on ? CheinColor.primaryFill : Color.clear, in: Capsule())
                // `.xcxn-mode`: two 34 pt thumbs, so the four chips fit beside it (pictures 27: 商家 lay under the
                // switch). The target stays 44 x 44: the height through the frame, the width through the shape.
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle().inset(by: -(CheinHit.minimum - 34) / 2))
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(label.text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The strip shows on the map states; list, leader and status states keep the draggable panel.
    private var usesStrip: Bool {
        ["normal", "teams", "wide", "empty", "filter", "filter-shop"].contains(shown)
    }

    /// Teams on the strip. Sample data follows the prototype: `normal` is the empty strip, `teams` lists teams.
    private var stripTeams: [L03Team] {
        guard filter == 0 || filter == 1 else { return [] }
        if isLive { return teams }
        return shown == "teams" || stripAll ? teams : []
    }

    private var corners: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            HStack(spacing: L03Measure.tight) {
                corner(symbol: "location.fill", label: L03Text.radius.text(lang) + " " + rangeLabel) { sheet = .range }
                Spacer(minLength: 0)
                // Live: the map takes no style, so 地图样式 is not offered.
                if !isLive {
                    corner(symbol: "map", label: L03Text.mapStyle.text(lang)) { sheet = .style }
                    Spacer(minLength: 0)
                }
                corner(symbol: "person.2.fill", label: L03Text.myTeams.text(lang)) {
                    chrome.go(CheinLink.to("my-teams"))
                }
            }
            // `.xcxn-head`: the result count on its own row under the corner buttons (reference roam-nearby@teams).
            Text(stripHeader)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: 29)
                .background(CheinColor.ground.opacity(0.88), in: Capsule())
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func corner(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L03Glyph(symbol, .body, weight: .semibold)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.ground, in: Circle())
        }
        .buttonStyle(L03L03MapPressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(label)
    }

    private var stripHeader: String {
        // Live: a failed read has no count (`附近 · 0 个节点` said the area was empty).
        if shown == "loading" || (isLive && !L03NearbyRule.answered(mode: mode)) { return L03NearbyCopy.nearby.text(lang) }
        let count = stripTeams.count
        if count == 0 { return L03NearbyCopy.zeroNodes.text(lang) }
        return lang == .en ? "Nearby · \(count) \(count == 1 ? "team" : "teams")" : "附近 · \(count) 支队伍"
    }

    /// `.xcxn-strip`: team cards (350 × 139 photo cards) or the empty card.
    @ViewBuilder private var strip: some View {
        if stripTeams.isEmpty {
            VStack(spacing: 6) {
                // Prototype `.xcxn-empty img`: assets/xcx/empty_state_figure.svg alone, drawn as vectors.
                CheinVectorArt("empty/empty_state_figure.svg")
                    .frame(width: 132, height: 120)
                Text(L03Text.noNodes.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l03Fit()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity)
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.s) {
                    ForEach(stripTeams) { team in
                        Button { sheet = .team(team.id) } label: { teamCard(team) }
                            .buttonStyle(L03L03MapPressStyle())
                            .accessibilityLabel(team.name.text(lang) + "，" + L03Text.themeTeam.text(lang))
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, CheinSpace.side)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func teamCard(_ team: L03Team) -> some View {
        L03Picture(team.cover)
            .frame(width: 350, height: 139)
            .overlay {
                LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: CheinColor.ground.opacity(0.8), location: 1)], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    // Reference `.xcxn-card b`: the seats badge (3/4); a team without a known capacity keeps 主题队伍.
                    Text(team.capacity.map { "\(team.faces)/\($0)" } ?? L03Text.themeTeam.text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(L03MapInk.teamBadge)
                        .monospacedDigit()
                    Text(team.name.text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    Text(team.sub.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, CheinRadius.s)
                // Three lines on a 139 pt photo card: they grow up to the first accessibility size, never past the card;
                // the full name is the card's VoiceOver label.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .clipShape(CheinRadius.continuous(14))
            .contentShape(CheinRadius.continuous(14))
    }

    /// QA-194: the status states have nothing to drag between; they get a content-sized card instead of the dock.
    private var usesStatusCard: Bool {
        ["error", "signed-out", "denied"].contains(shown)
    }

    private var statusCard: some View {
        panelBody
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .padding(.horizontal, CheinRadius.s)
            .padding(.bottom, CheinSpace.side)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button {
                snapTaps += 1
                releaseV = 0
                mode = expanded ? "normal" : "list"
            } label: {
                VStack(spacing: L03Measure.tight) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop, height: L03Measure.tight / 2)
                    // Reference roam-nearby@list-empty: the open list shows the grabber only.
                    if !expanded {
                        Text(L03Text.swipeUp.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .l03Fit()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L03L03MapPressStyle())
            .simultaneousGesture(panelGesture)
            .accessibilityHint(expanded ? L03Text.pullDown.text(lang) : L03Text.swipeUp.text(lang))
            ScrollView {
                panelBody
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            // The open list is an opaque full-bleed panel (reference roam-nearby@list-empty); the peek stays glass.
            if expanded {
                UnevenRoundedRectangle(topLeadingRadius: CheinRadius.l, topTrailingRadius: CheinRadius.l, style: .continuous)
                    .fill(CheinColor.ground)
                    .ignoresSafeArea(edges: .bottom)
            } else {
                CheinRadius.continuous(CheinRadius.l).fill(.ultraThinMaterial)
            }
        }
        .padding(.horizontal, expanded ? 0 : CheinRadius.s)
        .padding(.bottom, expanded ? 0 : CheinSpace.side)
    }

    /// The dock follows the finger between 40 % and 62 % and snaps by velocity (prototype grabber).
    private func panelHeight(_ total: CGFloat) -> CGFloat {
        let base = total * (tallDock ? 0.62 : 0.40)
        let raw = base - panelDrag
        let low = total * 0.40
        let high = total * 0.62
        if raw < low { return low - pow(low - raw, 0.7) }
        if raw > high { return high + pow(raw - high, 0.7) }
        return raw
    }

    private var dockMotion: Animation {
        releaseV == 0 ? CheinMotion.sheet : L03Feel.spring(response: 0.33, dampingFraction: 1, velocity: releaseV)
    }

    private var panelGesture: some Gesture {
        DragGesture(minimumDistance: L03Measure.tight)
            .onChanged { value in
                let raw = value.translation.height
                let towardOther = expanded ? raw > CheinSpace.rowHeight : raw < -CheinSpace.rowHeight
                let live = shown != "leader" && shown != "leader-empty"
                if live && towardOther && !dockIn {
                    dockIn = true
                    dockGave = true
                    snapTaps += 1
                } else if !towardOther {
                    dockIn = false
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    dragging = true
                    panelDrag = raw
                }
            }
            .onEnded { value in
                dragging = false
                dockIn = false
                releaseV = value.velocity.height
                if shown == "leader" || shown == "leader-empty" {
                    panelDrag = 0
                    dockGave = false
                    return
                }
                let predicted = value.predictedEndTranslation.height
                let next: String
                if predicted < -CheinSpace.rowHeight { next = "list" }
                else if predicted > CheinSpace.rowHeight { next = "normal" }
                else { next = expanded ? "list" : "normal" }
                if (next == "list") != expanded, !dockGave { snapTaps += 1 }
                dockGave = false
                mode = next
                panelDrag = 0
            }
    }

    @ViewBuilder private var panelBody: some View {
        switch shown {
        case "loading":
            L03Skeleton(rows: 3)
                .task(id: mode) {
                    // Live reads leave `loading` themselves.
                    guard mode == "loading", !isLive else { return }
                    try? await Task.sleep(for: .milliseconds(700))
                    guard !Task.isCancelled, mode == "loading" else { return }
                    mode = "normal"
                }
        case "empty":
            L03StateBox(symbol: "person.2", title: L03Text.noNodes.text(lang), detail: L03Text.noNodesSub.text(lang), actionTitle: L03Text.startTeam.text(lang)) {
                chrome.go(CheinLink.to("team-create"))
            }
        case "error":
            L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.nearbyFail.text(lang), detail: failureReason, actionTitle: L03Text.retry.text(lang)) {
                if isLive {
                    Task { await loadLive() }
                } else {
                    mode = "loading"
                }
            }
        case "signed-out":
            L03StateBox(symbol: "person.crop.circle", title: L03Text.signInTitle.text(lang), actionTitle: L03Text.signIn.text(lang)) {
                chrome.go(CheinLink.to("login"))
            }
        case "denied":
            L03StateBox(symbol: "lock", title: L03Text.cantView.text(lang), actionTitle: L03Text.back.text(lang)) {
                chrome.pop()
            }
        case "list-empty":
            L03NearbyListEmpty(header: listHeader(count: 0))
        case "leader":
            leaderPanel(empty: false)
        case "leader-empty":
            leaderPanel(empty: true)
        default:
            list
                .task(id: zoomTarget) { [target = zoomTarget] in
                    guard let target else { return }
                    try? await Task.sleep(for: .milliseconds(360))
                    guard !Task.isCancelled, zoomTarget == target, sheet == nil else { return }
                    chrome.go(CheinLink.to(target), params: ["id": zoomPlace ? "p1" : "a1"])
                    zoomTarget = nil
                }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight * 1.25) {
            if isLive && teams.isEmpty && (filter == 0 || filter == 1) {
                L03NearbyListEmpty(header: listHeader(count: 0))
            }
            if isLive && (filter == 2 || filter == 3) {
                // Live: the 地点玩法 layer has no reader on this page yet; one honest empty box.
                L03StateBox(symbol: "mappin", title: L03Text.noNodes.text(lang), detail: L03Text.noNodesSub.text(lang))
            }
            if filter == 0 || filter == 1 {
                ForEach(teams) { team in
                    Button { sheet = .team(team.id) } label: { teamRow(team) }
                        .buttonStyle(L03L03MapPressStyle())
                }
            }
            if (filter == 0 || filter == 2) && !isLive {
                Button {
                    // Prototype list row `data-state="poi"`: the place card, with its 地点玩法.
                    openPlace(game: true, stage: "poi")
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "mappin")
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(L03Data.poi("p1").name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(L03Text.placeLine.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        // Prototype plain `.chip`.
                        Text(L03Text.placeGame.text(lang))
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                            .padding(.horizontal, L03Measure.tight + 1)
                            .padding(.vertical, L03Measure.tight / 2)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(L03NearbyCard())
                    .scaleEffect(zoomPlace ? 1.4 : 1)
                    .animation(CheinMotion.push, value: zoomPlace)
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            if filter == 0 && !isLive {
                Button {
                    zoomTarget = "activity-detail"
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "ticket", gold: true)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(L03Text.nightWalk.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(L03Text.readonly.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(L03NearbyCard())
                    .scaleEffect(zoomActivity ? 1.4 : 1)
                    .animation(CheinMotion.push, value: zoomActivity)
                }
                .buttonStyle(L03L03MapPressStyle())
            }
        }
    }

    private func teamRow(_ team: L03Team) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            // Prototype: the team's cover photo, 48 pt, radius 12.
            L03Picture(team.cover)
                .frame(width: CheinHit.minimum + L03Measure.tight / 2, height: CheinHit.minimum + L03Measure.tight / 2)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(team.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(team.sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            Spacer(minLength: L03Measure.tight)
            // Prototype `.chip.blue`: tinted blue capsule, blue label (not a button).
            Text(L03Text.themeTeam.text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.accent)
                .multilineTextAlignment(.center)
                .l03Fit()
                .padding(.horizontal, L03Measure.tight + 1)
                .padding(.vertical, L03Measure.tight / 2)
                .background(CheinColor.accent.opacity(0.18), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(L03NearbyCard())
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: NearbySheet) -> some View {
        switch item {
        case .pin(let id):
            L03RoamPinSheet(poi: L03Data.poi(id)) { sheet = nil }
        case .team(let id):
            if let team = teams.first(where: { $0.id == id }) ?? (isLive ? nil : L03Data.teams.first) {
                teamSheet(team)
            }
        case .range:
            pickSheet(L03Text.radius.text(lang), options: L03Data.ranges, selected: range) { index in
                let changed = index != range
                range = index
                chrome.say(L03Text.radiusPrefix.text(lang) + L03Data.ranges[index].text(lang))
                if changed && isLive { Task { await loadLive() } }
                // Sample: 全城 zooms the map out to the prototype `wide` state (全部距离).
                if !isLive && usesStrip { mode = index == L03Data.ranges.count - 1 ? "wide" : "normal" }
            }
        case .style:
            pickSheet(L03Text.mapStyle.text(lang), options: L03Data.styles, selected: style) { index in
                style = index
                chrome.say(L03Text.stylePrefix.text(lang) + L03Data.styles[index].text(lang))
            }
        case .apply(let id):
            if let team = teams.first(where: { $0.id == id }) ?? (isLive ? nil : L03Data.teams.first) {
                applySheet(team)
            }
        case .fail(let teamID):
            // 去买票 opens the team's activity; a live team without an activity id has no 去买票.
            let activity: String? = ticketActivity(teamID)
            L03NearbyFailSheet(canBuy: activity != nil, onBuy: {
                sheet = nil
                if let activity { chrome.go(CheinLink.to("activity-detail"), params: ["id": activity]) }
            }, onClose: { sheet = nil })
        }
    }

    /// Prototype team sheet (`TEAM_MODES`): the join note and action follow the viewer's join state.
    private func teamSheet(_ team: L03Team) -> some View {
        let mode = joinMode(team)
        return L03NearbyTeamSheet(
            title: isLive ? team.name.text(lang) : (L03NearbyStateCopy.sampleNames[team.id] ?? team.name).text(lang),
            // Live: the members' own pictures only; the sample faces are for previews.
            faces: isLive ? (liveTeam(team.id)?.faces ?? []) : (0..<team.faces).map { facePath($0) },
            members: isLive ? team.sub.text(lang) : (L03NearbyStateCopy.sampleMembers[team.id] ?? team.sub).text(lang),
            mode: mode,
            busy: joining || withdrawing,
            // Live: the reviewed nearby withdraw (the team pages' call); without it the pending note and foot line stay.
            canWithdraw: !isLive || (L03Wire.data?.canWithdrawApplications ?? false),
            // 去买这场的票 needs the team's activity id (`L03LiveTeam.activityID`); without one it is left out.
            canBuyTicket: ticketActivity(team.id) != nil,
            // The report page takes no team: live it would end in "no target".
            canReport: !isLive,
            onPrimary: { joinPrimary(team, mode: mode) },
            onWithdraw: { withdraw(team) },
            onReport: {
                sheet = nil
                chrome.go(CheinLink.to("report"))
            },
            onClose: { sheet = nil }
        )
    }

    /// `team` 去买这场的票 · `team-ticket` 申请加入 · `team-joined` 进入队伍.
    private func joinPrimary(_ team: L03Team, mode: String) {
        switch mode {
        case "team-ticket":
            applyNote = ""
            sheet = .apply(team.id)
        case "team-joined":
            sheet = nil
            // L10 team-detail reads `teamId`.
            chrome.go(CheinLink.to("team-detail"), params: ["teamId": team.id])
        default:
            sheet = nil
            if let activity = ticketActivity(team.id) {
                chrome.go(CheinLink.to("activity-detail"), params: ["id": activity])
            }
        }
    }

    /// 撤回申请 (`data-busy`, then the sheet closes). Live: closes only after the server confirmed it, then re-reads.
    private func withdraw(_ team: L03Team) {
        guard !withdrawing else { return }
        if isLive {
            withdrawLive(team)
            return
        }
        withdrawing = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            withdrawing = false
            sampleJoin[team.id] = "team-ticket"
            sheet = nil
        }
    }

    private func withdrawLive(_ team: L03Team) {
        guard let data = L03Wire.data, data.canWithdrawApplications else { return }
        withdrawing = true
        Task {
            let result: L03WithdrawResult = await data.withdrawApplication(teamID: team.id)
            withdrawing = false
            switch result {
            case .withdrawn:
                sheet = nil
                await loadLive()
            case .signIn:
                sheet = nil
                chrome.go(CheinLink.to("login"))
            case .failed(let message):
                chrome.say(message.isEmpty ? L03NearbyLive.withdrawFailed.text(lang) : message)
            }
        }
    }

    private func joinMode(_ team: L03Team) -> String {
        if let status = liveTeam(team.id)?.status {
            switch status {
            case .needsTicket: return "team"
            case .open: return "team-ticket"
            case .pending: return "team-pending"
            case .joined, .leader: return "team-joined"
            case .rejected: return "team-rejected"
            case .unknown: return "team-unknown"
            }
        }
        return sampleJoin[team.id] ?? "team"
    }

    // MARK: State surfaces (team sheet, place card, fail sheet, camera)

    /// Opens what a sheet / card / camera state shows, over the map strip (prototype `data-state` targets).
    private func openFromState(_ name: String) {
        stripAll = name == "cam" || name == "cam-full" || name == "fail"
        if name.hasPrefix("team-") || name == "team" {
            let id = teams.first?.id ?? "tm1"
            sampleJoin[id] = name
            mode = "normal"
            sheet = .team(id)
        } else if name.hasPrefix("poi") {
            mode = "normal"
            openPlace(game: name == "poi-game" || name == "poi-hint", stage: name)
        } else if name == "fail" {
            mode = "normal"
            sheet = .fail(teams.first?.id ?? "tm1")
        } else if name == "cam" || name == "cam-full" {
            mode = "normal"
            openCamera(full: name == "cam-full")
        }
    }

    private func openPlace(game: Bool, stage: String) {
        placeGame = game
        setPlace(stage)
    }

    /// The card's face follows the prototype state; medium for the front and back faces, large when expanded.
    private func setPlace(_ stage: String) {
        placeStage = stage
        placeDetent = stage == "poi" || stage == "poi-back" ? .medium : .large
    }

    /// 开始挑战 → the camera (prototype `data-state="cam"`), once the card has gone down.
    private func startChallenge() {
        placeStage = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            openCamera(full: false)
        }
    }

    /// The system camera where there is one; the prototype's viewfinder otherwise (simulator, no camera).
    private func openCamera(full: Bool) {
        if L03NearbyCamera.available {
            cameraOpen = true
        } else {
            camStage = full ? "cam-full" : "cam"
        }
    }

    @ViewBuilder private func viewfinder(full: Bool) -> some View {
        let finder = L03NearbyViewfinder(
            full: full,
            onClose: {
                // Prototype × → `poi-game`.
                camStage = nil
                openPlace(game: true, stage: "poi-game")
            },
            onToggle: { camStage = full ? "cam" : "cam-full" }
        )
        if full {
            finder
                .ignoresSafeArea()
        } else {
            finder
                .frame(height: 360)
                .padding(.horizontal, 14)
                .padding(.top, CheinHit.minimum + CheinSpace.cardGap)
        }
    }

    /// `filter` / `filter-shop`: the open dropdown under the chips.
    private var filterDropdown: some View {
        let shop = shown == "filter-shop"
        let options: [(CheinCopy, Int)] = shop ? [(L03NearbyCopy.allShops, 0)] : L03NearbyCopy.placeKinds.map { ($0, 1) }
        return L03NearbyDropdown(options: options) { _ in
            filter = shop ? 3 : 2
            mode = "normal"
        }
    }

    private var rangeLabel: String {
        if shown == "wide" { return L03NearbyStateCopy.allDistance.text(lang) }
        return L03Data.ranges[min(range, L03Data.ranges.count - 1)].text(lang)
    }

    private func listHeader(count: Int) -> String {
        let wide = shown == "wide"
        let label = wide ? L03NearbyStateCopy.allDistance.text(lang) : (isLive ? rangeLabel : L03NearbyStateCopy.sampleRange.text(lang))
        return L03NearbyStateCopy.listHeader(label, all: wide, count: count, lang: lang)
    }

    private func leaderPanel(empty: Bool) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight * 1.25) {
            Text(L03NearbyLive.leaderTitle.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            Text(L03Text.join.text(lang) + "(\(empty ? 0 : 1))")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            if empty {
                Text(L03NearbyLive.noRequests.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, CheinSpace.side)
            } else {
                leaderRequest
            }
        }
    }

    private var leaderRequest: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight * 1.25) {
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                L03Face(
                    path: L03Data.memoji[1],
                    size: CheinHit.minimum,
                    ring: CheinColor.ground,
                    ringWidth: L03Measure.tight / 4,
                    fill: CheinColor.primaryFill
                )
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(L03NearbyLive.applicant.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    Text(L03NearbyLive.applicantNote.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                }
            }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                CheinButton(L03NearbyLive.decline.text(lang), kind: .secondary, enabled: !agreeing) {
                    askDecline()
                }
                CheinButton(agreeing ? L03Text.processing.text(lang) : L03NearbyLive.agree.text(lang), enabled: !agreeing) {
                    agreeRequest()
                }
            }
        }
    }

    private func askDecline() {
        confirm = L03Confirm(
            title: L03NearbyLive.declineTitle,
            message: L03NearbyLive.declineMsg,
            confirm: L03NearbyLive.declineRequest,
            destructive: true
        ) {
            chrome.say(L03NearbyLive.declined, lang)
        }
    }

    private func agreeRequest() {
        agreeing = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            agreeing = false
            chrome.say(L03NearbyLive.agreed, lang)
        }
    }

    private func applySheet(_ team: L03Team) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            TextField(L03NearbyLive.applyHint.text(lang), text: $applyNote, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(3...6)
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: applyNote) { _, next in
                    if next.count > 200 { applyNote = String(next.prefix(200)) }
                }
                // Native behaviour 4: the field's name, not its long placeholder.
                .accessibilityLabel(Text(L03NearbyLive.applyNoteName.text(lang)))
            CheinButton(joining ? L03Text.processing.text(lang) : L03NearbyLive.submitApply.text(lang), enabled: !joining) {
                submitApply(team)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(L03NearbyLive.applyTitle.text(lang)) { sheet = .team(team.id) }
        // Native behaviour 6: scrolling the sheet puts the keyboard away.
        .scrollDismissesKeyboard(.interactively)
    }

    private func submitApply(_ team: L03Team) {
        if isLive {
            applyLive(team)
            return
        }
        joining = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            joining = false
            sampleJoin[team.id] = "team-pending"
            sheet = .team(team.id)
            chrome.say(L03Text.joined, lang)
        }
    }

    /// Sample teams only.
    private func facePath(_ index: Int) -> String {
        L03Data.memoji[index % L03Data.memoji.count]
    }

    private func pickSheet(_ title: String, options: [CheinCopy], selected: Int, choose: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    Button {
                        choose(index)
                    } label: {
                        HStack {
                            Text(option.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Spacer(minLength: L03Measure.tight)
                            if selected == index {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(CheinColor.accent)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityAddTraits(selected == index ? .isSelected : [])
                }
            }
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
            // QA-240: Done is the bar's system `.confirmationAction` only; no second 完成 under the options.
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(title, done: true) { sheet = nil }
    }
}

/// roam-nearby copy (`roam.js` roam-nearby, mini-program discover page).
enum L03NearbyCopy {
    static let shops = CheinCopy(zh: "商家", en: "Shops")
    static let allShops = CheinCopy(zh: "全部商家", en: "All shops")
    static let placeKinds = [
        CheinCopy(zh: "全部地点", en: "All places"),
        CheinCopy(zh: "里弄建筑", en: "Lane houses"),
        CheinCopy(zh: "街巷漫步", en: "Street walks")
    ]
    static let mapMode = CheinCopy(zh: "地图", en: "Map")
    static let listMode = CheinCopy(zh: "列表", en: "List")
    static let nearby = CheinCopy(zh: "附近", en: "Nearby")
    static let zeroNodes = CheinCopy(zh: "附近 · 0 个节点", en: "Nearby · 0 places")
}

/// Prototype `.row.card`: each nearby result is its own elevated card (padding 16, radius 16).
fileprivate struct L03NearbyCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(minHeight: CheinHit.minimum)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

/// What the live page does in its states, apart from the view so a test can pin it.
enum L03NearbyRule {
    /// The read has answered (with teams or none): only then may the page say how many there are.
    static func answered(mode: String?) -> Bool {
        guard let mode else { return false }
        return !["loading", "error", "signed-out", "no-permission", "denied"].contains(mode)
    }

    /// Coming back on screen: a read that was cut off never answers, and after 登录 the sign-in box is out of date.
    static func readsOnReturn(mode: String?, signedIn: Bool) -> Bool {
        switch mode {
        case "loading": return true
        case "signed-out": return signedIn
        default: return false
        }
    }
}

/// Live nearby mapping: lat/lng → the lane's normalized map drawing, around the viewer's dot.
enum L03NearbyLive {
    static let needsTicket = CheinCopy(zh: "需要先购票才能申请加入", en: "Get a ticket first to request to join")
    static let applyFailed = CheinCopy(zh: "申请发送失败，请稍后重试", en: "Couldn't send the request. Try again later")
    static let withdrawFailed = CheinCopy(zh: "撤回失败，请稍后重试", en: "Couldn't withdraw the request. Try again later")
    static let pending = CheinCopy(zh: "等待队长同意", en: "Waiting for the captain")
    static let inTeam = CheinCopy(zh: "已在队伍中", en: "Already in this team")
    static let rejected = CheinCopy(zh: "申请未通过", en: "Request declined")
    static let unavailable = CheinCopy(zh: "暂不可申请", en: "Can't request right now")
    static let leaderTitle = CheinCopy(zh: "我的队伍 · 外滩夜行 周五场", en: "My team · Bund Night Walk, Friday")
    static let noRequests = CheinCopy(zh: "暂无申请", en: "No requests")
    static let applicant = CheinCopy(zh: "小北", en: "Xiao Bei")
    static let applicantNote = CheinCopy(zh: "同场两个人，十九点半到外滩源", en: "Two of us in this session, at Rockbund by 7:30 PM")
    static let decline = CheinCopy(zh: "拒绝", en: "Decline")
    static let agree = CheinCopy(zh: "同意", en: "Approve")
    static let declineTitle = CheinCopy(zh: "拒绝这条申请？", en: "Decline this request?")
    static let declineMsg = CheinCopy(zh: "拒绝后对方不能再申请加入这支队伍。此操作不可撤销。", en: "After you decline, they can't request to join this team again. This can't be undone.")
    static let declineRequest = CheinCopy(zh: "拒绝申请", en: "Decline request")
    static let declined = CheinCopy(zh: "已拒绝申请", en: "Request declined")
    static let agreed = CheinCopy(zh: "已同意", en: "Approved")
    static let applyTitle = CheinCopy(zh: "申请加入这支队伍", en: "Request to join this team")
    static let applyNoteName = CheinCopy(zh: "给队长的话", en: "Note for the captain")
    static let applyHint = CheinCopy(zh: "想跟队长说一句（可选）：同场打算、几个人…", en: "A note for the captain (optional)")
    static let submitApply = CheinCopy(zh: "提交申请", en: "Submit request")

    static func team(_ team: L03LiveTeam, around area: L03LiveNearby) -> L03Team {
        let point = position(latitude: team.latitude, longitude: team.longitude, around: area, seed: team.id)
        return L03Team(
            id: team.id,
            name: CheinCopy(zh: team.name, en: team.name),
            sub: team.sub,
            faces: team.joined ?? 0,
            x: point.0,
            y: point.1,
            blurb: CheinCopy(zh: team.blurb, en: team.blurb),
            cover: team.faces.first ?? "",
            capacity: team.joined == nil ? nil : team.seats
        )
    }

    /// The search radius spans 40 % of the drawing from the viewer's dot; teams without coordinates sit on a ring.
    static func position(latitude: Double?, longitude: Double?, around area: L03LiveNearby, seed: String) -> (Double, Double) {
        let center = L03Data.nearbyDot
        guard let latitude, let longitude, area.radiusMeters > 0 else {
            var sum = 0
            for scalar in seed.unicodeScalars { sum = (sum &* 31 &+ Int(scalar.value)) % 360 }
            let angle = Double(sum) * Double.pi / 180
            return (clamp(center.x + 0.22 * cos(angle)), clamp(center.y + 0.22 * sin(angle)))
        }
        let metersPerDegree: Double = 111_320
        let north = (latitude - area.latitude) * metersPerDegree
        let east = (longitude - area.longitude) * metersPerDegree * cos(area.latitude * Double.pi / 180)
        let scale = 0.4 / Double(area.radiusMeters)
        return (clamp(center.x + east * scale), clamp(center.y - north * scale * 0.5))
    }

    private static func clamp(_ value: Double) -> Double {
        min(0.92, max(0.08, value))
    }
}

/// `roam-nearby` ground: the system map around the viewer (standard style, light like the R4 street map),
/// with the viewer's dot, the place pins and the team markers as map annotations so they follow pan and zoom.
struct L03NearbyMap: View, Equatable {
    /// Lane sample centre (人民广场, Shanghai) for previews, CheinHost and tests.
    static let sampleCentre = CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737)

    let area: CLLocationCoordinate2D
    let radiusMeters: Double
    var pins: [L03POI] = []
    var showDot = true
    /// QA-241: live maps show the viewer with the system user location. MapKit draws it in the map's own datum
    /// (GCJ-02 inside mainland China), the datum the server's team and place coordinates are already in, so every point
    /// on this map lines up. The drawn dot sat on `area`, the search centre (a GCJ-02 fix, a picked area or the
    /// fallback point), which is not where the viewer is. Previews keep the drawn dot at the sample centre.
    var systemDot = false
    var teams: [L03Team] = []
    /// Live teams' own coordinates by team id; teams without one are placed from their drawing position.
    var liveCoordinates: [String: CLLocationCoordinate2D] = [:]
    var onPin: (L03POI) -> Void = { _ in }
    var onTeam: (L03Team) -> Void = { _ in }
    @Environment(\.cheinLang) private var lang
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $position) {
            ForEach(pins) { poi in
                Annotation(poi.name.text(lang), coordinate: coordinate(poi.x, poi.y), anchor: .center) {
                    Button { onPin(poi) } label: {
                        Circle()
                            .fill(L03MapInk.pin(poi))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 2.5))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Circle())
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityLabel(poi.name.text(lang))
                }
                .annotationTitles(.hidden)
            }
            ForEach(teams) { team in
                Annotation(team.name.text(lang), coordinate: liveCoordinates[team.id] ?? coordinate(team.x, team.y), anchor: .center) {
                    Button { onTeam(team) } label: {
                        ZStack {
                            Circle()
                                .fill(CheinColor.accent.opacity(0.25))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            Group {
                                if team.faces > 0 {
                                    Text("\(team.faces)")
                                } else {
                                    // The server named no count: the team mark, never a made-up number.
                                    Image(systemName: "person.2.fill")
                                }
                            }
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                                .background(CheinColor.accent, in: Circle())
                                .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 2))
                        }
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityLabel(team.name.text(lang))
                }
                .annotationTitles(.hidden)
            }
            if showDot && systemDot {
                UserAnnotation()
            }
            ForEach(showDot && !systemDot ? [0] : [], id: \.self) { _ in
                Annotation(L03NearbyCopy.nearby.text(lang), coordinate: area, anchor: .center) {
                    L03MapDot(scale: 1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .annotationTitles(.hidden)
            }
        }
        // QA-184 (OD #12, player side always dark): the street map draws in its dark, muted appearance, not the bright
        // day map, so the player-dark status bar and the back control stay legible over it.
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .onAppear { position = .region(region) }
        .onChange(of: radiusMeters) { _, _ in position = .region(region) }
        .onChange(of: area.latitude) { _, _ in position = .region(region) }
        .onChange(of: area.longitude) { _, _ in position = .region(region) }
        // O6 `map.open`: the map's first body → its camera settled on the search region.
        .onMapCameraChange(frequency: .onEnd) { CheinPerf.endPendingAfterCommit(.openMap) }
        .cheinPerfOpen(.openMap, endOnAppear: false)
        .cheinFrameMeter(.map)
        .accessibilityElement(children: .contain)
    }

    /// Only what the map draws. The tap closures read the page's state through its storage, so a kept copy still acts
    /// on the current page.
    nonisolated static func == (lhs: L03NearbyMap, rhs: L03NearbyMap) -> Bool {
        func same(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Bool {
            a.latitude == b.latitude && a.longitude == b.longitude
        }
        func sameTeams(_ a: [L03Team], _ b: [L03Team]) -> Bool {
            a.count == b.count && zip(a, b).allSatisfy { $0.id == $1.id && $0.name == $1.name && $0.faces == $1.faces && $0.x == $1.x && $0.y == $1.y }
        }
        return same(lhs.area, rhs.area) && lhs.radiusMeters == rhs.radiusMeters
            && lhs.pins.count == rhs.pins.count
            && zip(lhs.pins, rhs.pins).allSatisfy { $0.id == $1.id && $0.x == $1.x && $0.y == $1.y && $0.tone == $1.tone && $0.name == $1.name }
            && lhs.showDot == rhs.showDot && lhs.systemDot == rhs.systemDot
            && sameTeams(lhs.teams, rhs.teams)
            && lhs.liveCoordinates.count == rhs.liveCoordinates.count
            && lhs.liveCoordinates.allSatisfy { key, value in rhs.liveCoordinates[key].map { same($0, value) } ?? false }
    }

    /// The search circle fills about 80 % of the map width (prototype: radius = 40 % of the drawing).
    private var region: MKCoordinateRegion {
        let span = max(radiusMeters, 300) * 2.5
        return MKCoordinateRegion(center: area, latitudinalMeters: span, longitudinalMeters: span)
    }

    /// Inverse of `L03NearbyLive.position`: a drawing position (0…1) around the viewer's dot back to a coordinate.
    private func coordinate(_ x: Double, _ y: Double) -> CLLocationCoordinate2D {
        let dot = L03Data.nearbyDot
        let scale = 0.4 / max(radiusMeters, 1)
        let east = (x - dot.x) / scale
        let north = -(y - dot.y) / (scale * 0.5)
        let metersPerDegree: Double = 111_320
        let lat = area.latitude + north / metersPerDegree
        let lng = area.longitude + east / (metersPerDegree * max(cos(area.latitude * Double.pi / 180), 0.01))
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
}

/// Which activity 去买这场的票 / 去买票 open (roam-nearby team and fail sheets).
enum L03NearbyTicket {
    /// The sample activity of previews and the review host (the team pages open the same one).
    static let sampleActivity = "a1"

    /// Live: the team's own activity id, or nil (the button is left out). Samples: `sampleActivity`.
    static func activity(isLive: Bool, live: L03LiveTeam?) -> String? {
        isLive ? live?.activityID : sampleActivity
    }
}

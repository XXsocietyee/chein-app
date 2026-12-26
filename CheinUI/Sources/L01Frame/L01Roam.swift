import CheinAssets
import CheinDesign
import CheinRoute
import Combine
import SwiftUI

/// 漫游 — `proto/pages/core/roots.js` (roam) over the dark city map (`bg: 'map:…'`), with the
/// 漫游护照 pane from `proto/pages/roam-journey/passport.js` (tile → big card zoom, then the page),
/// long-press menus from `core/zz-ix.js` (`.ticket`, `.pcard`) and the city sheet from `zz-citysheet.js`.
struct RoamPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.l01Account) private var account
    /// `.xcx-peek.fold`: the 附近活动 / 本城推荐 band folded down to its header.
    @State private var peekFolded = false
    /// `.xcx-peek-tabs`: 0 附近活动, 1 本城推荐.
    @State private var peekTab = 0
    @State private var taps = 0
    /// The page's height between the safe areas, and the inset under it: the band stands on the bottom (`.xcx-gap`).
    @State private var room: CGFloat = 0
    @State private var roomInset: CGFloat = 0
    @State private var cardID: Int? = 0
    @State private var tileFrames: [String: CGRect] = [:]
    @State private var zoomTile: L01Fixtures.PassTile?
    @State private var zoomOn = false
    /// Live tickets and 附近活动 (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveRoam>? = nil
    /// Server passport totals; nil until read (or when the read fails), shown as dashes.
    @State private var livePassport: L01LivePassport?
    /// The passport read of a signed-in player failed with nothing to keep: 漫游护照加载失败 and 重试, never a bare pane.
    @State private var passportFailed = false
    /// A passport read runs with nothing shown yet (first read, 重试, just signed in).
    @State private var passportReading = false
    @State private var liveSignedIn = true
    /// Whose tab is shown (nil: a guest's).
    @State private var shownFor: Int?
    /// The walk on this phone is not finished; read with every read of the tab, so also when the map was closed.
    @State private var walkUnfinished = false
    @State private var reloads = 0
    @State private var recoverBusy = false

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state, never the sample.
        _live = State(initialValue: L01Live.firstFrame(state))
    }

    /// The prototype state, or the one the live read answers. Location permission stays the prototype's
    /// (the old roam root asks for location itself; L03 owns the live map).
    private var shown: String {
        guard let live else { return state }
        // QA-206: a guest browses 开始漫游 (public routes and activities); only 漫游护照 asks to sign in.
        switch live {
        case .loading: return "loading"
        case .empty: return "empty"
        case .failed: return "error"
        // QA-206: no topic templates is not an empty 附近活动 band; only a read with neither is "empty".
        case .loaded(let value): return value.nearbyRead && value.tickets.isEmpty && value.activities.isEmpty ? "empty" : "normal"
        }
    }

    private var liveRoam: L01LiveRoam? {
        if case .loaded(let value)? = live { return value }
        return nil
    }

    private var activityCards: [L01Fixtures.Activity] {
        guard let live else { return L01Fixtures.activities }
        guard case .loaded(let value) = live else { return [] }
        return value.activities.map { item in
            let place: String
            if let meters = item.distanceMeters {
                let distance = meters >= 1000 ? String(format: "%.1f km", meters / 1000) : "\(Int(meters.rounded())) m"
                place = item.place.isEmpty ? distance : item.place + " · " + distance
            } else {
                place = item.place
            }
            var activity = L01Fixtures.Activity(
                id: item.id,
                title: CheinCopy(zh: item.title, en: item.title),
                when: L01Live.startCopy(item.startDate),
                place: CheinCopy(zh: place, en: place)
            )
            activity.cover = .live(url: item.coverURL)
            activity.isTopic = item.isTopic
            switch item.productType {
            case 1: activity.tag = CheinCopy(zh: "城市定向", en: "City Orienteering")
            case 2:
                activity.tag = CheinCopy(zh: "自由探索", en: "Free Explore")
                activity.tagFree = true
            default: break
            }
            return activity
        }
    }

    /// A pull, or coming back from a page: the shown tickets, band and passport totals stay when a read fails
    /// (`L01PullKeep`), as on 帖文 and 主页. Never another person's; 重试 clears what it reads again.
    @discardableResult
    private func load() async -> Bool {
        guard let provider = L01Live.provider else {
            live = nil
            return true
        }
        let person = account.account?.id
        if person != shownFor {
            shownFor = person
            live = .loading
            livePassport = nil
            passportFailed = false
        }
        // While the saved sign-in is still being confirmed nobody is a guest yet; `l01Roam` waits for it.
        liveSignedIn = provider.l01IsSignedIn || !provider.l01HomeReady
        walkUnfinished = provider.l01WalkUnfinished
        if live == nil { live = .loading }
        passportReading = liveSignedIn && livePassport == nil && !passportFailed
        let result = await provider.l01Roam()
        if !Task.isCancelled { liveSignedIn = provider.l01IsSignedIn }
        var passportResult: CheinLoad<L01LivePassport> = .empty
        if liveSignedIn { passportResult = await provider.l01Passport() }
        // Cancelled (page left): nothing to say.
        guard !Task.isCancelled else { return true }
        let keeps = Self.keepsShown(live, after: result)
        if !keeps { live = result }
        let passportKept = livePassport != nil && Self.failed(passportResult)
        if case .loaded(let value) = passportResult {
            livePassport = value
            passportFailed = false
        } else if !passportKept {
            livePassport = nil
            passportFailed = Self.failed(passportResult)
        }
        passportReading = false
        // A failed read with nothing shown is the tab's own error box, which says it already.
        return !keeps && !passportKept
    }

    /// A read that failed, or that came without 附近活动 while the band shows some.
    static func keepsShown(_ shown: CheinLoad<L01LiveRoam>?, after result: CheinLoad<L01LiveRoam>) -> Bool {
        if L01PullKeep.keepsShown(shown, after: result) { return true }
        guard case .loaded(let old)? = shown, case .loaded(let new) = result else { return false }
        return !new.nearbyRead && !old.activities.isEmpty
    }

    private static func failed<Value>(_ load: CheinLoad<Value>) -> Bool {
        if case .failed = load { return true }
        return false
    }

    /// Native behaviour 7: the live tab reads again on a pull; a failed read keeps it and says 加载失败 once.
    private func pullRefresh() async {
        guard live != nil else { return }
        let cameBack = await load()
        if !cameBack { session.toast(L01PullKeep.refreshFailed) }
    }

    /// Prototype error detail, or the live read's message.
    private var roamErrorDetail: CheinCopy {
        if case .failed(let text)? = live {
            let copy = L01Live.failedCopy(text)
            return CheinCopy(zh: copy.zh, en: copy.en)
        }
        return CheinCopy(zh: "附近路线加载失败，请重试", en: "Couldn't load nearby routes. Try again.")
    }

    private var signedOut: Bool { shown == "signed-out" }
    /// 开始漫游 is on screen (not 漫游护照, not the box of `denied`).
    private var startShown: Bool { session.roamTab == 0 && shown != "denied" }
    private var passportOn: Bool { session.roamTab == 1 }
    /// Signed out, as the prototype state or as a live guest: 漫游护照 is the guest passport (letter, tiles → 登录).
    private var guestPassport: Bool { signedOut || (live != nil && !liveSignedIn) }

    /// Prototype `xcx-roam-root.js` has three screens: the intro (tickets / passport), the walking map
    /// (`MAP` states, `L01RoamMapScreen`) and the settle page (`SETTLE` states, `L01RoamSettleScreen`).
    var body: some View {
        if L01RoamStates.map.contains(state) {
            L01RoamMapScreen(state: state)
        } else if L01RoamStates.settle.contains(state) {
            L01RoamSettleScreen(state: state)
        } else {
            introBody
        }
    }

    private var introBody: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                header
                if shown == "denied" {
                    L01RoamStateBox(
                        symbol: "lock.fill",
                        title: CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now")
                    )
                } else {
                    if shown == "offline" {
                        // Reference roam@offline: the walk keeps going; a dark capsule says the track stays on this phone.
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
                            L01Text(CheinCopy(zh: "网络不稳定，足迹先记在这台手机上", en: "Weak connection. Your footprint is saved on this phone"))
                        }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight * 0.6)
                        .background(CheinColor.sheet, in: Capsule())
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinRadius.xs)
                        .accessibilityElement(children: .combine)
                    }
                    if shown == "recover" {
                        recoverBanner
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                    }
                    // ui-1 A1/A2 `.rtab`: 开始漫游 / 漫游护照 as text tabs (L01RoamTickets.swift).
                    RoamTabSwitch(index: Binding(
                        // Reference roam@signed-out: `applyState` selects 漫游护照; 开始漫游 can still be picked, as in the HTML.
                        get: { session.roamTab },
                        set: { next in withAnimation(reduceMotion ? nil : CheinMotion.glass) { session.roamTab = next } }
                    ))
                    // `.xcx-tabs`: 14 pt under the title to an 18 pt line, whose 44 pt target stands 13 pt over it.
                    .padding(.top, 1)
                    if shown == "loc-error" && session.roamTab == 0 {
                        // `banners('loc-error')`: `.xcx-note` under the tabs; 去设置 opens the app's system Settings.
                        L01RoamIntroNote(
                            title: CheinCopy(zh: "需要定位才能开始漫游", en: "Location is needed to start roaming"),
                            detail: CheinCopy(zh: "需要定位权限才能开始漫游", en: "Roaming needs location permission"),
                            action: CheinCopy(zh: "去设置", en: "Go to Settings")
                        ) {
                            taps += 1
                            OnbStampCameraAccess.openSettings()
                            session.setState("roam", "normal")
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s)
                    }
                    if session.roamTab == 0 {
                        startPane
                            .transition(.opacity)
                    } else if guestPassport {
                        // Prototype roam@signed-out (`xcx-roam-root.js` `passport('signed-out')`): today's letter and the
                        // three tiles, each opening 登录. Live, the letter stays out (no live source, as when signed in).
                        RoamPassportPane(live: live != nil, passport: nil, guest: true)
                            .transition(.opacity)
                    } else if shown == "passport-error" || (live != nil && passportFailed) {
                        passportError
                            .transition(.opacity)
                    } else if shown == "passport-loading" || (live != nil && shown == "loading") || (live != nil && passportReading) {
                        // ui-1 A2 loading: placeholder figures, today's letter, redacted totals.
                        RoamPassportPane(live: live != nil, passport: livePassport, loading: true)
                            .transition(.opacity)
                    } else {
                        // ui-1 A2: the mini-program passport with the season strip; the red seal book is gone from this tab.
                        RoamPassportPane(live: live != nil, passport: livePassport, noStamps: shown == "passport-no-stamps")
                            .transition(.opacity)
                    }
                }
            }
            .onPreferenceChange(L01RoamTileFrames.self) { tileFrames = $0 }
            // `.xcxr` fills the screen: `.xcx-gap` takes what is left and the band stands over the tab bar.
            .frame(minHeight: startShown ? room : nil, alignment: .topLeading)
            // The band brings its own room at the bottom (`bandFoot`), so the scroll's bottom room is taken back.
            .padding(.bottom, startShown ? -CheinSpace.rowHeight * 2 : 0)
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            CGSize(width: proxy.safeAreaInsets.bottom, height: proxy.size.height)
        } action: { size in
            room = size.height
            roomInset = size.width
        }
        .background {
            // `.screen[data-page="roam"].pp-on{background:#000}`: 漫游护照 sits on plain black; the map fades out (.25 s).
            // ui-1 A1: black ground, the map under the design's black fade; 漫游护照 and the sign-in gate on plain black.
            RoamTabBackdrop(showMap: !passportOn)
                .animation(reduceMotion ? nil : CheinMotion.sheet, value: passportOn)
            .ignoresSafeArea()
        }
        .overlay { passportZoom }
        .refreshable { await pullRefresh() }
        .sheet(item: entrySheet) { entry in
            L01RoamIntroEntrySheet(entry: entry, sourcesOpen: state == "entry-sources")
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .navigationDestination(isPresented: tasksShown) {
            L01RoamIntroTasksSheet()
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .task(id: "\(reloads) \(account.account?.id ?? 0)") { await load() }
        .onAppear { applyState(state) }
        .onChange(of: state) { _, next in applyState(next) }
        .cheinHaptic(.light, trigger: taps)
    }

    /// The intro's prototype states that set the screen's own view state (tab, band, carousel, held tile).
    private func applyState(_ next: String) {
        if L01RoamIntroStates.passportTab.contains(next) {
            session.roamTab = 1
        } else if L01RoamIntroStates.startTab.contains(next) {
            session.roamTab = 0
        }
        if next == "fold" { peekFolded = true }
        if next == "city" {
            peekTab = 1
            peekFolded = false
        }
        if next == "card-map" { cardID = 1 } else if next == "card-teams" { cardID = 2 }

    }

    /// entry-activity / entry-joined / entry-team / entry-place / entry-sources: system sheets over the intro.
    private var entrySheet: Binding<L01RoamIntroEntry?> {
        Binding(
            get: { L01RoamIntroEntry(state: state) },
            set: { next in
                guard next == nil, let current = L01RoamIntroEntry(state: state) else { return }
                session.setState("roam", current.parent)
            }
        )
    }

    /// `tasks`: 官方活动任务 pushed over the passport; the system back returns to `passport`.
    private var tasksShown: Binding<Bool> {
        Binding(
            get: { state == "tasks" },
            set: { on in
                if !on && state == "tasks" { session.setState("roam", "passport") }
            }
        )
    }

    // MARK: header — `.xcx-chrome`: avatar (opens 我的), then the large title

    private var header: some View {
        // `.u1-ava`: the 44 pt target stands 6 pt over the 32 pt picture on every side, so the picture is on the page's
        // side line and the title 14 pt under it.
        let over = (CheinHit.minimum - RoamTabTokens.avatar) / 2
        return VStack(alignment: .leading, spacing: 14 - over) {
            Button {
                taps += 1
                session.open(signedOut ? "login" : "me")
            } label: {
                L01CurrentAvatar(size: RoamTabTokens.avatar)
                    // `box-shadow: 0 0 0 1.5px #fff`.
                    .overlay {
                        Circle().stroke(RoamTabTokens.ink, lineWidth: 1.5).padding(-0.75)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .accessibilityIdentifier("roam.profile")
            .accessibilityLabel(Text(CheinCopy(zh: "打开我的", en: "Open profile").text(lang)))
            .padding(.leading, -over)
            // `.xcxr .xcx-title` 26 px bold, 14 px under the avatar.
            L01Text(CheinCopy(zh: "漫游", en: "Roam"))
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, -over)
        .padding(.horizontal, CheinSpace.side)
    }

    private var recoverBanner: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L01Text(CheinCopy(zh: "上次漫游需要确认", en: "The last roam needs confirmation"))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "本机漫游记录暂时无法读取，请重试确认", en: "The roam record on this device can't be read right now. Try confirming again."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "确认漫游记录", en: "Confirm the roam record").text(lang), enabled: !recoverBusy) {
                recoverBusy = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    recoverBusy = false
                    session.setState("roam", "normal")
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    /// `passport('passport-error')`: the letter (sample data only, as in the pane), then the error with 重试.
    private var passportError: some View {
        VStack(alignment: .leading, spacing: 0) {
            if live == nil {
                RoamPassportLetter()
                    .padding(.top, 1)
            }
            loadError(CheinCopy(zh: "漫游护照加载失败", en: "Couldn't load roam passport"), hint: nil) {
                taps += 1
                if live != nil {
                    passportFailed = false
                    passportReading = true
                    reloads += 1
                } else {
                    session.setState("roam", "passport")
                }
            }
        }
    }

    /// `.xcx-err`: a 17 pt bold line and the full-width 重试 24 pt under it, 28 pt down and 46 rpx from the sides.
    private func loadError(_ title: CheinCopy, hint: CheinCopy?, retry: @escaping () -> Void) -> some View {
        VStack(spacing: 24) {
            L01Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityHint(Text(hint?.text(lang) ?? ""))
            CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang), action: retry)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 25)
        .padding(.top, 28)
    }

    // MARK: 开始漫游

    /// Prototype roam states keep the mode cards; loading / error / no-permission / empty live in the 附近活动 band.
    @ViewBuilder
    private var startPane: some View {
        modeCards
        // `.xcx-gap{flex:1}`: the map window is what the screen leaves; a fixed one until the height is known.
        Color.clear
            .frame(minHeight: room > 0 ? 0 : L01RoamMetric.mapWindow, maxHeight: .infinity)
            .accessibilityHidden(true)
        sectionHead
        if !peekFolded {
            Group {
                if shown == "loading" {
                    peekSkeleton
                } else if shown == "error" {
                    peekError
                } else if shown == "no-permission" {
                    peekNote(CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now"))
                } else if shown == "loc-error" {
                    peekEmpty(CheinCopy(zh: "附近暂无活动", en: "No events nearby"))
                } else if peekTab == 1 && live == nil {
                    cityCards
                } else if liveRoam?.nearbyRead == false {
                    peekError
                } else if shown == "empty" || activityCards.isEmpty {
                    peekEmpty(CheinCopy(zh: "附近暂无活动", en: "No events nearby"))
                } else {
                    activities
                }
            }
            // `.xcx-peek` keeps its height: 附近活动 stands at the same place in every state.
            .frame(minHeight: L01RoamMetric.cardHeight, alignment: .top)
            .transition(.opacity)
        }
        Color.clear.frame(height: bandFoot).accessibilityHidden(true)
    }

    /// `.xcx-peek`: 166 pt from the cards to the screen's edge (96 margin, 38 rpx padding, the rest of its 460 rpx);
    /// folded, 115 pt from the header's line, whose 44 pt target reaches 13 pt under it.
    private var bandFoot: CGFloat {
        max(0, (peekFolded ? 102 : 166) - roomInset)
    }

    /// Loading: the first open waits for nearby events; one card-shaped placeholder per visible slot.
    private var peekSkeleton: some View {
        Color.clear
            .frame(height: L01RoamMetric.cardHeight)
            .overlay(alignment: .leading) {
                // `.xcx-ac.xcx-sk`: two empty cards of the band's own size.
                HStack(spacing: RoamTabTokens.cardGap) {
                    ForEach(0..<2, id: \.self) { _ in
                        CheinRadius.continuous(RoamTabTokens.cardRadius).fill(RoamTabTokens.stub)
                            .frame(width: L01RoamMetric.cardWidth, height: L01RoamMetric.cardHeight)
                    }
                }
                .padding(.leading, CheinSpace.side)
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(zh: "正在读取附近活动", en: "Loading nearby events").text(lang)))
    }

    /// `.xcx-err` in the band: 加载失败 and a full-width 重试 (the live read's message is read out to VoiceOver).
    private var peekError: some View {
        loadError(CheinCopy(zh: "加载失败", en: "Couldn't load"), hint: roamErrorDetail) {
            taps += 1
            if live != nil {
                // The band shows it is reading again; the same error left standing looked like a dead button.
                live = .loading
                reloads += 1
            } else {
                session.setState("roam", "normal")
            }
        }
    }

    private func peekNote(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: L01RoamMetric.cardHeight)
            .background(
                LinearGradient(colors: [RoamTabTokens.stub, RoamTabTokens.emptyFoot], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(RoamTabTokens.cardRadius)
            )
            .padding(.horizontal, CheinSpace.side)
    }

    /// `.xcx-empty`: opens the map to look around.
    private func peekEmpty(_ title: CheinCopy) -> some View {
        Button {
            taps += 1
            session.open("roam-nearby")
        } label: {
            VStack(spacing: 4) {
                L01Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "打开地图寻找附近活动", en: "Open the map to find nearby events"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: L01RoamMetric.cardHeight)
            .background(
                LinearGradient(colors: [RoamTabTokens.stub, RoamTabTokens.emptyFoot], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(RoamTabTokens.cardRadius)
            )
            .contentShape(CheinRadius.continuous(RoamTabTokens.cardRadius))
        }
        .buttonStyle(L01CardTap())
        .padding(.horizontal, CheinSpace.side)
    }

    /// ui-1 A1 `.tks`: the perforated ticket row (L01RoamTickets.swift). The two city games show in TestFlight builds only.
    private var modeCards: some View {
        RoamTicketRow(state: shown, walkUnfinished: live != nil && walkUnfinished, teams: liveRoam?.teams ?? 0)
    }

    /// `.xcx-peek-h`: 附近活动 / 本城推荐 tabs and the fold chevron.
    private var sectionHead: some View {
        // `.xcx-peek-tabs{gap:14px}`.
        HStack(alignment: .center, spacing: 14) {
            // 本城推荐 has no live source yet: a live page offers 附近活动 only, never a tab that always says 暂未开放.
            ForEach(0..<(live == nil ? 2 : 1), id: \.self) { index in
                Button {
                    taps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) {
                        peekTab = index
                        peekFolded = false
                    }
                } label: {
                    L01Text(index == 0 ? CheinCopy(zh: "附近活动", en: "Nearby events") : CheinCopy(zh: "本城推荐", en: "City picks"))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(peekTab == index ? RoamTabTokens.ink : RoamTabTokens.mute)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                .accessibilityAddTraits(peekTab == index ? [.isHeader, .isSelected] : .isHeader)
            }
            Spacer(minLength: 0)
            if shown == "locate" {
                // `.xcx-locate`: 开启定位 in the band header while location is off.
                Button {
                    taps += 1
                    session.setState("roam", "normal")
                } label: {
                    L01Text(CheinCopy(zh: "开启定位", en: "Turn on location"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(L01RoamTone.place)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
            }
            Button {
                taps += 1
                withAnimation(reduceMotion ? nil : CheinMotion.sheet) { peekFolded.toggle() }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .rotationEffect(.degrees(peekFolded ? 180 : 0))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L01HomeFadeStyle())
            .accessibilityLabel(Text(peekFolded ? CheinCopy(zh: "展开卡片带", en: "Expand cards").text(lang) : CheinCopy(zh: "收起卡片带", en: "Collapse cards").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        // `.xcx-peek-h`: the cards start 10 pt under the 18 pt line; its 44 pt targets stand 13 pt over it.
        .padding(.top, 4)
        .padding(.bottom, peekFolded ? 0 : -3)
    }

    /// The row of the band. At accessibility sizes its cards grow with their words; a lazy row is only as tall as the
    /// cards it has drawn, so there it is a plain one.
    @ViewBuilder
    private func bandRow<Cards: View>(@ViewBuilder cards: () -> Cards) -> some View {
        if typeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: RoamTabTokens.cardGap) { cards() }
                .scrollTargetLayout()
        } else {
            LazyHStack(spacing: RoamTabTokens.cardGap) { cards() }
                .scrollTargetLayout()
        }
    }

    private var activities: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            bandRow {
                ForEach(Array(activityCards.enumerated()), id: \.element.id) { index, activity in
                    L01Hold(make: { session.cardHoldMenu(page: activity.page, params: ["id": activity.id]) }) {
                        Button {
                            session.consumeTap {
                                taps += 1
                                if live == nil {
                                    // Sample cards: the prototype's `{ state: 'entry-activity' }` sheet.
                                    session.setState("roam", "entry-activity")
                                } else {
                                    session.open(activity.page, params: ["id": activity.id])
                                }
                            }
                        } label: {
                            bandCard(picture: activity.picture, cover: activity.cover, tag: activity.tag, tagFree: activity.tagFree,
                                     title: activity.title, caption: L01RoamCopy.caption(activity))
                        }
                        .buttonStyle(L01CardTap())
                        .accessibilityLabel(Text(activity.title.text(lang) + "，" + L01RoamCopy.caption(activity).text(lang)))
                        .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
                    }
                }
            }
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        // The pane is as tall as the screen now; a lazy row would take that height.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// `peek('city')`: the 本城推荐 place cards (`CITY`), each opening the `entry-place` sheet.
    private var cityCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            bandRow {
                ForEach(L01Fixtures.introCity) { place in
                    Button {
                        taps += 1
                        session.setState("roam", "entry-place")
                    } label: {
                        bandCard(picture: place.picture, cover: .sample, tag: place.category, tagFree: false,
                                 title: place.name, caption: place.reason)
                    }
                    .buttonStyle(L01CardTap())
                    .accessibilityLabel(Text(CheinCopy(zh: "打开 ", en: "Open ").text(lang) + place.name.text(lang)))
                }
            }
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        // The pane is as tall as the screen now; a lazy row would take that height.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// `.xcxr .xcx-ac`: cover, black fade from 35 % to .82, tag chip, 15 px bold title, 11 px place line right under it. At accessibility sizes the
    /// words are whole and the card is as tall as they are, on a darker cover.
    private func bandCard(picture: String, cover: L01Cover, tag: CheinCopy?, tagFree: Bool, title: CheinCopy, caption: CheinCopy) -> some View {
        let large = typeSize.isAccessibilitySize
        let shade = LinearGradient(
            stops: [
                .init(color: Color.black.opacity(large ? 0.6 : 0), location: 0.35),
                .init(color: Color.black.opacity(0.82), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        let words = VStack(alignment: .leading, spacing: 0) {
            if let tag {
                Text(tag.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .lineLimit(large ? nil : 1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    // ui-1 A1 `.ec .c span`: white tag, black text (black, white and grey only).
                    .background(RoamTabTokens.ink, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .padding(.bottom, 4)
            }
            L01Text(title)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(Color.white)
                .lineLimit(large ? nil : 1)
            L01Text(caption)
                .font(.chein(.caption))
                .foregroundStyle(large ? RoamTabTokens.ink : RoamTabTokens.photoCaption)
                .lineLimit(large ? nil : 1)
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        return Group {
            if large {
                words
                    .padding(.top, 10)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: L01RoamMetric.cardWidth, alignment: .leading)
                    .frame(minHeight: L01RoamMetric.cardHeight, alignment: .bottom)
                    .background { shade }
                    .background { L01LivePicture(cover, sample: picture) }
            } else {
                ZStack(alignment: .bottomLeading) {
                    L01LivePicture(cover, sample: picture)
                    shade
                    words
                }
                .frame(width: L01RoamMetric.cardWidth, height: L01RoamMetric.cardHeight)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: RoamTabTokens.cardRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: RoamTabTokens.cardRadius, style: .continuous))
    }

    // MARK: 漫游护照 (passport.js)

    private func passportValue(_ stat: L01Fixtures.PassStat) -> String {
        // Live: the server summary; unknown is a dash, never a sample number.
        if live != nil {
            guard let livePassport else { return "—" }
            switch stat.id {
            case "trips": return livePassport.trips.map { "\($0)" } ?? "—"
            case "shops": return livePassport.shops.map { "\($0)" } ?? "—"
            case "days": return livePassport.days.map { "\($0)" } ?? "—"
            case "km": return livePassport.kilometers.map { String(format: "%.1f", $0) } ?? "—"
            default: return "—"
            }
        }
        guard session.firstPassport else { return stat.value }
        if stat.id == "days" { return "1" }
        if stat.id == "km" { return "0.0" }
        return "0"
    }

    private func passportDetail(_ tile: L01Fixtures.PassTile) -> CheinCopy {
        if live != nil {
            guard tile.id == "history", let trips = livePassport?.trips else { return CheinCopy(zh: "", en: "") }
            return CheinCopy(zh: "\(trips) 次已完成旅程", en: trips == 1 ? "1 journey completed" : "\(trips) journeys completed")
        }
        guard session.firstPassport else { return tile.detail }
        switch tile.id {
        case "history": return CheinCopy(zh: "0 次已完成旅程", en: "0 journeys completed")
        case "stamp": return CheinCopy(zh: "1 张本机邮票", en: "1 stamp on this device")
        default: return tile.detail
        }
    }

    private var passport: some View {
        VStack(alignment: .leading, spacing: 0) {
            if live == nil || livePassport != nil {
                L01RoamStreakCard(live: live == nil ? nil : livePassport)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            HStack(alignment: .top, spacing: 0) {
                ForEach(L01Fixtures.passportStats) { stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: passportValue(stat))
                            .font(.chein(.largeTitle, weight: .heavy).italic().monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        L01Text(stat.label)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, CheinSpace.side + 1)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: CheinRadius.xs + 2) {
                    ForEach(Array(L01Fixtures.passportTiles.enumerated()), id: \.element.id) { index, tile in
                        Button { openTile(tile) } label: {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L01RoamTileArt(tile: tile, index: index, big: false)
                                    .frame(width: L01RoamMetric.tile, height: L01RoamMetric.tile)
                                    .clipShape(CheinRadius.continuous(L01RoamMetric.tileRadius))
                                    .background {
                                        GeometryReader { geo in
                                            Color.clear.preference(key: L01RoamTileFrames.self, value: [tile.id: geo.frame(in: .global)])
                                        }
                                    }
                                    .opacity(zoomTile?.id == tile.id ? 0 : 1)
                                L01Text(tile.title)
                                    .font(.chein(.subhead, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: L01RoamMetric.tile, alignment: .leading)
                            }
                        }
                        .buttonStyle(L01RoamTileStyle())
                        .accessibilityLabel(Text(tile.title.text(lang) + " " + passportDetail(tile).text(lang)))
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: CheinRadius.s) {
                    ForEach(Array(L01Fixtures.passportPlays.enumerated()), id: \.element.id) { index, play in
                        Button {
                            taps += 1
                            if play.id == "event" && live == nil {
                                // `{ state: 'tasks' }`: 官方活动任务 on sample data.
                                session.setState("roam", "tasks")
                            } else {
                                session.open(play.page)
                            }
                        } label: {
                            ZStack {
                                L01HomePhoto(L01Pictures.aPassportCover(play.id))
                                CheinColor.settingsGround.opacity(0.32)
                                L01Text(play.title)
                                    .font(.chein(.title2, weight: .bold))
                                    .tracking(2)
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, CheinSpace.side)
                                VStack {
                                    Spacer(minLength: 0)
                                    L01Text(play.detail)
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                                        .multilineTextAlignment(.center)
                                        .padding(.bottom, CheinSpace.side - 2)
                                }
                            }
                            .frame(width: L01RoamMetric.tripWidth, height: L01RoamMetric.tripHeight)
                            .clipShape(CheinRadius.continuous(L01RoamMetric.tileRadius))
                            .contentShape(CheinRadius.continuous(L01RoamMetric.tileRadius))
                        }
                        .buttonStyle(L01RoamTileStyle())
                        .accessibilityLabel(Text(play.title.text(lang) + " " + play.detail.text(lang)))
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, CheinSpace.side + 1)
        }
        .padding(.bottom, CheinSpace.rowHeight + CheinSpace.titleToContent)
    }

    /// The tile grows from its own frame into a large card (MP `pp-open`), then the page opens underneath.
    @ViewBuilder
    private var passportZoom: some View {
        if let tile = zoomTile {
            GeometryReader { geo in
                let origin = geo.frame(in: .global).origin
                let start = (tileFrames[tile.id] ?? CGRect(x: CheinSpace.side, y: geo.size.height / 2, width: L01RoamMetric.tile, height: L01RoamMetric.tile))
                    .offsetBy(dx: -origin.x, dy: -origin.y)
                let width = geo.size.width - CheinSpace.side * 2
                let top = CheinSpace.fieldHeight - 4
                let height = min(geo.size.height - top - CheinSpace.titleToContent * 2, width * 1.25)
                let rect = zoomOn ? CGRect(x: CheinSpace.side, y: top, width: width, height: height) : start
                let index = L01Fixtures.passportTiles.firstIndex { $0.id == tile.id } ?? 0
                ZStack(alignment: .topLeading) {
                    CheinColor.settingsGround
                        .opacity(zoomOn ? 0.55 : 0)
                        .ignoresSafeArea()
                    ZStack(alignment: .bottomLeading) {
                        L01RoamTileArt(tile: tile, index: index, big: zoomOn)
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .overlay(
                                LinearGradient(
                                    colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround.opacity(0.55)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .mask(
                                LinearGradient(
                                    stops: [
                                        .init(color: CheinColor.ground.opacity(0), location: 0),
                                        .init(color: CheinColor.ground, location: 0.45)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: rect.height * 0.48)
                            .opacity(zoomOn ? 1 : 0)
                        VStack(alignment: .leading, spacing: 4) {
                            L01Text(tile.title)
                                .font(.chein(.title2, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                            L01Text(passportDetail(tile))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                        }
                        .padding(.horizontal, CheinSpace.side + 4)
                        .padding(.bottom, CheinSpace.side + 6)
                        .opacity(zoomOn ? 1 : 0)
                        .offset(y: zoomOn ? 0 : 10)
                        .animation(reduceMotion ? nil : CheinMotion.push.delay(0.18), value: zoomOn)
                    }
                    .frame(width: rect.width, height: rect.height)
                    .clipShape(CheinRadius.continuous(zoomOn ? CheinRadius.l : L01RoamMetric.tileRadius))
                    .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: 20, y: 12)
                    .offset(x: rect.minX, y: rect.minY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func openTile(_ tile: L01Fixtures.PassTile) {
        taps += 1
        guard zoomTile == nil else { return }
        if reduceMotion {
            session.open(tile.page)
            return
        }
        zoomOn = false
        zoomTile = tile
        DispatchQueue.main.async {
            withAnimation(CheinMotion.push) { zoomOn = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.passportOpen) {
            session.open(tile.page)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                zoomOn = false
                zoomTile = nil
            }
        }
    }
}

// MARK: - pieces

/// `passport.js` `.ro-exp` streak card: 🔥 连续漫游 N 天, Lv / EXP, the week bar and weekday chips.
/// Live values come from the growth center; without a next-level target the bar shows this week's walked days.
private struct L01RoamStreakCard: View {
    let live: L01LivePassport?
    @Environment(\.cheinLang) private var lang

    private func text(_ value: Int?) -> String { value.map(String.init) ?? "—" }

    private var streak: Int { live == nil ? 6 : (live?.streakDays ?? 0) }

    private var todayIndex: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return L01Week.index(ofWeekday: calendar.component(.weekday, from: Date()), lang)
    }

    private func on(_ index: Int) -> Bool {
        guard live != nil else { return index < 6 }
        return index <= todayIndex && index > todayIndex - streak
    }

    var body: some View {
        let days = live == nil ? "6" : text(live?.streakDays)
        let level = live == nil ? "6" : text(live?.level)
        let marks = L01Week.marks(lang)
        let walked = (0..<7).filter(on).count
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L01Text(CheinCopy(zh: "🔥 连续漫游 \(days) 天", en: "🔥 \(days)-day roam streak"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(streak > 0
                        ? CheinCopy(zh: "明天继续漫游就是 \(streak + 1) 天", en: "Roam tomorrow for a \(streak + 1)-day streak")
                        : CheinCopy(zh: "今天走一走，开始连续漫游", en: "Walk today to start a streak"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
                    Text(verbatim: L01Live.level(level).text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(verbatim: (live == nil ? "1,280" : text(live?.experience)) + (lang == .en ? " XP" : " EXP"))
                        .font(.chein(.caption))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.secondaryFill)
                    Capsule()
                        .fill(LinearGradient(colors: [CheinColor.accent, CheinColor.success], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * CGFloat(walked) / 7)
                }
            }
            .frame(height: CheinRadius.xs)
            .accessibilityHidden(true)
            HStack(spacing: CheinRadius.s / 2) {
                ForEach(0..<7, id: \.self) { index in
                    Text(verbatim: marks[index])
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinMarkTone.glyph(on(index) ? .lit : .unlit))
                        .frame(maxWidth: .infinity, minHeight: CheinRadius.l)
                        .background(CheinMarkTone.tile(on(index) ? .lit : .unlit), in: CheinRadius.continuous(CheinRadius.xs))
                        .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinMarkTone.line(on(index) ? .lit : .unlit), lineWidth: 1))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "本周已走 \(walked) 天，共 7 天", en: "Walked \(walked) of 7 days this week").text(lang)))
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface.opacity(0.72), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.10), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

private enum L01RoamMetric {
    /// `.roam-mapwin` height.
    static let mapWindow: CGFloat = 176
    /// `.ticket` 310 × 96.
    /// `.xcx-ticket`: 192 rpx tall, stub 184 rpx (402 pt phone).
    static let ticketWidth: CGFloat = 330
    static let ticketHeight: CGFloat = 103
    static let stubWidth: CGFloat = 98
    /// `.xcx-ava`: 77 rpx.
    static let avatar: CGFloat = 41
    /// `.xcx-ac` 540 × 330 rpx (289 × 177 pt), 27 rpx corners.
    /// ui-1 A1 `.ec` 228 × 132.
    static let cardWidth: CGFloat = RoamTabTokens.cardWidth
    static let cardHeight: CGFloat = RoamTabTokens.cardHeight
    /// `.rpp-box` 308 rpx, `.rpp-trip` 615 × 398 rpx at 0.52 pt/rpx.
    static let tile: CGFloat = 160
    static let tileRadius: CGFloat = 14
    static let tripWidth: CGFloat = 320
    static let tripHeight: CGFloat = 207
}

/// `.xcx-ac .tag` fills: `.place` #5A90D6, `.free` #5DBE6E (the roam stubs' blue / green).
private enum L01RoamTone {
    static let place = CheinPaper.roamTag
    static let free = CheinPaper.roamGreen
}

enum L01RoamCopy {
    static func caption(_ activity: L01Fixtures.Activity) -> CheinCopy {
        switch activity.id {
        case "a1": return CheinCopy(zh: "今晚 19:30 · 外滩 · 2.1 km", en: "Tonight 19:30 · The Bund · 2.1 km")
        case "a2": return CheinCopy(zh: "周六 14:00 · 武康路 · 3.4 km", en: "Sat 14:00 · Wukang Road · 3.4 km")
        case "a3": return CheinCopy(zh: "周日 10:00 · 豫园 · 5.0 km", en: "Sun 10:00 · Yu Garden · 5.0 km")
        default:
            // `.xcx-ac small`: start time · meeting place · distance. Two dates of one event differ in the time only
            // (MP `sessionWhen`). What was not sent is left out.
            let parts = [activity.when, activity.place].filter { !$0.zh.isEmpty }
            return CheinCopy(zh: parts.map(\.zh).joined(separator: " · "), en: parts.map(\.en).joined(separator: " · "))
        }
    }
}

private struct L01RoamTileFrames: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// `.rpp-tile:active{transform:scale(.96);opacity:.85}`.
private struct L01RoamTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `cyt-plain`: big labels, colour only, no bar (漫游 tabs).
private struct L01RoamPlainTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    index = i
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary.opacity(index == i ? 1 : 0.45))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, CheinSpace.side + 2)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                .accessibilityAddTraits(index == i ? [.isSelected, .isButton] : .isButton)
            }
            Spacer(minLength: 0)
        }
        .animation(CheinMotion.glass, value: index)
        .cheinHaptic(.selection, trigger: index)
    }
}

/// One `.xcx-ticket` on the roam root.
private struct L01RoamMode: Identifiable {
    let id: Int
    let symbol: String
    let title: CheinCopy
    let sub: CheinCopy?
    let label: CheinCopy
    let page: String
    let identifier: String

    static let all: [L01RoamMode] = [
        L01RoamMode(id: 0, symbol: L01RouteGlyph.name,
                    title: CheinCopy(zh: "开始漫游", en: "Start roaming"), sub: nil,
                    label: CheinCopy(zh: "开始漫游", en: "Start roaming"), page: "roam-start", identifier: "roam.startPin"),
        L01RoamMode(id: 1, symbol: "map",
                    title: CheinCopy(zh: "打开地图", en: "Open the map"), sub: CheinCopy(zh: "寻找组队", en: "Find a team"),
                    label: CheinCopy(zh: "打开地图，寻找组队", en: "Open the map and find a team"), page: "roam-nearby", identifier: "roam.map"),
        L01RoamMode(id: 2, symbol: "person.3",
                    title: CheinCopy(zh: "我的队伍", en: "My teams"), sub: nil,
                    label: CheinCopy(zh: "我的队伍", en: "My teams"), page: "my-teams", identifier: "roam.teams")
    ]
}

/// `.xcx-ticket`: solid coloured stub (route green / map blue / team orange), dashed tear, white body.
private struct L01RoamTicket: View {
    let index: Int
    let symbol: String
    let title: CheinCopy
    let sub: CheinCopy?
    /// `.xcx-ticket .live`: 附近 N 支队伍在组队 under the 打开地图 ticket.
    var live: CheinCopy? = nil
    @ScaledMetric(relativeTo: .title2) private var glyph: CGFloat = 26
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tone: Color {
        switch index {
        case 0: return CheinPaper.roamGreen
        case 1: return CheinPaper.roamBlue
        default: return CheinPaper.roamOrange
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if symbol == L01RouteGlyph.name {
                        L01RouteGlyph()
                            .stroke(CheinColor.ground, style: StrokeStyle(lineWidth: glyph / 12, lineCap: .round, lineJoin: .round))
                            .frame(width: glyph, height: glyph)
                    } else {
                        Image(systemName: symbol)
                            .font(.chein(.title2, weight: .regular))
                            .foregroundStyle(CheinColor.ground)
                    }
                }
                .accessibilityHidden(true)
                Spacer(minLength: CheinRadius.xs)
                Text(verbatim: String(format: "NO.0%d", index + 1))
                    .font(.chein(.caption, weight: .medium).monospaced())
                    .foregroundStyle(CheinColor.ground)
            }
            .padding(CheinRadius.s)
            .frame(width: L01RoamMetric.stubWidth, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .leading)
            .background(tone)
            .overlay(alignment: .trailing) {
                L01RoamDash()
                    .stroke(CheinColor.ground.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .frame(width: 1.5)
            }
            VStack(alignment: .leading, spacing: 3) {
                // Native behaviour 3: one line as approved; the ticket grows (`fixedSize`) at the accessibility sizes.
                L01Text(title)
                    .font(.chein(.title3, weight: .heavy))
                    .foregroundStyle(CheinColor.ground)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                if let sub {
                    L01Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.ground.opacity(0.72))
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                if let live {
                    L01Text(live)
                        .font(.chein(.caption, weight: .medium).monospaced())
                        .tracking(1.5)
                        .foregroundStyle(CheinColor.ground.opacity(0.6))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.top, 4)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: L01RoamMetric.ticketWidth)
        .frame(minHeight: L01RoamMetric.ticketHeight)
        .fixedSize(horizontal: false, vertical: true)
        // `.xcx-ticket{background:#fff;color:#111}`: a white ticket body, not the cream ink.
        .background(CheinCityStamp.paper)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }
}

private struct L01RoamDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

/// White `.rpp-box` with the tile's 3D icon (`assets/roam-journey/passport/<key>.png`, contain, 74 %; goals 58 % with
/// a soft drop shadow); `big` is the grown card (`.rpp-open .ic img`: 62 % wide).
private struct L01RoamTileArt: View {
    let tile: L01Fixtures.PassTile
    let index: Int
    let big: Bool

    private var scale: CGFloat {
        if big { return 0.62 }
        return tile.id == "goals" ? 0.58 : 0.74
    }

    var body: some View {
        ZStack {
            CheinColor.primaryFill
            GeometryReader { geo in
                CheinPicture(L01Pictures.aPassportIcon(tile.id), mode: .fit)
                    .frame(width: geo.size.width * scale, height: geo.size.height * (big ? 0.42 : scale))
                    .position(x: geo.size.width / 2, y: geo.size.height * (big ? 0.38 : 0.5))
                    .shadow(color: CheinColor.settingsGround.opacity(tile.id == "goals" ? 0.22 : 0), radius: 4.5, y: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Empty / signed-out `.state-box`: icon disc, title, optional detail, optional white pill.
private struct L01RoamStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil

    /// Reference roam@signed-out: the proto.js halo box, no card.
    var body: some View {
        L01TabState(symbol: symbol, title: title, detail: detail, actionTitle: actionTitle, action: action)
            .accessibilityElement(children: .contain)
    }
}

/// The dark city map behind 漫游 (xcx-roam-root.js `.xcx-stage`): `map-9914601-dark.jpg` at 32 % on #1a1c20,
/// under the side and top/bottom shades that fade into the page ground.
private struct L01RoamMap: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            CheinColor.ground
            GeometryReader { geo in
                ZStack {
                    L01RoamMapTone.base
                    CheinPicture("gameplay/map-9914601-dark.jpg")
                        .frame(width: geo.size.width, height: geo.size.height)
                        .opacity(reduceTransparency ? 0.18 : 0.32)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .clipped()
            // `.shade`: 90deg #111 0 → .7 8 % → 0 26 % … 74 % → .7 92 % → 1, and 180deg 0 → .6 20 % → 0 34 % … 62 % → .9 78 % → 1.
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground, location: 0),
                    .init(color: CheinColor.ground.opacity(0.7), location: 0.08),
                    .init(color: CheinColor.ground.opacity(0), location: 0.26),
                    .init(color: CheinColor.ground.opacity(0), location: 0.74),
                    .init(color: CheinColor.ground.opacity(0.7), location: 0.92),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground, location: 0),
                    .init(color: CheinColor.ground.opacity(0.6), location: 0.2),
                    .init(color: CheinColor.ground.opacity(0), location: 0.34),
                    .init(color: CheinColor.ground.opacity(0), location: 0.62),
                    .init(color: CheinColor.ground.opacity(0.9), location: 0.78),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }
}

/// `.xcx-stage .map{background:#1a1c20}` under the map picture.
private enum L01RoamMapTone {
    static let base = Color(red: 0x1A / 255, green: 0x1C / 255, blue: 0x20 / 255)
}

#if DEBUG
#Preview("漫游 · 开始漫游") {
    L01FrameShell(page: "roam", state: "normal")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}
#endif

/// Prototype `IC.route` (24-unit box): two rings joined by an S path. The roam tickets and the 查看漫游数据 pill draw it
/// instead of an SF Symbol, like the HTML.
struct L01RouteGlyph: Shape {
    static let name = "chein.route"

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 24
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        var p = Path()
        p.addEllipse(in: CGRect(x: rect.minX + 3.6 * k, y: rect.minY + 3.6 * k, width: 4.8 * k, height: 4.8 * k))
        p.addEllipse(in: CGRect(x: rect.minX + 15.6 * k, y: rect.minY + 15.6 * k, width: 4.8 * k, height: 4.8 * k))
        p.move(to: pt(8.4, 6))
        p.addLine(to: pt(15, 6))
        p.addArc(center: pt(15, 9), radius: 3 * k, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: pt(9, 12))
        p.addArc(center: pt(9, 15), radius: 3 * k, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: pt(15.6, 18))
        return p
    }
}

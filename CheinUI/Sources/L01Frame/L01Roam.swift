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
    /// `.xcx-peek.fold`: the 附近活动 / 本城推荐 band folded down to its header.
    @State private var peekFolded = false
    /// `.xcx-peek-tabs`: 0 附近活动, 1 本城推荐.
    @State private var peekTab = 0
    @State private var taps = 0
    @State private var locNoteHeight: CGFloat = 0
    @State private var cardID: Int? = 0
    @State private var tileFrames: [String: CGRect] = [:]
    @State private var zoomTile: L01Fixtures.PassTile?
    @State private var zoomOn = false
    /// `passport-tile`: the 漫游记录 card held open (the prototype's `.xcx-open`), not on its way to the page.
    @State private var zoomHeld = false
    /// Live tickets and 附近活动 (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveRoam>? = nil
    /// Server passport totals; nil until read (or when the read fails), shown as dashes.
    @State private var livePassport: L01LivePassport?
    @State private var liveSignedIn = true
    @State private var reloads = 0
    @State private var recoverBusy = false

    /// The prototype state, or the one the live read answers. Location permission stays the prototype's
    /// (the old roam root asks for location itself; L03 owns the live map).
    private var shown: String {
        guard let live else { return state }
        // QA-206: a guest browses 开始漫游 (public routes and activities); only 漫游护照 asks to sign in.
        switch live {
        case .loading: return "loading"
        case .empty: return "empty"
        case .failed: return "error"
        case .loaded(let value): return value.tickets.isEmpty ? "empty" : "normal"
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
            let when = L01Live.shortTime(item.startDate)
            var activity = L01Fixtures.Activity(
                id: item.id,
                title: CheinCopy(zh: item.title, en: item.title),
                when: CheinCopy(zh: when, en: when),
                place: CheinCopy(zh: place, en: place)
            )
            activity.coverURL = item.coverURL
            switch item.productType {
            case 1: activity.tag = CheinCopy(zh: "城市定向", en: "City orienteering")
            case 2:
                activity.tag = CheinCopy(zh: "自由探索", en: "Free explore")
                activity.tagFree = true
            default: break
            }
            return activity
        }
    }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = nil
            return
        }
        liveSignedIn = provider.l01IsSignedIn
        if live == nil { live = .loading }
        let result = await provider.l01Roam()
        var passportResult: CheinLoad<L01LivePassport> = .empty
        if liveSignedIn { passportResult = await provider.l01Passport() }
        guard !Task.isCancelled else { return }
        live = result
        if case .loaded(let value) = passportResult { livePassport = value } else { livePassport = nil }
    }

    /// Prototype error detail, or the live read's message.
    private var roamErrorDetail: CheinCopy {
        if case .failed(let text)? = live {
            let copy = L01Live.failedCopy(text)
            return CheinCopy(zh: copy.zh, en: copy.en)
        }
        return CheinCopy(zh: "附近路线没有加载出来，检查网络后重试", en: "Nearby routes didn't load. Check your connection and try again.")
    }

    private var signedOut: Bool { shown == "signed-out" }
    private var passportOn: Bool { !signedOut && session.roamTab == 1 }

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
                            L01Text(CheinCopy(zh: "网络不稳定，足迹先记在这台手机上", en: "Weak connection. Your track is saved on this phone"))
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
                    // ref handoff/parity-ref-1220/roam.png: the segmented track inset 44 pt (`.xcx-tabs` 46 rpx + R4 seg).
                    CheinPaperSegmented(
                        [CheinCopy(zh: "开始漫游", en: "Start roaming").text(lang), CheinCopy(zh: "漫游护照", en: "Roam Passport").text(lang)],
                        index: Binding(
                            // Reference roam@signed-out: the gate is the 漫游护照 pane, so that segment reads selected.
                            get: { signedOut ? 1 : session.roamTab },
                            set: { next in withAnimation(CheinMotion.glass) { session.roamTab = next } }
                        )
                    )
                    .padding(.horizontal, 44 - CheinPaper.side)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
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
                        // The note takes its height out of the map window below, so 附近活动 keeps its place (reference
                        // roam@loc-error) instead of sliding under the tab bar.
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { locNoteHeight = $0 }
                    }
                    if signedOut {
                        // Prototype roam@signed-out: the chrome stays, the pane is the 登录后查看你的护照 gate.
                        L01RoamStateBox(
                            symbol: "person.fill",
                            title: CheinCopy(zh: "登录后查看你的护照", en: "Sign in to see your passport"),
                            detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Log in to Chein to sync your Tickets wallet, clubs, and city stamps"),
                            actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                        ) {
                            taps += 1
                            session.open("login")
                        }
                        // Reference roam@signed-out: the gate sits ~28 pt lower under the tabs.
                        .padding(.top, 28)
                        .transition(.opacity)
                    } else if session.roamTab == 0 {
                        startPane
                            .transition(.opacity)
                    } else if live != nil && !liveSignedIn {
                        L01RoamStateBox(
                            symbol: "person.fill",
                            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                            detail: CheinCopy(zh: "登录后开始漫游，点亮你走过的城市", en: "Sign in to start roaming and light up the cities you’ve walked"),
                            actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                        ) {
                            taps += 1
                            session.open("login")
                        }
                        .transition(.opacity)
                    } else if shown == "passport-error" {
                        passportError
                            .transition(.opacity)
                    } else if shown == "passport-loading" {
                        // `passport('passport-loading')`: fog header skeleton, today's letter, dashes for the four totals.
                        L01RoamIntroPassportLoading()
                            .transition(.opacity)
                    } else if shown == "passport-tile" {
                        VStack(alignment: .leading, spacing: 0) {
                            L01RoamIntroFogHead(skeleton: false)
                            VStack(alignment: .leading, spacing: 0) {
                                L01RoamIntroLetter()
                                passport
                            }
                            .overlay(alignment: .top) {
                                // `.xcx-open`: the 漫游记录 card held open over the page, under the fog header.
                                if zoomHeld {
                                    L01RoamIntroOpenCard()
                                        .padding(.horizontal, CheinSpace.side)
                                        .padding(.top, CheinRadius.s)
                                        .transition(.opacity)
                                }
                            }
                        }
                        .transition(.opacity)
                    } else if live == nil && !session.firstPassport {
                        // R4 (`zzzz-r4-1219f.js`): the 护照 segment is the roam-passport seal book on sample data.
                        L01RoamIntroCityPassport {
                            taps += 1
                            session.setState("roam", "tasks")
                        }
                        .transition(.opacity)
                    } else {
                        passport
                            .transition(.opacity)
                    }
                }
            }
            .onPreferenceChange(L01RoamTileFrames.self) { tileFrames = $0 }
        }
        .background {
            // `.screen[data-page="roam"].pp-on{background:#000}`: 漫游护照 sits on plain black; the map fades out (.25 s).
            ZStack {
                CheinColor.settingsGround
                // Reference roam@signed-out: the passport gate sits on the plain ground too.
                L01RoamMap()
                    .opacity(passportOn || signedOut ? 0 : 1)
            }
            .animation(CheinMotion.sheet, value: passportOn)
            .ignoresSafeArea()
        }
        .overlay { passportZoom }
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
        .task(id: reloads) { await load() }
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
        zoomHeld = next == "passport-tile"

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
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Button {
                taps += 1
                session.open(signedOut ? "login" : "me")
            } label: {
                L01CurrentAvatar(size: L01RoamMetric.avatar)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .accessibilityIdentifier("roam.profile")
            .accessibilityLabel(Text(CheinCopy(zh: "打开我的", en: "Open profile").text(lang)))
            // `.xcx-title` 54 rpx ≈ 28 pt bold, 20 pt under the avatar.
            L01Text(CheinCopy(zh: "漫游", en: "Roam"))
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var recoverBanner: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L01Text(CheinCopy(zh: "上次漫游需要确认", en: "The last roam needs confirmation"))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "本机漫游记录暂时无法读取，请重试确认", en: "The roam record on this device can't be read right now. Retry the confirmation."))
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

    private var passportError: some View {
        L01RoamStateBox(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "漫游护照读取失败", en: "Couldn’t load Roam Passport"),
            detail: CheinCopy(zh: "网络开小差了，再试一次", en: "Network hiccup, try again"),
            actionTitle: CheinCopy(zh: "重试", en: "Retry")
        ) {
            taps += 1
            session.setState("roam", "normal")
        }
    }

    // MARK: 开始漫游

    /// Prototype roam states keep the mode cards; loading / error / no-permission / empty live in the 附近活动 band.
    @ViewBuilder
    private var startPane: some View {
        modeCards
        Color.clear
            .frame(height: shown == "loc-error" ? max(0, L01RoamMetric.mapWindow - locNoteHeight) : L01RoamMetric.mapWindow)
            .accessibilityHidden(true)
        if peekFolded {
            // `.xcx-gap{flex:1}` + `.xcx-peek.fold`: the folded header keeps its place above the dock,
            // the band's card height left as space above it.
            Color.clear.frame(height: L01RoamMetric.cardHeight + CheinRadius.xs).accessibilityHidden(true)
        }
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
                } else if peekTab == 1 {
                    peekEmpty(CheinCopy(zh: "本城推荐暂未开放", en: "City picks aren't available yet"))
                } else if shown == "empty" || activityCards.isEmpty {
                    peekEmpty(CheinCopy(zh: "附近暂无活动", en: "No events nearby"))
                } else {
                    activities
                }
            }
            .transition(.opacity)
        }
        Color.clear.frame(height: CheinSpace.rowHeight).accessibilityHidden(true)
    }

    /// Loading: the first open waits for nearby events; one card-shaped placeholder per visible slot.
    private var peekSkeleton: some View {
        HStack(spacing: CheinRadius.s) {
            CheinRadius.continuous(CheinRadius.m).fill(CheinColor.surface)
                .frame(maxWidth: .infinity, minHeight: L01RoamMetric.cardHeight)
            CheinRadius.continuous(CheinRadius.m).fill(CheinColor.surface)
                .frame(width: CheinSpace.side * 3, height: L01RoamMetric.cardHeight)
        }
        .padding(.leading, CheinSpace.side)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    /// `P.ui.error` in the band: 出错了 and a full-width 重试 (the live read's message is read out to VoiceOver).
    private var peekError: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "出错了", en: "Something went wrong"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHint(Text(roamErrorDetail.text(lang)))
            CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) {
                taps += 1
                if live != nil {
                    reloads += 1
                } else {
                    session.setState("roam", "normal")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func peekNote(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: L01RoamMetric.cardHeight)
            .background(
                LinearGradient(colors: [CheinColor.surface, CheinColor.settingsGround], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.m)
            )
            .padding(.horizontal, CheinSpace.side)
    }

    /// `.xcx-empty`: opens the map to look around. The official routes do not depend on where the player is, so the card
    /// offers them instead of ending at "nothing nearby".
    private func peekEmpty(_ title: CheinCopy) -> some View {
        VStack(spacing: 0) {
            peekEmptyMap(title)
            Rectangle().fill(CheinColor.separator).frame(height: 0.5).accessibilityHidden(true)
            Button {
                taps += 1
                session.open("official-routes")
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    L01Text(CheinCopy(zh: "官方路线", en: "Official routes"))
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01CardTap())
            .accessibilityIdentifier("roam.empty.officialRoutes")
        }
        .frame(minHeight: L01RoamMetric.cardHeight)
        .background(
            LinearGradient(colors: [CheinColor.surface, CheinColor.settingsGround], startPoint: .top, endPoint: .bottom),
            in: CheinRadius.continuous(CheinRadius.m)
        )
        .padding(.horizontal, CheinSpace.side)
    }

    private func peekEmptyMap(_ title: CheinCopy) -> some View {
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
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: L01RoamMetric.cardHeight - CheinHit.minimum, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01CardTap())
    }

    /// `.xcx-cards`: the three mode tickets of the mini-program roam root.
    private var modeCards: some View {
        let cards = L01RoamMode.all
        return VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: CheinRadius.s) {
                    ForEach(cards) { card in
                        Button {
                            taps += 1
                            if card.id == 0 && shown == "continue" {
                                // `tickets('continue')`: 继续漫游 resumes the walking map.
                                session.setState("roam", "map")
                            } else {
                                session.open(card.page)
                            }
                        } label: {
                            L01RoamTicket(
                                index: card.id,
                                symbol: card.symbol,
                                title: card.id == 0 && shown == "continue" ? CheinCopy(zh: "继续漫游", en: "Continue roaming") : card.title,
                                sub: card.sub,
                                live: card.id == 1 && shown == "teams-live" ? CheinCopy(zh: "附近 2 支队伍在组队", en: "2 teams forming nearby") : nil
                            )
                        }
                        .buttonStyle(L01CardTap())
                        .accessibilityIdentifier(card.identifier)
                        .accessibilityLabel(Text(card.label.text(lang)))
                        .id(card.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $cardID)
            HStack(spacing: 5) {
                ForEach(cards) { card in
                    Capsule()
                        .fill(card.id == (cardID ?? 0) ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: card.id == (cardID ?? 0) ? 16 : 6, height: 6)
                }
            }
            .animation(CheinMotion.push, value: cardID)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, 4)
            .accessibilityHidden(true)
        }
    }

    /// `.xcx-peek-h`: 附近活动 / 本城推荐 tabs and the fold chevron.
    private var sectionHead: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            ForEach(0..<2, id: \.self) { index in
                Button {
                    taps += 1
                    withAnimation(CheinMotion.glass) {
                        peekTab = index
                        peekFolded = false
                    }
                } label: {
                    L01Text(index == 0 ? CheinCopy(zh: "附近活动", en: "Nearby events") : CheinCopy(zh: "本城推荐", en: "City picks"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(peekTab == index ? CheinColor.textPrimary : CheinColor.textTertiary)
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
                withAnimation(CheinMotion.sheet) { peekFolded.toggle() }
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
        .padding(.top, CheinSpace.sectionTop - CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
    }

    private var activities: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: CheinRadius.s) {
                ForEach(Array(activityCards.enumerated()), id: \.element.id) { index, activity in
                    L01Hold(make: { session.cardHoldMenu(page: "activity-detail", params: ["id": activity.id]) }) {
                        Button {
                            session.consumeTap {
                                taps += 1
                                if live == nil {
                                    // Sample cards: the prototype's `{ state: 'entry-activity' }` sheet.
                                    session.setState("roam", "entry-activity")
                                } else {
                                    session.open("activity-detail", params: ["id": activity.id], fromCard: true)
                                }
                            }
                        } label: {
                            bandCard(picture: activity.picture, coverURL: activity.coverURL, tag: activity.tag, tagFree: activity.tagFree,
                                     title: activity.title, caption: L01RoamCopy.caption(activity))
                        }
                        .buttonStyle(L01CardTap())
                        .accessibilityLabel(Text(activity.title.text(lang) + "，" + L01RoamCopy.caption(activity).text(lang)))
                        .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
                    }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    /// `peek('city')`: the 本城推荐 place cards (`CITY`), each opening the `entry-place` sheet.
    private var cityCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: CheinRadius.s) {
                ForEach(L01Fixtures.introCity) { place in
                    Button {
                        taps += 1
                        session.setState("roam", "entry-place")
                    } label: {
                        bandCard(picture: place.picture, coverURL: nil, tag: place.category, tagFree: false,
                                 title: place.name, caption: place.reason)
                    }
                    .buttonStyle(L01CardTap())
                    .accessibilityLabel(Text(CheinCopy(zh: "打开 ", en: "Open ").text(lang) + place.name.text(lang)))
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    /// `.xcx-ac`: cover, black fade from 30 %, tag chip, 15.5 pt bold title, 12 pt place line.
    private func bandCard(picture: String, coverURL: String?, tag: CheinCopy?, tagFree: Bool, title: CheinCopy, caption: CheinCopy) -> some View {
        ZStack(alignment: .bottomLeading) {
            L01LivePicture(local: picture, url: coverURL)
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0), location: 0.3),
                    .init(color: Color.black.opacity(0.8), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                if let tag {
                    Text(tag.text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(Color.black)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(tagFree ? L01RoamTone.free : L01RoamTone.place,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(.bottom, 4)
                }
                L01Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                L01Text(caption)
                    .font(.chein(.caption))
                    .foregroundStyle(Color.white.opacity(0.7))
                    .lineLimit(1)
                    .padding(.top, 4)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .frame(width: L01RoamMetric.cardWidth, height: L01RoamMetric.cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: 14.5, style: .continuous))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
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
            if (live == nil || livePassport != nil) && shown != "passport-tile" {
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
                                session.open(play.page, fromCard: true)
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
        if zoomHeld {
            // `passport-tile`: the held card gives way and the tapped tile's page opens.
            withAnimation(CheinMotion.push) { zoomHeld = false }
            session.open(tile.page, fromCard: true)
            return
        }
        guard zoomTile == nil else { return }
        if reduceMotion {
            session.open(tile.page, fromCard: true)
            return
        }
        zoomOn = false
        zoomTile = tile
        DispatchQueue.main.async {
            withAnimation(CheinMotion.push) { zoomOn = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.passportOpen) {
            session.open(tile.page, fromCard: true)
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
        return (calendar.component(.weekday, from: Date()) + 5) % 7
    }

    private func on(_ index: Int) -> Bool {
        guard live != nil else { return index < 6 }
        return index <= todayIndex && index > todayIndex - streak
    }

    var body: some View {
        let days = live == nil ? "6" : text(live?.streakDays)
        let level = live == nil ? "6" : text(live?.level)
        let marks = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        let walked = (0..<7).filter(on).count
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L01Text(CheinCopy(zh: "🔥 连续漫游 \(days) 天", en: "🔥 Roam streak \(days) days"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(streak > 0
                        ? CheinCopy(zh: "明天继续漫游就是 \(streak + 1) 天", en: "Roam tomorrow for \(streak + 1) days")
                        : CheinCopy(zh: "今天走一走，开始连续漫游", en: "Walk today to start a streak"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
                    Text(verbatim: "Lv.\(level)")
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
                        .foregroundStyle(on(index) ? CheinColor.surface : CheinColor.textPrimary.opacity(0.5))
                        .frame(maxWidth: .infinity, minHeight: CheinRadius.l)
                        .background(on(index) ? CheinColor.warning : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                }
            }
            .accessibilityHidden(true)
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
    static let cardWidth: CGFloat = 289
    static let cardHeight: CGFloat = 177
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

private enum L01RoamCopy {
    static func caption(_ activity: L01Fixtures.Activity) -> CheinCopy {
        switch activity.id {
        case "a1": return CheinCopy(zh: "今晚 19:30 · 外滩 · 2.1 km", en: "Tonight 19:30 · The Bund · 2.1 km")
        case "a2": return CheinCopy(zh: "周六 14:00 · 武康路 · 3.4 km", en: "Sat 14:00 · Wukang Road · 3.4 km")
        case "a3": return CheinCopy(zh: "周日 10:00 · 豫园 · 5.0 km", en: "Sun 10:00 · Yu Garden · 5.0 km")
        default:
            // `.xcx-ac small`: the meeting place (with distance); the start time only when no place was sent.
            if !activity.place.zh.isEmpty { return activity.place }
            return activity.when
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
                L01Text(title)
                    .font(.chein(.title3, weight: .heavy))
                    .foregroundStyle(CheinColor.ground)
                    .lineLimit(1)
                if let sub {
                    L01Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.ground.opacity(0.72))
                        .lineLimit(1)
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
        L01ClubsStateBox(symbol: symbol, title: title, detail: detail, actionTitle: actionTitle, halo: true, action: action)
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

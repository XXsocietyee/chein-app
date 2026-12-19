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
    @State private var citySheet = false
    @State private var pinTaps = 0
    @State private var taps = 0
    @State private var ticketID: String? = L01Fixtures.topics.first?.id
    @State private var tileFrames: [String: CGRect] = [:]
    @State private var zoomTile: L01Fixtures.PassTile?
    @State private var zoomOn = false
    /// Live tickets and 附近活动 (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveRoam>? = nil
    @State private var liveSignedIn = true
    @State private var reloads = 0
    @State private var recoverBusy = false
    /// Live 漫游护照 readings; nil until read (or without a provider).
    @State private var livePassport: L01LivePassport?

    /// The prototype state, or the one the live read answers. Location permission stays the prototype's
    /// (the old roam root asks for location itself; L03 owns the live map).
    private var shown: String {
        guard let live else { return state }
        if !liveSignedIn { return "signed-out" }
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

    private var ticketTopics: [L01Fixtures.Topic] {
        guard let liveRoam else { return Array(L01Fixtures.topics.prefix(3)) }
        return liveRoam.tickets.prefix(3).map { item in
            var topic = L01Fixtures.Topic(
                id: item.id,
                title: CheinCopy(zh: item.title, en: item.title),
                sub: CheinCopy(zh: item.sub, en: item.sub),
                tag: CheinCopy(zh: item.tagZh, en: item.tagEn),
                meta: CheinCopy(zh: item.metaZh, en: item.metaEn)
            )
            topic.coverURL = item.coverURL
            return topic
        }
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
            return activity
        }
    }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = nil
            return
        }
        liveSignedIn = provider.l01IsSignedIn
        guard liveSignedIn else {
            live = .empty
            return
        }
        if live == nil { live = .loading }
        let result = await provider.l01Roam()
        guard !Task.isCancelled else { return }
        live = result
        if case .loaded(let passport) = await provider.l01Passport(), !Task.isCancelled { livePassport = passport }
        if let first = ticketTopics.first?.id, !ticketTopics.contains(where: { $0.id == ticketID }) { ticketID = first }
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
    private var showsPins: Bool { shown != "signed-out" && shown != "no-permission" && shown != "loading" && shown != "error" }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                header
                if signedOut {
                    L01RoamStateBox(
                        symbol: "person.fill",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "登录后开始漫游，点亮你走过的城市", en: "Sign in to start roaming and light up the cities you’ve walked"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                    ) {
                        taps += 1
                        session.open("login")
                    }
                } else if shown == "loading" {
                    // State gap (create area): the first open waits for nearby routes and the passport.
                    L01ClubsSkeleton(kind: .cards)
                        .padding(.top, CheinSpace.side)
                } else if shown == "error" {
                    L01RoamStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: roamErrorDetail,
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        taps += 1
                        if live != nil {
                            reloads += 1
                        } else {
                            session.setState("roam", "normal")
                        }
                    }
                } else if shown == "no-permission" {
                    L01RoamStateBox(
                        symbol: "location.slash",
                        title: CheinCopy(zh: "需要定位才能开始漫游", en: "Location is required to start roaming"),
                        detail: CheinCopy(zh: "请开启定位后重试", en: "Turn on location and try again"),
                        actionTitle: CheinCopy(zh: "去设置", en: "Go to settings")
                    ) {
                        taps += 1
                        session.askConfirm(L01Ask(
                            title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?"),
                            message: CheinCopy(zh: "用于显示附近路线和点亮城市地图", en: "Used to show nearby routes and light up the city map"),
                            confirm: CheinCopy(zh: "允许", en: "Allow"),
                            action: { session.setState("roam", "normal") }
                        ))
                    }
                } else if shown == "denied" {
                    L01RoamStateBox(
                        symbol: "lock.fill",
                        title: CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now")
                    )
                } else {
                    if shown == "recover" {
                        recoverBanner
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                    }
                    L01RoamPlainTabs(
                        titles: [CheinCopy(zh: "开始漫游", en: "Start roaming"), CheinCopy(zh: "漫游护照", en: "Roam Passport")],
                        index: Binding(
                            get: { session.roamTab },
                            set: { next in withAnimation(CheinMotion.glass) { session.roamTab = next } }
                        )
                    )
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 2)
                    .padding(.bottom, CheinRadius.s)
                    if session.roamTab == 0 {
                        startPane
                            .transition(.opacity)
                    } else if shown == "passport-error" {
                        passportError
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
                L01RoamMap()
                    .opacity(passportOn ? 0 : 1)
            }
            .animation(CheinMotion.sheet, value: passportOn)
            .ignoresSafeArea()
        }
        .overlay { passportZoom }
        .task(id: reloads) { await load() }
        .onAppear {
            if state == "passport-error" { session.roamTab = 1 }
        }
        .onChange(of: state) { _, next in
            if next == "passport-error" { session.roamTab = 1 }
        }
        .sheet(isPresented: $citySheet) {
            L01HomeCitySheet(isPresented: $citySheet)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .cheinHaptic(.light, trigger: taps)
    }

    // MARK: header — the large title sits on the row of the right-hand glass buttons

    private var header: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            L01Text(CheinCopy(zh: "漫游", en: "Roam"))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            // Prototype glass button with the filled teardrop pin (`ic('pin')`), not SF `mappin`.
            Button {
                pinTaps += 1
                citySheet = true
            } label: {
                L01APin(style: .body)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .background(.ultraThinMaterial, in: Circle())
            .accessibilityLabel(Text(CheinCopy(zh: "定位", en: "Location").text(lang)))
            .cheinHaptic(.selection, trigger: pinTaps)
            L01IconButton(system: "map", label: CheinCopy(zh: "地图", en: "Maps")) {
                session.open("roam-map")
            }
            .background(.ultraThinMaterial, in: Circle())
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

    @ViewBuilder
    private var startPane: some View {
        if shown == "empty" {
            L01RoamStateBox(
                symbol: "point.topleft.down.to.point.bottomright.curvepath",
                title: CheinCopy(zh: "还没有漫游路线", en: "No Roam routes yet"),
                detail: CheinCopy(zh: "从附近活动或主题里选一条，开始你的第一次漫游", en: "Pick one from nearby events or themes to start your first roam"),
                actionTitle: CheinCopy(zh: "去看看主题", en: "See themes")
            ) {
                taps += 1
                session.open("topic-list")
            }
        } else {
            tickets
        }
        mapWindow
        sectionHead
        activities
        Color.clear.frame(height: CheinSpace.rowHeight).accessibilityHidden(true)
    }

    private var tickets: some View {
        let topics = ticketTopics
        return VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: CheinRadius.s) {
                    ForEach(Array(topics.enumerated()), id: \.element.id) { index, topic in
                        L01Hold(make: { session.ticketHoldMenu(params: ["id": topic.id]) }) {
                            Button {
                                session.consumeTap {
                                    taps += 1
                                    session.open("play-hub", params: ["id": topic.id], fromCard: true)
                                }
                            } label: {
                                L01RoamTicket(index: index, title: topic.title, sub: topic.sub)
                            }
                            .buttonStyle(L01CardTap())
                            .accessibilityLabel(Text(topic.title.text(lang) + "，" + topic.sub.text(lang)))
                            .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $ticketID)
            HStack(spacing: 5) {
                ForEach(topics) { topic in
                    Capsule()
                        .fill(topic.id == ticketID ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: topic.id == ticketID ? 16 : 6, height: 6)
                }
            }
            .animation(CheinMotion.push, value: ticketID)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, 4)
            .accessibilityHidden(true)
        }
    }

    /// `.roam-mapwin`: an open 176 pt window onto the map; the pins live only inside it (AUDIT-5 P1-16).
    private var mapWindow: some View {
        GeometryReader { geo in
            ZStack {
                Color.clear
                if showsPins {
                    L01RoamMe()
                        .position(x: geo.size.width * 0.52, y: geo.size.height * 0.50)
                    pin("flag.fill", x: 0.22, y: 0.30, page: "activity-detail", in: geo.size)
                    pin("camera.fill", x: 0.80, y: 0.24, page: "activity-detail", in: geo.size)
                    pin("star.fill", x: 0.68, y: 0.70, page: "activity-detail", in: geo.size)
                    pin("point.topleft.down.to.point.bottomright.curvepath", x: 0.32, y: 0.72, page: "roam-start", id: "roam.startPin", in: geo.size)
                }
            }
        }
        .frame(height: L01RoamMetric.mapWindow)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "地图", en: "Maps").text(lang)))
    }

    private func pin(_ symbol: String, x: CGFloat, y: CGFloat, page: String, id: String? = nil, in size: CGSize) -> some View {
        Button {
            taps += 1
            session.open(page)
        } label: {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - 14, height: CheinHit.minimum - 14)
                .background(.ultraThinMaterial, in: Circle())
                .background(CheinColor.textPrimary.opacity(0.14), in: Circle())
                .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.35), lineWidth: 1))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Circle())
        }
        .buttonStyle(L01PressStyle(scale: 0.88))
        .accessibilityLabel(Text(CheinCopy(zh: "地图标记", en: "Map marker").text(lang)))
        .modifier(L01OptionalIdentifier(id: id))
        .position(x: size.width * x, y: size.height * y)
    }

    private var sectionHead: some View {
        HStack(alignment: .center) {
            L01Text(CheinCopy(zh: "附近活动", en: "Nearby events"))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            Button {
                taps += 1
                session.open("activity-list")
            } label: {
                HStack(spacing: 2) {
                    Text(CheinCopy(zh: "全部", en: "All").text(lang))
                        .font(.chein(.subhead))
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01HomeFadeStyle())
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
                                session.open("activity-detail", params: ["id": activity.id], fromCard: true)
                            }
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                L01HomePhoto(activity.picture)
                                L01LiveCoverOverlay(url: activity.coverURL)
                                LinearGradient(
                                    stops: [
                                        .init(color: CheinColor.settingsGround.opacity(0), location: 0.45),
                                        .init(color: CheinColor.settingsGround.opacity(0.42), location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    L01Text(activity.title)
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                    L01Text(L01RoamCopy.caption(activity))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                                .multilineTextAlignment(.leading)
                                .padding(.horizontal, CheinSpace.side - 2)
                                .padding(.bottom, CheinRadius.s)
                            }
                            .frame(width: L01RoamMetric.cardWidth, height: L01RoamMetric.cardHeight)
                            .clipShape(CheinRadius.continuous(CheinRadius.m))
                            .contentShape(CheinRadius.continuous(CheinRadius.m))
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

    // MARK: 漫游护照 (passport.js)

    private func passportValue(_ stat: L01Fixtures.PassStat) -> String {
        // Live: server passport totals; unknown is a dash, never a sample number.
        if live != nil {
            guard let p = livePassport else { return "—" }
            switch stat.id {
            case "trips": return p.trips.map(String.init) ?? "—"
            case "shops": return p.shops.map(String.init) ?? "—"
            case "days": return p.days.map(String.init) ?? "—"
            default: return p.kilometers.map { String(format: "%.1f", $0) } ?? "—"
            }
        }
        guard session.firstPassport else { return stat.value }
        if stat.id == "days" { return "1" }
        if stat.id == "km" { return "0.0" }
        return "0"
    }

    private func passportDetail(_ tile: L01Fixtures.PassTile) -> CheinCopy {
        if live != nil { return CheinCopy(zh: "", en: "") }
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
                            session.open(play.page, fromCard: true)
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
    static let ticketWidth: CGFloat = 310
    static let ticketHeight: CGFloat = 96
    static let stubWidth: CGFloat = 84
    /// `.pcard` 250 × 170 on 漫游.
    static let cardWidth: CGFloat = 250
    static let cardHeight: CGFloat = 170
    /// `.rpp-box` 308 rpx, `.rpp-trip` 615 × 398 rpx at 0.52 pt/rpx.
    static let tile: CGFloat = 160
    static let tileRadius: CGFloat = 14
    static let tripWidth: CGFloat = 320
    static let tripHeight: CGFloat = 207
}

private enum L01RoamCopy {
    static func caption(_ activity: L01Fixtures.Activity) -> CheinCopy {
        switch activity.id {
        case "a1": return CheinCopy(zh: "今晚 19:30 · 外滩 · 2.1 km", en: "Tonight 19:30 · The Bund · 2.1 km")
        case "a2": return CheinCopy(zh: "周六 14:00 · 武康路 · 3.4 km", en: "Sat 14:00 · Wukang Road · 3.4 km")
        case "a3": return CheinCopy(zh: "周日 10:00 · 豫园 · 5.0 km", en: "Sun 10:00 · Yu Garden · 5.0 km")
        default: return CheinCopy(zh: activity.when.zh + " · " + activity.place.zh, en: activity.when.en + " · " + activity.place.en)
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

/// `.ticket`: glass stub ticket with a coloured edge, tinted stub and a dashed tear line.
private struct L01RoamTicket: View {
    let index: Int
    let title: CheinCopy
    let sub: CheinCopy

    private var tone: Color {
        switch index {
        case 0: return CheinColor.success
        case 1: return CheinColor.accent
        default: return CheinColor.warning
        }
    }

    private var symbol: String {
        ["point.topleft.down.to.point.bottomright.curvepath", "safari", "flag"][min(index, 2)]
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbol)
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(tone)
                Spacer(minLength: CheinRadius.xs)
                Text(verbatim: String(format: "NO.0%d", index + 1))
                    .font(.chein(.caption, weight: .semibold).monospaced())
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.leading, CheinSpace.side - 2)
            .padding(.trailing, CheinRadius.xs + 2)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs + 2)
            .frame(width: L01RoamMetric.stubWidth, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .leading)
            .background(tone.opacity(0.14))
            .overlay(alignment: .trailing) {
                L01RoamDash()
                    .stroke(CheinColor.textPrimary.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .frame(width: 1.5)
            }
            VStack(alignment: .leading, spacing: 2) {
                L01Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(sub)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .padding(CheinSpace.side - 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: L01RoamMetric.ticketWidth)
        .frame(minHeight: L01RoamMetric.ticketHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(CheinColor.surface.opacity(0.78))
        .background(.ultraThinMaterial)
        .overlay(alignment: .leading) {
            Rectangle().fill(tone).frame(width: 4)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
        .shadow(color: CheinColor.settingsGround.opacity(0.35), radius: 14, y: 10)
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

/// `.roam-me`: the blue position dot with its 2.4 s pulse ring.
private struct L01RoamMe: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let p = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
            let eased = 1 - pow(1 - p, 3)
            ZStack {
                Circle()
                    .fill(CheinColor.accent.opacity(0.25))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .scaleEffect(reduceMotion ? 1 : 0.4 + 1.2 * eased)
                    .opacity(reduceMotion ? 0.6 : 1 - eased)
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: 3))
            }
        }
        .accessibilityHidden(true)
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
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s + 2) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            if let detail {
                L01Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: CheinSpace.rowHeight * 4)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.card)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
                .padding(.top, CheinRadius.xs + 2)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .padding(.horizontal, CheinRadius.card)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side * 1.75)
        .accessibilityElement(children: .contain)
    }
}

/// The dark city map behind 漫游 (`map-9914601-dark.jpg`, brightened), with the side and top/bottom vignettes.
private struct L01RoamMap: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        // `.amb>i.map{background:#111}` + `.amb>i.map>b{filter:brightness(1.6) contrast(1.15) saturate(1.1);
        // opacity:.85;background-position:center 40%}` + the `::after` side and top/bottom vignettes.
        ZStack {
            CheinColor.ground
            GeometryReader { geo in
                CheinPicture("gameplay/map-9914601-dark.jpg")
                    .frame(width: geo.size.width, height: geo.size.height * 1.1)
                    .offset(y: -geo.size.height * 0.04)
                    // CSS brightness(1.6) multiplies channels. SwiftUI brightness adds a constant.
                    .brightness(reduceTransparency ? -0.1 : 0.1875)
                    .contrast(reduceTransparency ? 1.15 : 1.84)
                    .saturation(1.1)
                    .opacity(0.85)
            }
            .clipped()
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.85), location: 0),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.08),
                    .init(color: CheinColor.ground.opacity(0), location: 0.26),
                    .init(color: CheinColor.ground.opacity(0), location: 0.74),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.92),
                    .init(color: CheinColor.ground.opacity(0.85), location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.9), location: 0),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.2),
                    .init(color: CheinColor.ground.opacity(0), location: 0.34),
                    .init(color: CheinColor.ground.opacity(0), location: 0.7),
                    .init(color: CheinColor.ground.opacity(0.45), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }
}

import SwiftUI
import CheinDesign

struct L02SearchMap: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var query = ""
    @State private var layer = 0
    @State private var selected: String?
    @State private var showList = false
    @State private var showFilter = false
    @State private var showArea = false
    @State private var searchingArea = false
    @State private var address: (String, String)?
    @State private var askLocation = false

    private var live: String { mode.isEmpty ? state : mode }
    private var points: [L02MapPoint] {
        guard live != "empty", live != "error", live != "loading" else { return [] }
        return L02Map.points.filter { point in
            if layer == 1 { return !point.merchant }
            if layer == 2 { return point.merchant }
            return true
        }
    }

    var body: some View {
        ZStack {
            map
            VStack {
                top
                if live == "offline" {
                    L02Banner(text: L02Copy.offline.text(lang), actionTitle: CheinCopy(zh: "重试连接", en: "Retry connection").text(lang)) {
                        mode = "normal"
                    }
                }
                if showArea, live == "normal" || live == "offline" || live == "no-permission" {
                    L02Pill(title: searchingArea ? CheinCopy(zh: "正在搜索…", en: "Searching…").text(lang) : CheinCopy(zh: "搜索这片区域", en: "Search this area").text(lang)) {
                        searchingArea = true
                        Task {
                            try? await Task.sleep(nanoseconds: L02Timing.toast)
                            searchingArea = false
                            showArea = false
                            session.say(CheinCopy(zh: "这片区域有 \(points.count) 个结果", en: "This area has \(points.count) results"), lang)
                        }
                    }
                }
                Spacer()
                caption
            }
            if live == "no-permission" {
                VStack {
                    Spacer()
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: "mappin")
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(CheinCopy(zh: "定位权限未开启", en: "Location permission is off").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        L02Pill(title: L02Copy.settings.text(lang)) { askLocation = true }
                    }
                    .padding(CheinSpace.side)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(CheinSpace.side)
                }
            } else {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        L02IconButton(system: "location", label: CheinCopy(zh: "定位到当前位置", en: "Locate me")) {
                            session.say(CheinCopy(zh: "已定位到当前位置", en: "Located at current position"), lang)
                        }
                        .background(.ultraThinMaterial, in: Circle())
                        .padding(CheinSpace.side)
                    }
                }
            }
            if showList { listSheet }
            if let id = selected, let point = L02Map.points.first(where: { $0.id == id }) {
                detail(point)
            }
            if showFilter {
                L02FilterSheet(map: true, onClose: { showFilter = false }) {
                    showFilter = false
                    mode = "loading"
                    Task {
                        try? await Task.sleep(nanoseconds: L02Timing.toast)
                        mode = "normal"
                    }
                }
            }
            if let address {
                L02AddressPanel(name: address.0, address: address.1, onClose: { self.address = nil }) { outcome in
                    self.address = nil
                    session.say(outcome, lang)
                }
            }
            if askLocation {
                L02ConfirmCard(
                    title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?").text(lang),
                    message: CheinCopy(zh: "在系统设置中允许定位后，地图会显示你附近的活动和据点。", en: "After you allow location in system settings, the map shows events and bases near you.").text(lang),
                    confirm: L02Copy.settings.text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    onConfirm: {
                        askLocation = false
                        mode = "normal"
                    },
                    onCancel: { askLocation = false }
                )
            }
        }
        .l02Screen()
        .onAppear { if mode.isEmpty { mode = state } }
        .gesture(
            DragGesture(minimumDistance: CheinSpace.sectionTop)
                .onEnded { _ in showArea = true }
        )
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.ground
                Capsule()
                    .fill(CheinColor.surface)
                    .frame(width: geo.size.width, height: CheinSpace.sectionTop)
                    .rotationEffect(.degrees(12))
                Capsule()
                    .fill(CheinColor.surface)
                    .frame(width: CheinSpace.sectionTop, height: geo.size.height)
                if live != "no-permission" {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                        .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: CheinRadius.xs / 2))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .accessibilityLabel(Text(CheinCopy(zh: "我的位置", en: "My location").text(lang)))
                }
                ForEach(points) { point in
                    Button {
                        selected = point.id
                    } label: {
                        Image(systemName: point.merchant ? "storefront" : "flag")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(point.merchant ? CheinColor.primaryText : CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(point.merchant ? CheinColor.warning : CheinColor.primaryFill, in: Circle())
                            .overlay {
                                if selected == point.id {
                                    Circle().stroke(CheinColor.accent, lineWidth: CheinRadius.xs / 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("\(point.label.text(lang)) \(point.name.text(lang))"))
                    .position(x: geo.size.width * point.x, y: geo.size.height * point.y)
                }
                VStack {
                    HStack {
                        Spacer()
                        VStack(spacing: CheinSpace.cardGap) {
                            ForEach(Array([L02Copy.all, L02Copy.events, L02Copy.shops].enumerated()), id: \.offset) { index, item in
                                L02ChipButton(title: item.text(lang), isOn: layer == index) { layer = index }
                            }
                        }
                        .padding(CheinSpace.cardGap)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    Spacer()
                }
                .padding(CheinSpace.side)
                .padding(.top, CheinSpace.rowHeight)
            }
        }
        .ignoresSafeArea()
    }

    private var top: some View {
        HStack(spacing: CheinSpace.cardGap) {
            CheinBackButton { session.pop() }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                TextField(CheinCopy(zh: "搜索路线、地点等", en: "Search routes, places, etc.").text(lang), text: $query)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .onSubmit { runSearch() }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
            L02IconButton(system: "line.3.horizontal.decrease", label: CheinCopy(zh: "筛选地图结果", en: "Filter map results")) {
                showFilter = true
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var caption: some View {
        Button {
            if live == "error" {
                mode = "loading"
                Task {
                    try? await Task.sleep(nanoseconds: L02Timing.toast)
                    mode = "normal"
                }
            } else {
                showList = true
            }
        } label: {
            Text(captionText)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(live == "error" ? CheinColor.destructive : CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.cta)
                .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var captionText: String {
        switch live {
        case "loading": return CheinCopy(zh: "附近活动", en: "Nearby events").text(lang)
        case "error": return CheinCopy(zh: "活动加载失败，点此重试", en: "Couldn't load events. Tap to retry.").text(lang)
        case "empty": return CheinCopy(zh: "这一带还没有活动", en: "No events around here yet").text(lang)
        default:
            return CheinCopy(zh: "查看全部 \(points.count) 个结果 · 1 个活动只在列表显示", en: "View all \(points.count) results · 1 event is list-only").text(lang)
        }
    }

    private var listSheet: some View {
        L02Cover(title: live == "normal" || live == "no-permission" || live == "offline" ? CheinCopy(zh: "全部 \(L02Map.points.count) 个结果", en: "All \(L02Map.points.count) results").text(lang) : CheinCopy(zh: "搜索结果", en: "Search results").text(lang), onClose: { showList = false }) {
            if live == "error" {
                L02StateBox(title: CheinCopy(zh: "活动加载失败", en: "Couldn't load event").text(lang), detail: L02Copy.net.text(lang), action: { mode = "normal"; showList = false }, actionTitle: L02Copy.retry.text(lang))
            } else if live == "empty" {
                L02StateBox(title: CheinCopy(zh: "这一带还没有活动", en: "No events around here yet").text(lang), detail: CheinCopy(zh: "拖动地图或调整筛选再看看", en: "Drag the map or change the filters").text(lang), action: nil, actionTitle: nil)
            } else if live == "loading" {
                L02Skeleton(tall: true).padding(CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(L02Map.points) { point in
                            pointCard(point)
                                .frame(width: CheinSpace.rowHeight * 4)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(CheinCopy(zh: "加载更多", en: "Load more").text(lang), kind: .secondary) {
                    session.say(CheinCopy(zh: "已加载全部结果", en: "All results loaded"), lang)
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func detail(_ point: L02MapPoint) -> some View {
        L02Cover(title: point.name.text(lang), onClose: { selected = nil }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                pointCard(point)
                CheinButton(point.merchant ? CheinCopy(zh: "查看据点详情", en: "View stronghold details").text(lang) : CheinCopy(zh: "查看活动详情", en: "View event details").text(lang)) {
                    session.open(point.page)
                }
                if !point.topicID.isEmpty {
                    CheinButton(CheinCopy(zh: "查看关联主题", en: "View linked themes").text(lang), kind: .secondary) {
                        session.open("topic-detail")
                    }
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func pointCard(_ point: L02MapPoint) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ZStack(alignment: .topLeading) {
                CheinColor.secondaryFill
                Text(point.label.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .padding(CheinSpace.side)
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            Text(point.name.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if !point.topicID.isEmpty {
                Text(CheinCopy(zh: "关联主题路线", en: "Linked theme route").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.accent)
            }
            Button {
                address = (point.name.text(lang), point.address.text(lang))
            } label: {
                Text(point.address.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            Text("\(point.start) - \(point.end)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func runSearch() {
        let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        session.say(word.isEmpty ? CheinCopy(zh: "显示全部活动", en: "Show all events") : CheinCopy(zh: "搜索「\(word)」", en: "Results for “\(word)”"), lang)
        mode = "loading"
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            let v = word.lowercased()
            mode = (v == "zzz" || word == "无") ? "empty" : "normal"
        }
    }
}

struct L02CityPicker: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var query = ""
    @State private var recent: [String] = L02City.recentSeed
    @State private var ask = false

    private var live: String { mode.isEmpty ? state : mode }

    private var grouped: [(String, [L02City])] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let hits = L02City.all.filter { city in
            q.isEmpty || city.zh.contains(q) || city.en.localizedCaseInsensitiveContains(q) || city.letter.lowercased() == q.lowercased()
        }
        let letters = Array(Set(hits.map(\.letter))).sorted()
        return letters.map { letter in (letter, hits.filter { $0.letter == letter }) }
    }

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        HStack {
                            CheinBackButton { session.pop() }
                            Text(CheinCopy(zh: "选择城市", en: "Choose a city").text(lang))
                                .font(.chein(.title3, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                            Spacer()
                        }
                        .padding(.horizontal, CheinSpace.side)
                        L02LargeTitle(title: CheinCopy(zh: "选择城市", en: "Choose a city").text(lang))
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                            TextField(CheinCopy(zh: "搜索城市", en: "Search cities").text(lang), text: $query)
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                        Text(CheinCopy(zh: "当前定位", en: "Current location").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                        current
                        let recentCities = recent.filter { !L02City.hot.contains($0) }
                        if !recentCities.isEmpty {
                            Text(CheinCopy(zh: "最近访问", en: "Recent").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                                .padding(.horizontal, CheinSpace.side)
                            hotRow(recentCities)
                        }
                        Text(CheinCopy(zh: "热门城市", en: "Popular cities").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                        hotRow(L02City.hot)
                        if grouped.isEmpty {
                            L02StateBox(
                                title: CheinCopy(zh: "没有找到这个城市", en: "Couldn't find this city").text(lang),
                                detail: CheinCopy(zh: "目前开通了 20 座城市，更多城市即将上线", en: "20 cities are open now, more coming soon").text(lang),
                                action: nil,
                                actionTitle: nil
                            )
                        } else {
                            ForEach(grouped, id: \.0) { letter, cities in
                                Text(letter)
                                    .font(.chein(.footnote, weight: .bold))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .padding(.horizontal, CheinSpace.side)
                                    .id(letter)
                                ForEach(cities) { city in
                                    Button { choose(city) } label: {
                                        HStack {
                                            Text(city.name.text(lang))
                                                .font(.chein(.body))
                                                .foregroundStyle(CheinColor.textPrimary)
                                            Spacer()
                                            if city.zh == session.city.zh {
                                                Image(systemName: "checkmark")
                                                    .foregroundStyle(CheinColor.textPrimary)
                                            }
                                        }
                                        .frame(minHeight: CheinSpace.rowHeight)
                                        .padding(.horizontal, CheinSpace.side)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                .overlay(alignment: .trailing) {
                    VStack(spacing: 0) {
                        ForEach(grouped.map(\.0), id: \.self) { letter in
                            Button {
                                withAnimation(CheinMotion.push) { proxy.scrollTo(letter, anchor: .top) }
                            } label: {
                                Text(letter)
                                    .font(.chein(.caption, weight: .semibold))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            if ask {
                L02ConfirmCard(
                    title: CheinCopy(zh: "需要定位权限", en: "Location permission needed").text(lang),
                    message: CheinCopy(zh: "无法获取位置。请确认已开启手机定位，并在设置中允许城瘾使用位置信息。", en: "Couldn't get your location. Make sure Location Services is on and allow Chein to use your location in Settings.").text(lang),
                    confirm: L02Copy.settings.text(lang),
                    cancel: L02Copy.notNow.text(lang),
                    onConfirm: { ask = false; mode = "normal" },
                    onCancel: { ask = false }
                )
            }
        }
        .l02Screen()
        .onAppear { if mode.isEmpty { mode = state } }
        .task(id: live) {
            guard live == "locating" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if live == "locating" { mode = "normal" }
        }
    }

    @ViewBuilder
    private var current: some View {
        HStack(spacing: CheinSpace.side) {
            switch live {
            case "locating":
                Text(CheinCopy(zh: "定位中…", en: "Locating…").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            case "no-permission":
                Image(systemName: "lock").foregroundStyle(CheinColor.textSecondary)
                Text(CheinCopy(zh: "定位权限未开启", en: "Location permission is off").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                Spacer()
                L02Pill(title: L02Copy.settings.text(lang), filled: false) { ask = true }
            case "error":
                Image(systemName: "exclamationmark.triangle").foregroundStyle(CheinColor.destructive)
                Text(CheinCopy(zh: "暂时无法获取当前位置", en: "Can't get your current location").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .l02Wrap()
                Spacer()
                L02Pill(title: CheinCopy(zh: "重试定位", en: "Retry location").text(lang), filled: false) {
                    mode = "locating"
                }
            default:
                Image(systemName: "location").foregroundStyle(CheinColor.textPrimary)
                Text(L02City.shanghai.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                L02Pill(title: CheinCopy(zh: "使用", en: "Use").text(lang), filled: false) { choose(L02City.shanghai) }
                L02Pill(title: CheinCopy(zh: "重新定位", en: "Locate me").text(lang), filled: false) { mode = "locating" }
            }
        }
        .padding(CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private func hotRow(_ ids: [String]) -> some View {
        let cities = ids.compactMap { id in L02City.all.first { $0.zh == id } }
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
            ForEach(cities) { city in
                L02ChipButton(title: city.short(lang), isOn: city.zh == session.city.zh) { choose(city) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func choose(_ city: L02City) {
        recent.removeAll { $0 == city.zh }
        recent.insert(city.zh, at: 0)
        if recent.count > 4 { recent = Array(recent.prefix(4)) }
        session.city = city
        session.say(CheinCopy(zh: "已切换到\(city.zh)", en: "Switched to \(city.en)"), lang)
        session.pop()
    }
}

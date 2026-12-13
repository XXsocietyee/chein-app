import SwiftUI
import CheinDesign

struct L02SearchMap: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var query = ""
    @State private var appliedQuery = ""
    @State private var layer = 0
    @State private var selected: String?
    @State private var showList = false
    @State private var showFilter = false
    @State private var showArea = false
    @State private var searchingArea = false
    @State private var retrying = false
    @State private var address: (String, String)?
    @State private var askLocation = false
    @State private var listID: String?

    private var live: String { mode.isEmpty ? state : mode }

    private var points: [L02MapPoint] {
        guard live != "empty", live != "error", live != "loading" else { return [] }
        return L02Map.points.filter(accepts)
    }

    var body: some View {
        ZStack {
            map
            VStack(spacing: CheinSpace.side) {
                top
                if live == "offline" {
                    L02Banner(text: L02Copy.offline.l02(lang), actionTitle: CheinCopy(zh: "重试连接", en: "Retry connection").l02(lang)) {
                        mode = "normal"
                    }
                }
                if showArea, live == "normal" || live == "offline" || live == "no-permission" {
                    L02Pill(title: searchingArea ? CheinCopy(zh: "正在搜索…", en: "Searching…").l02(lang) : CheinCopy(zh: "搜索这片区域", en: "Search this area").l02(lang)) {
                        searchingArea = true
                        Task {
                            try? await Task.sleep(nanoseconds: L02Timing.toast)
                            searchingArea = false
                            showArea = false
                            let count = points.count
                            session.say(CheinCopy(zh: "这片区域有 \(count) 个结果", en: "This area has \(count) results"), lang)
                        }
                    }
                    .l02Glass()
                    .transition(.scale.combined(with: .opacity))
                }
                Spacer(minLength: 0)
                caption
            }
            if live == "no-permission" {
                VStack {
                    Spacer()
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: "mappin")
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(CheinCopy(zh: "定位权限未开启", en: "Location permission is off").l02(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        L02Pill(title: L02Copy.settings.l02(lang)) { askLocation = true }
                            .accessibilityLabel(Text(CheinCopy(zh: "打开设置开启定位权限", en: "Open Settings to enable location permission").l02(lang)))
                    }
                    .padding(CheinSpace.side)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.rowHeight + CheinSpace.sectionTop)
                }
            } else {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        L02IconButton(system: "location", label: CheinCopy(zh: "定位到当前位置", en: "Locate current position")) {
                            session.say(CheinCopy(zh: "已定位到当前位置", en: "Located at current position"), lang)
                        }
                        .background(.ultraThinMaterial, in: Circle())
                        .l02Glass()
                        .padding(CheinSpace.side)
                        .padding(.bottom, CheinSpace.rowHeight)
                    }
                }
            }
            if showList {
                listSheet
                    .l02Sheet(sunk: selected != nil, onDismiss: { showList = false })
                    .transition(.move(edge: .bottom))
            }
            if let id = selected, let point = L02Map.points.first(where: { $0.id == id }) {
                detail(point)
                    .l02Sheet(onDismiss: { selected = nil })
                    .transition(.move(edge: .bottom))
            }
            if showFilter {
                L02FilterSheet(map: true, onClose: { showFilter = false }) {
                    showFilter = false
                    mode = "loading"
                    Task {
                        try? await Task.sleep(nanoseconds: L02Timing.toast)
                        mode = pointsWouldBeEmpty ? "empty" : "normal"
                    }
                }
                .l02Sheet(onDismiss: { showFilter = false })
                .transition(.move(edge: .bottom))
            }
            if let address {
                L02AddressPanel(name: address.0, address: address.1, onClose: { self.address = nil }) { outcome in
                    self.address = nil
                    session.say(outcome, lang)
                }
                .l02Sheet(onDismiss: { self.address = nil })
                .transition(.move(edge: .bottom))
            }
            if askLocation {
                L02ConfirmCard(
                    title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?").l02(lang),
                    message: CheinCopy(zh: "在系统设置中允许定位后，地图会显示你附近的活动和据点。", en: "After you allow location in system settings, the map shows events and bases near you.").l02(lang),
                    confirm: L02Copy.settings.l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: {
                        askLocation = false
                        mode = "normal"
                    },
                    onCancel: { askLocation = false }
                )
                .l02Pop(onDismiss: { askLocation = false })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.sheet, value: showList)
        .animation(CheinMotion.sheet, value: selected)
        .animation(CheinMotion.sheet, value: showFilter)
        .animation(CheinMotion.sheet, value: address?.0)
        .animation(CheinMotion.pop, value: askLocation)
        .animation(CheinMotion.glass, value: showArea)
        .l02Screen()
        .l02EdgeBack { session.pop() }
        .onAppear {
            if mode.isEmpty { mode = state }
            listID = points.first?.id
        }
    }

    private var pointsWouldBeEmpty: Bool {
        L02Map.points.filter(accepts).isEmpty
    }

    private func accepts(_ point: L02MapPoint) -> Bool {
        if layer == 1, point.merchant { return false }
        if layer == 2, !point.merchant { return false }
        let filter = session.filter
        if !filter.category.isEmpty {
            let blob = ([point.name.zh, point.name.en, point.label.zh] + point.tags.flatMap { [$0.zh, $0.en] }).joined(separator: " ")
            if !blob.localizedCaseInsensitiveContains(filter.category) { return false }
        }
        if !filter.tag.isEmpty {
            let blob = ([point.name.zh, point.address.zh] + point.tags.map(\.zh)).joined(separator: " ")
            if !blob.localizedCaseInsensitiveContains(filter.tag) { return false }
        }
        if !filter.role.isEmpty {
            let blob = point.name.zh + point.address.zh + point.label.zh
            if !blob.localizedCaseInsensitiveContains(filter.role) { return false }
        }
        if !filter.date.isEmpty, !dateMatches(point, filter) { return false }
        let word = appliedQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !word.isEmpty {
            let blob = point.name.zh + point.name.en + point.address.zh + point.address.en + point.tags.map(\.zh).joined()
            if !blob.localizedCaseInsensitiveContains(word) { return false }
        }
        return true
    }

    private func dateMatches(_ point: L02MapPoint, _ filter: L02Filter) -> Bool {
        if point.merchant { return true }
        switch filter.date {
        case "1": return point.start.contains("12-12")
        case "2": return point.start.contains("12-13")
        case "3": return point.start.contains("12-14") || point.start.contains("12-13")
        default: return true
        }
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.ground
                streetMap(in: geo.size)
                if live != "no-permission" {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                        .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 2))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .accessibilityLabel(Text(CheinCopy(zh: "我的位置", en: "My location").l02(lang)))
                }
                ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                    Button { selected = point.id } label: {
                        Image(systemName: point.merchant ? "storefront" : "flag")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(point.merchant ? CheinColor.warning : CheinColor.primaryFill, in: Circle())
                            .overlay {
                                if selected == point.id {
                                    Circle().stroke(CheinColor.accent, lineWidth: 3)
                                }
                            }
                    }
                    .buttonStyle(L02SearchPressStyle())
                    .l02Settle(index)
                    .accessibilityLabel(Text("\(point.label.l02(lang))：\(point.name.l02(lang))"))
                    .position(x: geo.size.width * point.x, y: geo.size.height * point.y)
                }
                VStack {
                    HStack {
                        Spacer()
                        VStack(spacing: CheinSpace.cardGap) {
                            ForEach(Array([L02Copy.all, L02Copy.events, L02Copy.shops].enumerated()), id: \.offset) { index, item in
                                L02ChipButton(title: item.l02(lang), isOn: layer == index) { layer = index }
                            }
                        }
                        .padding(CheinSpace.cardGap)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text(CheinCopy(zh: "地图图层", en: "Map layers").l02(lang)))
                    }
                    Spacer()
                }
                .padding(CheinSpace.side)
                .padding(.top, CheinSpace.rowHeight * 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: CheinSpace.sectionTop)
                    .onEnded { _ in showArea = true }
            )
        }
        .ignoresSafeArea()
    }

    private func streetMap(in size: CGSize) -> some View {
        ZStack {
            Capsule()
                .fill(CheinColor.accent.opacity(0.35))
                .frame(width: size.width * 1.2, height: CheinSpace.sectionTop)
                .rotationEffect(.degrees(-8))
                .offset(y: -size.height * 0.12)
            Capsule()
                .fill(CheinColor.accent.opacity(0.28))
                .frame(width: CheinSpace.sectionTop, height: size.height)
                .offset(x: size.width * 0.18)
            Capsule().fill(CheinColor.surface).frame(height: CheinSpace.side).offset(y: -size.height * 0.28)
            Capsule().fill(CheinColor.surface).frame(height: CheinSpace.side)
            Capsule().fill(CheinColor.surface).frame(height: CheinSpace.side).offset(y: size.height * 0.22)
            Capsule().fill(CheinColor.surface).frame(width: CheinSpace.side).offset(x: -size.width * 0.22)
            Capsule().fill(CheinColor.surface).frame(width: CheinSpace.side).offset(x: size.width * 0.08)
            Ellipse().fill(CheinColor.success.opacity(0.35)).frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight).offset(x: -size.width * 0.2, y: size.height * 0.12)
            ZStack {
                streetLabel(CheinCopy(zh: "北京西路", en: "West Beijing Road"), x: 0, y: -size.height * 0.34)
                streetLabel(CheinCopy(zh: "苏州河", en: "Suzhou Creek"), x: 0, y: -size.height * 0.16)
                streetLabel(CheinCopy(zh: "延安中路", en: "Yan'an Middle Road"), x: -size.width * 0.28, y: -size.height * 0.02)
                streetLabel(CheinCopy(zh: "黄浦江", en: "Huangpu River"), x: size.width * 0.28, y: -size.height * 0.04)
                streetLabel(CheinCopy(zh: "复兴公园", en: "Fuxing Park"), x: -size.width * 0.22, y: size.height * 0.1)
                streetLabel(CheinCopy(zh: "人民路", en: "Renmin Road"), x: size.width * 0.18, y: size.height * 0.16)
                streetLabel(CheinCopy(zh: "淮海中路", en: "Huaihai Middle Road"), x: 0, y: size.height * 0.32)
            }
        }
        .allowsHitTesting(false)
    }

    private func streetLabel(_ title: CheinCopy, x: CGFloat, y: CGFloat) -> some View {
        Text(title.l02(lang))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .l02Wrap()
            .offset(x: x, y: y)
    }

    private var top: some View {
        HStack(spacing: CheinSpace.cardGap) {
            CheinBackButton { session.pop() }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                TextField(CheinCopy(zh: "搜索路线、地点等", en: "Search routes, places, etc.").l02(lang), text: $query)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索地图", en: "Search map").l02(lang)))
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
                retrying = true
                Task {
                    try? await Task.sleep(nanoseconds: L02Timing.toast)
                    retrying = false
                    mode = "normal"
                }
            } else {
                listID = points.first?.id
                showList = true
            }
        } label: {
            Text(captionText)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(live == "error" ? CheinColor.destructive : CheinColor.textPrimary)
                .l02Wrap()
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.cta)
                .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(L02SearchPressStyle())
        .padding(.bottom, CheinSpace.sectionTop)
        .accessibilityLabel(Text(CheinCopy(zh: "打开地图结果列表", en: "Open map results list").l02(lang)))
    }

    private var captionText: String {
        if retrying { return CheinCopy(zh: "正在重试…", en: "Retrying…").l02(lang) }
        switch live {
        case "loading": return CheinCopy(zh: "附近活动", en: "Nearby events").l02(lang)
        case "error": return CheinCopy(zh: "活动加载失败，点此重试", en: "Couldn't load event. Tap to retry").l02(lang)
        case "empty": return CheinCopy(zh: "这一带还没有活动", en: "No events around here yet").l02(lang)
        default:
            if points.isEmpty { return CheinCopy(zh: "这一带还没有活动", en: "No events around here yet").l02(lang) }
            return CheinCopy(zh: "查看全部 \(points.count) 个结果 · 1 个活动只在列表显示", en: "View all \(points.count) results · 1 event shows in the list only").l02(lang)
        }
    }

    private var listTitle: String {
        if live == "normal" || live == "no-permission" || live == "offline" {
            return CheinCopy(zh: "全部 \(points.count) 个结果", en: "All \(points.count) results").l02(lang)
        }
        return CheinCopy(zh: "搜索结果", en: "Search results").l02(lang)
    }

    private var listSheet: some View {
        L02Cover(title: listTitle, onClose: { showList = false }) {
            if live == "error" {
                L02StateBox(title: CheinCopy(zh: "活动加载失败", en: "Couldn't load event").l02(lang), detail: L02Copy.net.l02(lang), action: { mode = "normal"; showList = false }, actionTitle: L02Copy.retry.l02(lang))
            } else if live == "empty" || points.isEmpty {
                L02StateBox(title: CheinCopy(zh: "这一带还没有活动", en: "No events around here yet").l02(lang), detail: CheinCopy(zh: "拖动地图或调整筛选再看看", en: "Drag the map or adjust the filters and look again").l02(lang), action: nil, actionTitle: nil)
            } else if live == "loading" {
                L02Skeleton(tall: true).padding(CheinSpace.side)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: CheinSpace.side) {
                        ForEach(points) { point in
                            pointCard(point)
                                .containerRelativeFrame(.horizontal)
                                .id(point.id)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, CheinSpace.side)
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $listID)
                .frame(minHeight: CheinSpace.rowHeight * 6)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(points) { point in
                        Button { listID = point.id } label: {
                            Circle()
                                .fill(listID == point.id ? CheinColor.primaryFill : CheinColor.secondaryFill)
                                .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .accessibilityLabel(Text(point.name.l02(lang)))
                    }
                }
                .frame(maxWidth: .infinity)
                CheinButton(CheinCopy(zh: "加载更多", en: "Load more").l02(lang), kind: .secondary) {
                    session.say(CheinCopy(zh: "已加载全部结果", en: "All results loaded"), lang)
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func detail(_ point: L02MapPoint) -> some View {
        L02Cover(title: point.name.l02(lang), onClose: { selected = nil }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                pointCard(point)
                CheinButton(point.merchant ? CheinCopy(zh: "查看据点详情", en: "View stronghold details").l02(lang) : CheinCopy(zh: "查看活动详情", en: "View event details").l02(lang)) {
                    session.open(point.merchant ? CheinLink.to("poi-detail") : CheinLink.to("activity-detail"))
                }
                if !point.topicID.isEmpty {
                    CheinButton(CheinCopy(zh: "查看关联主题", en: "View linked themes").l02(lang), kind: .secondary) {
                        session.open(CheinLink.to("topic-detail"))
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
                Image(systemName: point.merchant ? "storefront" : "flag")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(point.label.l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.sectionTop)
                    .background(CheinColor.ground.opacity(0.45), in: Capsule())
                    .padding(CheinSpace.side)
                if !point.tags.isEmpty {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(point.tags, id: \.zh) { tag in
                            Text(tag.l02(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinSpace.sectionTop)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(CheinSpace.side)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            Text(point.name.l02(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if !point.topicID.isEmpty {
                Text(CheinCopy(zh: "关联主题路线", en: "Linked theme route").l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
            }
            Button {
                address = (point.name.l02(lang), point.address.l02(lang))
            } label: {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    Image(systemName: "mappin")
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(point.address.l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
            }
            .buttonStyle(L02SearchPressStyle())
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "clock")
                    .foregroundStyle(CheinColor.textSecondary)
                Text("\(point.start) - \(point.end)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func runSearch() {
        let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        appliedQuery = word
        session.say(word.isEmpty ? CheinCopy(zh: "显示全部活动", en: "Show all events") : CheinCopy(zh: "搜索「\(word)」", en: "Results for “\(word)”"), lang)
        mode = "loading"
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            let v = word.lowercased()
            if v.hasPrefix("zzz") || word.hasPrefix("无") || (!word.isEmpty && L02Map.points.filter(accepts).isEmpty) {
                mode = "empty"
            } else {
                mode = "normal"
            }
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
    @State private var scrub: String?

    private var live: String { mode.isEmpty ? state : mode }

    private var grouped: [(String, [L02City])] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let hits = L02City.all.filter { city in
            q.isEmpty || city.zh.contains(q) || city.en.localizedCaseInsensitiveContains(q) || city.letter.lowercased() == q.lowercased()
        }
        return Array(Set(hits.map(\.letter))).sorted().map { letter in
            (letter, hits.filter { $0.letter == letter })
        }
    }

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        HStack {
                            CheinBackButton { session.pop() }
                            Spacer(minLength: CheinSpace.side)
                            Text(CheinCopy(zh: "选择城市", en: "Choose a city").l02(lang))
                                .font(.chein(.title3, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                            Spacer(minLength: CheinSpace.side)
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                            TextField(CheinCopy(zh: "搜索城市", en: "Search cities").l02(lang), text: $query)
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        groupTitle(CheinCopy(zh: "当前定位", en: "Current location").l02(lang))
                        current
                        let recentCities = recent.filter { !L02City.hot.contains($0) }
                        if !recentCities.isEmpty, query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            groupTitle(CheinCopy(zh: "最近访问", en: "Recent").l02(lang))
                            hotRow(recentCities)
                        }
                        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            groupTitle(CheinCopy(zh: "热门城市", en: "Popular cities").l02(lang))
                            hotRow(L02City.hot)
                        }
                        if grouped.isEmpty {
                            L02StateBox(
                                title: CheinCopy(zh: "没有找到这个城市", en: "Couldn't find this city").l02(lang),
                                detail: query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? CheinCopy(zh: "目前开通了 20 座城市，更多城市即将上线", en: "20 cities are open now, more coming soon").l02(lang)
                                    : CheinCopy(zh: "城瘾目前在 40 多个城市开放，换个关键词试试", en: "Chein is open in 40+ cities. Try another keyword").l02(lang),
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
                                            Text(city.name.l02(lang))
                                                .font(.chein(.body))
                                                .foregroundStyle(CheinColor.textPrimary)
                                                .l02Wrap()
                                            Spacer(minLength: CheinSpace.side)
                                            if city.zh == session.city.zh {
                                                Image(systemName: "checkmark")
                                                    .foregroundStyle(CheinColor.textPrimary)
                                            }
                                        }
                                        .frame(minHeight: CheinHit.minimum)
                                        .padding(.horizontal, CheinSpace.side)
                                    }
                                    .buttonStyle(L02SearchPressStyle())
                                }
                            }
                        }
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                    .padding(.trailing, CheinHit.minimum)
                }
                .overlay(alignment: .trailing) { indexStrip(proxy) }
            }
            if ask {
                L02ConfirmCard(
                    title: CheinCopy(zh: "需要定位权限", en: "Location permission needed").l02(lang),
                    message: CheinCopy(zh: "无法获取位置。请确认已开启手机定位，并在设置中允许城瘾使用位置信息。", en: "Couldn't get your location. Make sure Location Services is on and allow Chein to use your location in Settings.").l02(lang),
                    confirm: L02Copy.settings.l02(lang),
                    cancel: L02Copy.notNow.l02(lang),
                    onConfirm: { ask = false; mode = "normal" },
                    onCancel: { ask = false }
                )
                .l02Pop(onDismiss: { ask = false })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: ask)
        .l02Screen()
        .l02EdgeBack { session.pop() }
        .onAppear { if mode.isEmpty { mode = state } }
        .task(id: live) {
            guard live == "locating" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if live == "locating" { mode = "normal" }
        }
    }

    private func groupTitle(_ title: String) -> some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
    }

    private func indexStrip(_ proxy: ScrollViewProxy) -> some View {
        let letters = grouped.map(\.0)
        return GeometryReader { geo in
            ZStack(alignment: .trailing) {
                VStack(spacing: 0) {
                    ForEach(letters, id: \.self) { letter in
                        Text(letter)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: CheinHit.minimum)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !letters.isEmpty else { return }
                            let height = max(geo.size.height, 1)
                            let index = min(letters.count - 1, max(0, Int(value.location.y / height * CGFloat(letters.count))))
                            let letter = letters[index]
                            scrub = letter
                            proxy.scrollTo(letter, anchor: .top)
                        }
                        .onEnded { _ in scrub = nil }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "字母索引", en: "Alphabetical index").l02(lang)))
                if let scrub {
                    Text(scrub)
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.surface, in: Circle())
                        .padding(.trailing, CheinHit.minimum + CheinSpace.side)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
        .frame(width: CheinHit.minimum + CheinSpace.rowHeight)
        .padding(.top, CheinSpace.rowHeight)
        .allowsHitTesting(true)
    }

    @ViewBuilder
    private var current: some View {
        HStack(spacing: CheinSpace.side) {
            switch live {
            case "locating":
                ProgressView()
                Text(CheinCopy(zh: "定位中…", en: "Locating…").l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
            case "no-permission":
                Image(systemName: "lock").foregroundStyle(CheinColor.textSecondary)
                Text(CheinCopy(zh: "定位权限未开启", en: "Location permission is off").l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                L02Pill(title: L02Copy.settings.l02(lang), filled: false) { ask = true }
            case "error":
                Image(systemName: "exclamationmark.triangle").foregroundStyle(CheinColor.destructive)
                Text(CheinCopy(zh: "暂时无法获取当前位置", en: "Can't get your current location").l02(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                L02Pill(title: CheinCopy(zh: "重试定位", en: "Retry location").l02(lang), filled: false) {
                    mode = "locating"
                }
            default:
                Image(systemName: "location").foregroundStyle(CheinColor.textPrimary)
                Text(L02City.shanghai.name.l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                L02Pill(title: CheinCopy(zh: "使用", en: "Use").l02(lang), filled: false) { choose(L02City.shanghai) }
                L02Pill(title: CheinCopy(zh: "重新定位", en: "Locate me").l02(lang), filled: false) { mode = "locating" }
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

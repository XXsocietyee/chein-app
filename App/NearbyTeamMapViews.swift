import SwiftUI

/// Mini-program subpackageRoam/nearby + my-teams presentation pieces. Read-only: every value comes from
/// already-read rows, the map centre is the manually selected point, and no device location is requested.
enum NearbyTeamViewMode: Hashable { case map, list }
struct NearbyMineLoad { var loading = false; var failed = false; var loaded = false }
enum NearbyRecruitingLoad: Equatable { case idle, loading, loaded, failed, noArea }

/// Count line 附近的队伍 · N 支在招募. The 地图 / 列表 switch lives in the navigation bar (`NearbyTeamViewModePicker`).
struct NearbyTeamCountLine: View {
    let loaded: Bool
    let count: Int
    /// G8-journey S: MP nearby/index.js:331 counts the visible places (events + non-shop POIs) and shops too.
    var places = 0
    var shops = 0
    /// Every layer read finished, so an all-zero line says 附近 · 0 个节点.
    var layersLoaded = false
    var body: some View {
        Label {
            G8JSNearbyHeader.text(G8JSNearbyHeader.parts(teamsLoaded: loaded, teams: count, places: places, shops: shops, allLoaded: layersLoaded))
                .accessibilityIdentifier("nearby.w208.header")
        } icon: {
            Image(systemName: "circle.fill").font(.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityHidden(true)
        }
        .cyText(.sectionTitle)
    }
}

/// MP nearby wxml:38–42: map and list are icon tabs (aria 地图 / 列表), the selected one filled.
struct NearbyTeamViewModePicker: View {
    @Binding var mode: NearbyTeamViewMode
    var body: some View {
        Picker("nearby.w208.viewMode", selection: $mode) {
            Label("nearby.w208.mode.map", systemImage: "map").labelStyle(.iconOnly).tag(NearbyTeamViewMode.map)
            Label("nearby.w208.mode.list", systemImage: "list.bullet").labelStyle(.iconOnly).tag(NearbyTeamViewMode.list)
        }.pickerStyle(.segmented).fixedSize().accessibilityIdentifier("nearby.w208.viewMode")
    }
}

/// xcx `nearbyReadAccess`: login / denied / load failure, each with its own action. The map stays usable.
struct NearbyLoadIssueCard: View {
    let issue: NearbyLoadIssue
    let onSignIn: (() -> Void)?
    let retry: () -> Void
    /// mp-states r3 (MP subpackageRoam/nearby wxml:62 cy-error 附近信息获取失败 / 当前内容无法查看 · 重试): the one state
    /// pattern — ContentUnavailableView, one action (`.borderedProminent` 去登录, `.bordered` 重试).
    var body: some View {
        ContentUnavailableView {
            Label(LocalizedStringKey(issue.titleKey), systemImage: issue == .signIn ? "person.crop.circle.badge.exclamationmark" : "exclamationmark.triangle")
        } description: {
            Text(LocalizedStringKey(issue.subKey))
        } actions: { CYStateActions {
            if !issue.offersRetry {
                EmptyView()
            } else if issue == .signIn {
                if let onSignIn {
                    Button(LocalizedStringKey(issue.actionKey), action: onSignIn)
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .accessibilityIdentifier("nearby.w208.issue.action")
                }
            } else {
                Button(LocalizedStringKey(issue.actionKey), action: retry)
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("nearby.w208.issue.action")
            }
        } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("nearby.w208.issue.\(issue.rawValue)")
    }
}

/// Original team pins plus explicitly supplied, separately approved typed read layers. No location acquisition.
struct NearbyTeamMapSection: View {
    let center: RoamSearchArea
    let teams: [NearbyTeam]
    let focusedID: NearbyTeamID?
    let onFocus: (NearbyTeamID) -> Void
    let items: [RoamMapItem]
    let selectedExtraID: String?
    let onSelectExtra: ((RoamMapItem) -> Void)?
    /// RNEAR-2: full-bleed host (CYMapScaffold) instead of the 270 pt inline map.
    let fillsHeight: Bool
    @State private var mapHeight: CGFloat = 0
    init(center: RoamSearchArea, teams: [NearbyTeam], focusedID: NearbyTeamID?, items: [RoamMapItem] = [],
         selectedExtraID: String? = nil, onSelectExtra: ((RoamMapItem) -> Void)? = nil, fillsHeight: Bool = false,
         onFocus: @escaping (NearbyTeamID) -> Void) {
        self.center = center; self.teams = teams; self.focusedID = focusedID; self.items = items; self.fillsHeight = fillsHeight
        self.selectedExtraID = selectedExtraID; self.onSelectExtra = onSelectExtra; self.onFocus = onFocus
    }
    private var markers: [NearbyTeamMarker] { NearbyTeamBridge.markers(teams) }
    private var pins: [SearchMapPin] {
        let teamPins = markers.compactMap { marker -> SearchMapPin? in
            guard let coordinate = RoamCoordinate(latitude: marker.latitude, longitude: marker.longitude) else { return nil }
            return SearchMapPin(id: marker.id, title: marker.title, coordinate: coordinate, symbol: marker.active ? "person.3.fill" : "person.3")
        }
        let extraPins = items.compactMap { item -> SearchMapPin? in
            guard let coordinate = item.coordinate else { return nil }
            return SearchMapPin(id: "discovery-" + item.id, title: item.title, coordinate: coordinate, symbol: item.symbol)
        }
        return teamPins + extraPins
    }
    var body: some View {
        QuestifyDensityMap(area: center, pins: pins, selectedID: selectedExtraID.map { "discovery-" + $0 } ?? markers.first { $0.teamID == focusedID }?.id,
            mapHeight: 270, initialSpan: 0.045, pinIdentifierPrefix: "nearby.pin.",
            pinHint: { id in
                if let item = items.first(where: { "discovery-" + $0.id == id }) { return Text(item.kindLabel) }
                guard let marker = markers.first(where: { $0.id == id }) else { return Text("") }
                return marker.active ? Text("nearby.w208.badge.joined") : Text("nearby.title")
            }, onSelect: { id in
                if case .team(let teamID)? = NearbyTeamBridge.markerDestination(id), teams.contains(where: { $0.id == teamID }) {
                    onFocus(teamID)
                } else {
                    let rows = items.filter { "discovery-" + $0.id == id && $0.coordinate != nil }
                    if rows.count == 1, let item = rows.first { onSelectExtra?(item) }
                }
            }, fillsHeight: fillsHeight)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: NearbyMapHeightKey.self, value: geo.size.height)
                }
            }
            .onPreferenceChange(NearbyMapHeightKey.self) { mapHeight = $0 }
            .overlay(alignment: .bottom) { strip }
            .accessibilityIdentifier("nearby.w208.map")
    }
    /// MP `mt-strip` sits on the map, above the page panel's default medium detent (0.58).
    @ViewBuilder private var strip: some View {
        if fillsHeight, mapHeight > 0, !teams.isEmpty || !items.isEmpty {
            VStack(spacing: 0) {
                NearbyTeamCardStrip(teams: teams, items: items, onTeam: onFocus, onItem: { onSelectExtra?($0) })
                Color.clear.frame(height: mapHeight * CYPanelDetent.medium.fraction + CYSpacing.sm).allowsHitTesting(false)
            }
        }
    }
}

private struct NearbyMapHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Bottom card strip. After scrolling settles for 2s, the nearest card aligns to the 32rpx page margin (`_snapStripCard`).
private struct NearbyTeamCardStrip: View {
    let teams: [NearbyTeam]
    let items: [RoamMapItem]
    let onTeam: (NearbyTeamID) -> Void
    let onItem: (RoamMapItem) -> Void
    @State private var offset: CGFloat = 0
    @State private var viewport: CGFloat = 0
    @State private var scrollID: String?
    @State private var snap: Task<Void, Never>?
    private struct Row: Identifiable { let id: String; let team: NearbyTeam?; let item: RoamMapItem? }
    private var rows: [Row] {
        teams.map { Row(id: "t\($0.id.rawValue)", team: $0, item: nil) }
            + items.map { Row(id: "i\($0.id)", team: nil, item: $0) }
    }
    var body: some View {
        let cards = rows
        if !cards.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.md) {
                    ForEach(cards) { row in
                        card(row)
                            .containerRelativeFrame(.horizontal) { width, _ in width * 654 / 750 }
                            .id(row.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, CYSpacing.lg)
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(key: NearbyStripOffsetKey.self, value: -geo.frame(in: .named("nearbyStripSpace")).minX)
                    }
                }
            }
            .coordinateSpace(name: "nearbyStripSpace")
            .scrollPosition(id: $scrollID, anchor: .leading)
            .frame(height: 130)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: NearbyStripWidthKey.self, value: geo.size.width)
                }
            }
            .onPreferenceChange(NearbyStripWidthKey.self) { viewport = $0 }
            .onPreferenceChange(NearbyStripOffsetKey.self) { value in
                offset = value
                scheduleSnap(ids: cards.map(\.id))
            }
            .onDisappear { snap?.cancel() }
            .accessibilityIdentifier("nearby.w208.strip")
        }
    }
    /// index.js `_scheduleStripSnap`: 2s after the last scroll, align to `(654 + 24) rpx`.
    private func scheduleSnap(ids: [String]) {
        snap?.cancel()
        let width = viewport
        guard ids.count >= 2, width > 0 else { return }
        snap = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            let step = (654 + 24) / 750 * width
            guard step > 0 else { return }
            let index = min(ids.count - 1, max(0, Int((offset / step).rounded())))
            let target = CGFloat(index) * step
            guard abs(target - offset) >= 2 else { return }
            scrollID = ids[index]
        }
    }
    @ViewBuilder private func card(_ row: Row) -> some View {
        let title = row.team.map { NearbyTeamPresentation.heading($0) } ?? row.item?.title ?? ""
        let cover: String? = {
            if let team = row.team { return Self.cover(team) }
            if let item = row.item { return Self.cover(item) }
            return nil
        }()
        Button {
            if let team = row.team { onTeam(team.id) }
            else if let item = row.item { onItem(item) }
        } label: {
            ZStack(alignment: .bottomLeading) {
                RoamEntryCover(source: cover, fallbackArt: MPAsset.BannerCover.homeRouteCityPlaceholder)
                // §8: the title sits on the 6-layer progressive blur (was a flat black gradient).
                CYProgressiveCardBlur(start: 0.36, scrimOpacity: 0.8) {
                    RoamEntryCover(source: cover, fallbackArt: MPAsset.BannerCover.homeRouteCityPlaceholder)
                }
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    if let team = row.team {
                        Text(verbatim: "\(team.joinedCount)/\(team.maxMembers)").cyText(.meta, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                    }
                    Group {
                        if title.isEmpty { Text("nearby.untitled") }
                        else { Text(verbatim: title) }
                    }
                    .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).lineLimit(1)
                    if let team = row.team { NearbyTeamSubLine(team: team).lineLimit(1) }
                }
                .padding(CYSpacing.md)
                // Text on the cover photo's dark gradient: the dark pair in both appearances (light-mode 12-10).
                .environment(\.colorScheme, .dark)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("nearby.w208.strip.\(row.id)")
    }
    private static func cover(_ team: NearbyTeam) -> String? {
        let face = team.memberAvatars.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let face { return face }
        return team.leaderAvatar.isEmpty ? nil : team.leaderAvatar
    }
    private static func cover(_ item: RoamMapItem) -> String? {
        if case .place(let place) = item { return place.coverImage }
        return nil
    }
}

private struct NearbyStripOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct NearbyStripWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct NearbyTeamListHeader: View {
    @Environment(\.locale) private var locale
    let radius: Int
    /// Nil while the list has not loaded (`num.n` of null → —). A loaded 0 stays 0.
    let count: Int?
    init(radius: Int, count: Int?) {
        self.radius = radius
        self.count = count
    }
    var body: some View {
        // MP nearby wxml:47. Stepped ranges keep the catalog line. 全部距离 and an unloaded count are not an integer slot.
        Group {
            if radius == NearbyQueryContext.allRadius || count == nil {
                Text(verbatim: unloadedOrAllLine).cyText(.bodyMedium).foregroundStyle(CYColor.textSecondary)
            } else if let count {
                G8JS.text("g8js.nearby.listHeader \(rangeUnit) \(count)")
                    .cyText(.bodyMedium).foregroundStyle(CYColor.textSecondary)
            }
        }
        .accessibilityIdentifier("nearby.w208.listHeader")
    }
    /// `kmText`: `20 公里` / `500 m`. English uses the locale's distance.
    private var rangeUnit: String {
        LocaleDisplay.isChinese(locale) ? G8JSNearbyHeader.chineseRange(radius, locale: locale) : (LocaleDisplay.radius(meters: Double(radius), locale: locale) ?? NearbyTeamPresentation.rangeText(radius))
    }
    /// `全部距离 · N 个`, or `范围 N 公里内 · — 个` before `listLoaded`.
    private var unloadedOrAllLine: String {
        let countText = count.map(String.init) ?? "—"
        if radius == NearbyQueryContext.allRadius {
            return PlayAreaPopupCopy.text("全部距离 · \(countText) 个", "All distances · \(countText)", locale: locale)
        }
        return PlayAreaPopupCopy.text("范围 \(rangeUnit)内 · \(countText) 个", "Within \(rangeUnit) · \(countText)", locale: locale)
    }
}

/// G8-journey S: the wave2 nearby count line (MP subpackageRoam/nearby/index.js:327-331) as a pure rule.
enum G8JSNearbyHeader {
    enum Part: Equatable { case empty, base, teams(Int), places(Int), shops(Int) }
    /// `附近 · 0 个节点` once every layer has read nothing; else `附近` + ` · N 支队伍` (only after the team read) +
    /// ` · N 处地点` / ` · N 家商家` (only when non-zero).
    static func parts(teamsLoaded: Bool, teams: Int, places: Int, shops: Int, allLoaded: Bool) -> [Part] {
        if teamsLoaded && allLoaded && teams + places + shops == 0 { return [.empty] }
        var parts: [Part] = [.base]
        if teamsLoaded { parts.append(.teams(teams)) }
        if places > 0 { parts.append(.places(places)) }
        if shops > 0 { parts.append(.shops(shops)) }
        return parts
    }
    static func text(_ parts: [Part]) -> Text {
        parts.reduce(Text(verbatim: "")) { line, part in
            switch part {
            case .empty: return line + G8JS.text("g8js.nearby.header.empty")
            case .base: return line + G8JS.text("g8js.nearby.header.base")
            case .teams(let n): return line + G8JS.text("g8js.nearby.header.teams \(n)")
            case .places(let n): return line + G8JS.text("g8js.nearby.header.places \(n)")
            case .shops(let n): return line + G8JS.text("g8js.nearby.header.shops \(n)")
            }
        }
    }
    /// MP `kmText`: `3 公里` / `500 m` (only the km unit is spelled out).
    static func chineseRange(_ radius: Int, locale: Locale = .current) -> String {
        let text = NearbyTeamPresentation.rangeText(radius)
        guard text.hasSuffix(" km") else { return text }
        return G8JS.string("g8js.nearby.kmValue \(String(text.dropLast(3)))", locale: locale)
    }
    /// Visible discovery rows split as the MP header counts them: events and non-shop places → 地点, type 2 → 商家.
    static func counts(_ items: [RoamMapItem]) -> (places: Int, shops: Int) {
        var places = 0, shops = 0
        for item in items {
            switch item {
            case .event: places += 1
            case .place(let place): if place.type == 2 { shops += 1 } else { places += 1 }
            case .route, .player: break
            }
        }
        return (places, shops)
    }
}

/// List mode row: name, sub line, badge and joined/max; tapping opens the same team card inline.
struct NearbyTeamListRow: View {
    let team: NearbyTeam
    let expanded: Bool
    let toggle: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    /// MP `_listRows`: first of `memberAvatarsJoined`, else `leaderAvatar`. A missing or failed image uses the list fallback.
    private var coverSource: String? {
        let face = team.memberAvatars.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let face { return face }
        return team.leaderAvatar.isEmpty ? nil : team.leaderAvatar
    }
    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .center, spacing: 12) {
                // wxml:50–51, 96rpx rounded cover. `discover.webp` is not in the asset catalog; this is the nearby cover already used for a missing image.
                // vf 12-11 (MP nearby wxss:254 `.mt-row__im` 96rpx, radius 24rpx → 48 pt, 12 pt).
                RoamEntryCover(source: coverSource, fallbackArt: MPAsset.BannerCover.homeRouteCityPlaceholder)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: NearbyMPMetrics.rowImageRadius, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    if NearbyTeamPresentation.heading(team).isEmpty { Text("nearby.untitled").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true) }
                    else { Text(verbatim: NearbyTeamPresentation.heading(team)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true) }
                    if typeSize >= .xxLarge {
                        VStack(alignment: .leading, spacing: 8) { NearbyTeamSubLine(team: team); NearbyTeamBadgeView(badge: NearbyTeamBadge(mode: team.mode)) }
                    } else {
                        HStack(spacing: 8) { NearbyTeamSubLine(team: team); NearbyTeamBadgeView(badge: NearbyTeamBadge(mode: team.mode)) }
                    }
                }
                Spacer(minLength: 8)
                // Design pass roam (P6): the joined/max count rolls (P2). vf 12-11: the MP list row (`.mt-row--list`) has no
                // face stack or chevron, only cover · name/sub · badge; the count stays as the trailing figure.
                Text(verbatim: "\(team.joinedCount)/\(team.maxMembers)").cyText(.numericBody).foregroundStyle(CYColor.textSecondary)
                    .accessibilityLabel(Text("a11y.value.ofTotalText \(String(describing: team.joinedCount)) \(String(describing: team.maxMembers))"))
                    .contentTransition(.numericText(value: Double(team.joinedCount)))
            }
            // vf 12-11 (MP nearby wxss:257 `.mt-row--list`): padding 24/26rpx, radius 30rpx, fill hex 18181A (grouped card).
            .padding(.vertical, NearbyMPMetrics.rowPadY).padding(.horizontal, NearbyMPMetrics.rowPadX)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: NearbyMPMetrics.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).frame(minHeight: 44).accessibilityValue(Text(LocalizedStringKey(expanded ? "mapList.expanded" : "mapList.collapsed")))
            .accessibilityIdentifier("nearby.w208.row.\(team.id.rawValue)")
    }
}

/// MP nearby corner controls `mt-corners`: 范围 N km · 地图样式 · 我的队伍 (· N). 范围 and 地图样式 open their pickers.
struct NearbyTeamCornerBar: View {
    @Environment(\.locale) private var locale
    let radius: Int
    let mineCount: Int
    /// Current style name, spoken as the 地图样式 button's value (MP aria-label 地图样式).
    var mapStyleTitle: String = ""
    var openRange: (() -> Void)? = nil
    var openMapStyle: (() -> Void)? = nil
    let openMine: () -> Void
    private var rangeValue: String {
        LocaleDisplay.isChinese(locale) ? NearbyTeamPresentation.rangeText(radius) : (LocaleDisplay.radius(meters: Double(radius), locale: locale) ?? NearbyTeamPresentation.rangeText(radius))
    }
    // vf 12-11 (MP nearby wxml:88-93, wxss:265 `.mt-corner--icon`): three round icon buttons — 范围 (gps), 地图样式 (map),
    // 我的队伍 (people) with the blue count badge (`.mt-corner__n` hex 0A84FF). The titles stay as the VoiceOver names.
    var body: some View {
        HStack(spacing: CYDS.Space.x3) { controls }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var controls: some View {
        if let openRange {
            CYCircleButton(systemImage: "location.viewfinder", label: "nearby.w208.range \(rangeValue)", action: openRange)
                .accessibilityIdentifier("nearby.w208.range")
        } else {
            CYStatusChip("nearby.w208.range \(rangeValue)", tone: .neutral, systemImage: "location.viewfinder")
                .accessibilityIdentifier("nearby.w208.range")
        }
        if let openMapStyle {
            CYCircleButton(systemImage: "map", label: "roamTools.mapStyle", action: openMapStyle)
                .accessibilityValue(Text(verbatim: mapStyleTitle))
                .accessibilityIdentifier("nearby.mapStyle")
        }
        CYCircleButton(systemImage: "person.2", label: mineCount > 0 ? "nearby.w208.myTeams.count \(mineCount)" : "nearby.w208.myTeams", action: openMine)
            .overlay(alignment: .topTrailing) {
                if mineCount > 0 {
                    Text(verbatim: "\(mineCount)")
                        .cyText(.micro, weight: .bold, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .padding(.horizontal, CYDS.Space.x1)
                        .frame(minWidth: NearbyMPMetrics.cornerBadge, minHeight: NearbyMPMetrics.cornerBadge)
                        .background(CYDS.Tone.link, in: Capsule())
                        .offset(x: 3, y: -3)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityIdentifier("nearby.w208.myTeams")
    }
}

struct NearbyTeamBadgeView: View {
    let badge: NearbyTeamBadge
    /// my-teams labels the viewer's own team 队长 rather than the map's 我带队.
    var captain = false
    var body: some View {
        CYStatusChip(LocalizedStringKey(captain ? "nearby.w208.badge.captain" : badge.key), tone: tone)
            .accessibilityIdentifier("nearby.w208.badge.\(badge.rawValue)")
    }
    private var tone: CYStatusTone {
        switch badge { case .joined: return .success; case .pending: return .warning; case .rejected: return .danger; case .leader: return .info; case .buy, .apply: return .neutral }
    }
}

/// `城市定向/自由探索 · {addr}集合/附近 · 距你 X km`.
struct NearbyTeamSubLine: View {
    @Environment(\.locale) private var locale
    let team: NearbyTeam
    private var line: Text {
        var parts: [Text] = []
        if let key = team.productLabelKey { parts.append(Text(LocalizedStringKey(key))) }
        if !team.addressName.isEmpty {
            parts.append(NearbyTeamPresentation.placeIsGather(team) ? Text("nearby.w208.place.gather \(team.addressName)") : Text("nearby.w208.place.near \(team.addressName)"))
        }
        if let distance = team.distance, distance.isFinite, distance >= 0 { parts.append(Text("nearby.w208.distance \(LocaleDisplay.distanceArgument(meters: distance, zhText: NearbyTeamPresentation.distanceText(distance), locale: locale))")) }
        guard var result = parts.first else { return Text(verbatim: "") }
        for part in parts.dropFirst() { result = result + Text(verbatim: " · ") + part }
        return result
    }
    var body: some View {
        if team.productLabelKey != nil || !team.addressName.isEmpty || team.distance != nil {
            line.cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// `队长 X · 已组 N 人 · 还差 M 人满员 / 已满员`.
struct NearbyTeamMembersLine: View {
    let team: NearbyTeam
    private var line: Text {
        let leader = team.leaderName.isEmpty ? Text("nearby.w208.members.leaderUnknown") : Text("nearby.w208.members.leader \(team.leaderName)")
        let left = NearbyTeamPresentation.remainingSeats(team)
        let seats = left > 0 ? Text("nearby.w208.members.left \(left)") : Text("nearby.w208.members.full")
        return leader + Text(verbatim: " · ") + Text("nearby.w208.members.joined \(team.joinedCount)") + Text(verbatim: " · ") + seats
    }
    var body: some View { line.cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("nearby.w208.members") }
}

/// Default-face stack. Remote avatar URLs are display data only and are not fetched by this surface.
struct NearbyTeamFaces: View {
    let count: Int
    /// vf 12-11 (MP my-teams wxss `.mt-av`): a 100rpx box — one face fills it, two or three 66rpx faces overlap in a
    /// triangle with a 4rpx ring in the card colour. Off by default (the nearby rows keep the row of faces).
    var stacked: Bool = false
    var body: some View {
        if stacked { stackedFaces } else { rowFaces }
    }
    private var stackedFaces: some View {
        let shown = max(0, min(3, count))
        let box = NearbyMPMetrics.avatarBox, face = NearbyMPMetrics.avatarFace, step = NearbyMPMetrics.avatarStep
        let offsets: [CGSize] = shown == 3 ? [CGSize(width: step / 2, height: 0), CGSize(width: 0, height: step), CGSize(width: step, height: step)]
            : [CGSize.zero, CGSize(width: step, height: step)]
        return ZStack(alignment: .topLeading) {
            if shown == 1 {
                MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                    .frame(width: box, height: box).clipShape(Circle())
            } else if shown > 1 {
                ForEach(0..<shown, id: \.self) { index in
                    MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                        .frame(width: face, height: face).clipShape(Circle())
                        .overlay(Circle().strokeBorder(CYDS.Tone.card, lineWidth: 2))
                        .offset(offsets[index])
                }
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
        .accessibilityHidden(true)
    }
    private var rowFaces: some View {
        HStack(spacing: -8) {
            // MP my-teams / nearby `avatarsOf`: up to three faces, the MP default /images/d_profile.png.
            ForEach(0..<max(0, min(3, count)), id: \.self) { _ in
                MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 2))
            }
        }.accessibilityHidden(true)
    }
}

/// Card notice per read state (xcx `teamCardState`). Leader and unverified rows have none.
struct NearbyTeamNotice: View {
    let mode: String
    private var key: LocalizedStringKey? {
        switch mode {
        case "joined": return "nearby.w208.notice.joined"
        case "pending": return "nearby.w208.notice.pending"
        case "rejected": return "nearby.w208.notice.rejected"
        case "apply": return "nearby.w208.notice.apply"
        case "buy": return "nearby.w208.notice.buy"
        default: return nil
        }
    }
    var body: some View {
        if let key { Text(key).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary).accessibilityIdentifier("nearby.w208.notice") }
    }
}

/// my-teams `members()`: 已组 j/m, or 已组 j 人 when capacity is unknown.
struct NearbyMineMembersText: View {
    let joined: Int?
    let maximum: Int?
    var body: some View {
        // A missing joined count is an em dash. A decoded 0 still uses the numeric keys.
        Group {
            if let joined, let maximum {
                Text("nearby.w208.mine.members \(joined) \(maximum)")
                    .accessibilityLabel(Text("nearby.w208.mine.members.a11y \(joined) \(maximum)"))
            } else if let joined {
                Text("nearby.w208.mine.membersOnly \(joined)")
            } else if let maximum {
                Text("nearby.w208.mine.membersUnknownCap \(maximum)")
            } else {
                Text("nearby.w208.mine.membersUnknown")
            }
        }
        .cyText(.meta)
        .foregroundStyle(CYColor.textTertiary)
    }
}

/// my-teams `mt-err`: the whole sentence is the control. Visible copy uses · ; VoiceOver uses ，.
struct NearbyRetryLine: View {
    let visible: LocalizedStringKey
    let spoken: LocalizedStringKey
    let identifier: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(visible)
                .cyText(.body)
                .foregroundStyle(CYColor.dangerText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(CYSpacing.lg)
                .frame(minHeight: CYSpacing.minTouchTarget)
                .background(CYColor.dangerSoft, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(spoken))
        .accessibilityIdentifier(identifier)
    }
}

/// 附近在招募 under an empty 我的: NONE rows only, 需购票 / 可申请, 在地图上看.
struct NearbyRecruitingSection: View {
    let state: NearbyRecruitingLoad
    let teams: [NearbyTeam]
    /// MP shows 附近在招募 only under the 我的 segment's empty state; the 附近招募 segment has no header.
    var showsTitle: Bool = true
    let retry: () -> Void
    let openOnMap: (NearbyTeamID) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsTitle {
                Text("nearby.w208.recruit.title").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("nearby.w208.recruit.title")
            }
            switch state {
            case .idle: EmptyView()
            case .loading: CYLoadingStateView(rows: 1, label: "nearby.w208.recruit.loading")
            case .failed:
                // my-teams `openError`: the tappable line 附近的队伍获取失败 · 轻点重试.
                NearbyRetryLine(visible: "nearby.w208.recruit.failedLine", spoken: "nearby.w208.recruit.failedSpoken",
                                identifier: "nearby.w208.recruit.retry", action: retry)
            case .noArea:
                NearbyRetryLine(visible: "nearby.w208.recruit.noAreaLine", spoken: "nearby.w208.recruit.noAreaSpoken",
                                identifier: "nearby.w208.recruit.retry", action: retry)
            case .loaded:
                if teams.isEmpty {
                    Text("nearby.w208.recruit.empty").cyText(.body).foregroundStyle(CYColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("nearby.w208.recruit.empty")
                }
                ForEach(teams) { team in row(team) }
            }
        }
    }
    private func row(_ team: NearbyTeam) -> some View {
        Button { openOnMap(team.id) } label: {
            // vf 12-11 (MP my-teams wxml:93-100, wxss `.mt-card`): top = faces · name/sub · badge, foot = members · 在地图上看;
            // padding 27/31rpx, gap 23rpx, radius 40rpx, fill hex 1C1C1E.
            VStack(alignment: .leading, spacing: NearbyMPMetrics.cardGap) {
                HStack(alignment: .center, spacing: NearbyMPMetrics.cardGap) {
                    NearbyTeamFaces(count: NearbyTeamPresentation.faceCount(real: team.memberAvatars.count, members: team.joinedCount), stacked: true)
                    VStack(alignment: .leading, spacing: 3) {
                        if team.title.isEmpty { Text("nearby.w208.mine.untitled").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) } else { Text(verbatim: team.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) }
                        NearbyTeamSubLine(team: team)
                    }
                    Spacer(minLength: 8)
                    NearbyTeamBadgeView(badge: NearbyTeamBadge(mode: team.mode))
                }
                HStack {
                    NearbyMineMembersText(joined: team.reportedJoinedCount, maximum: team.reportedMaxMembers)
                    Spacer()
                    Text("nearby.w208.recruit.onMap").cyText(.meta, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, NearbyMPMetrics.cardPadY).padding(.horizontal, NearbyMPMetrics.cardPadX)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: NearbyMPMetrics.cardRadius, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("nearby.w208.recruit.\(team.id.rawValue)")
    }
}

/// vf 12-11: mini-program sizes for the nearby / my-teams cards (rpx × 390 / 750, the 390 pt reference width).
/// Sources: subpackageRoam/my-teams/index.wxss `.mt-card` / `.mt-av`, subpackageRoam/nearby/index.wxss `.mt-row--list` /
/// `.mt-corner__n`. Kept here because no design-system token carries these card values.
enum NearbyMPMetrics {
    /// `.mt-card` padding 27rpx 31rpx.
    static let cardPadY: CGFloat = 14
    static let cardPadX: CGFloat = 16
    /// `.mt-card` gap / `.mt-card__top` gap 23rpx.
    static let cardGap: CGFloat = 12
    /// `.mt-card` border-radius var(--cy-radius-xl) 40rpx.
    static let cardRadius: CGFloat = 20
    /// `.mt-av` 100rpx box, 66rpx faces, 34rpx offset.
    static let avatarBox: CGFloat = 52
    static let avatarFace: CGFloat = 34
    static let avatarStep: CGFloat = 18
    /// `.mt-row--list` padding 24rpx 26rpx, radius 30rpx; `.mt-row__im` radius 24rpx.
    static let rowPadY: CGFloat = 12
    static let rowPadX: CGFloat = 14
    static let rowRadius: CGFloat = 16
    static let rowImageRadius: CGFloat = 12
    /// `.mt-corner__n` 34rpx count badge.
    static let cornerBadge: CGFloat = 18
    /// `.mt-stats` padding 15rpx 31rpx; `.mt-sec` padding 50rpx … 19rpx.
    static let statsTop: CGFloat = 8
    static let sectionTop: CGFloat = 26
    static let sectionBottom: CGFloat = 10
}

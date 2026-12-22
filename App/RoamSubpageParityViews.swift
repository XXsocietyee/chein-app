import CheinRoute
import MapKit
import SwiftUI

// Mini-program subpackageRoam parity pieces (history RunCard, session footprint card, shared
// footprint receiver, POI node card, city voucher, city stamp). Read-only: every write stays
// with its existing dormant coordinator, and no view here samples location or opens a camera.

/// `scene-roam-history` total row under the big km: `{n} 次漫游 · {n} 家店 · {h:mm} 用时`, one column each.
/// A single unknown shop count or duration makes that total unknown ("—"), never a partial sum.
struct RoamHistoryParityStrip: View {
    let records: [RoamHistoryRecord]
    var body: some View {
        let summary = RoamHistoryStripSummary(records)
        HStack(alignment: .top, spacing: CYSpacing.xxl) {
            column(Text(summary.trips, format: .number), "roamSub.w208.history.trips")
            column(Text(verbatim: summary.shopsText), "roamSub.w208.history.shopCount")
            column(Text(verbatim: Self.totalTime(records)), "roamSub.w208.history.duration")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roamSub.w208.history.strip")
    }
    private func column(_ value: Text, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            value.cyText(.numericTitle)
                .foregroundStyle(CYColor.textPrimary).cyWrapText()
            Text(label).cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }
    }
    /// Mini-program `h:mm` over every record's `durSec`; any record without one makes the total unknown.
    static func totalTime(_ records: [RoamHistoryRecord]) -> String {
        guard !records.isEmpty, records.allSatisfy({ ($0.durSec ?? -1) >= 0 }) else { return "—" }
        let seconds = records.compactMap(\.durSec).reduce(0, +)
        return "\(seconds / 3600):" + String(format: "%02d", seconds % 3600 / 60)
    }
}

/// `monthHead` above the first card of each month (`2026年8月`); nil for an unusable timestamp.
struct RoamHistoryMonthHead: View {
    let date: Date
    var body: some View {
        Text(date, format: .dateTime.year().month(.wide))
            .cyText(.caption, weight: .semibold).foregroundStyle(CYColor.textSecondary)
            .padding(.top, CYSpacing.sm)
            .accessibilityAddTraits(.isHeader)
    }
    static func isNewMonth(_ record: RoamHistoryRecord, after previous: RoamHistoryRecord?, calendar: Calendar = .current) -> Bool {
        guard let date = record.recordedAt else { return false }
        guard let before = previous?.recordedAt else { return true }
        return !calendar.isDate(date, equalTo: before, toGranularity: .month)
    }
}

/// RunCard date `8月9日 周六 · 晚上` (dateCard); the day part follows the record's hour in quarters.
struct RoamRunCardDateText: View {
    let record: RoamHistoryRecord
    var body: some View { RoamRunCardDateLine(date: record.recordedAt) }
}

/// MP `dateCard`: `M月D日 周X · 凌晨/上午/下午/晚上`, or 日期不可用.
struct RoamRunCardDateLine: View {
    let date: Date?
    private static let daypartKeys = ["roamSub.w208.history.daypart.0", "roamSub.w208.history.daypart.1",
                                      "roamSub.w208.history.daypart.2", "roamSub.w208.history.daypart.3"]
    var body: some View {
        if let date {
            let hour = Calendar.current.component(.hour, from: date)
            (Text(date, format: .dateTime.month().day().weekday(.abbreviated)) + Text(verbatim: " · ")
             + Text(LocalizedStringKey(Self.daypartKeys[min(3, max(0, hour / 6))])))
                .cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textSecondary)
        } else {
            Text("roamSub.w208.history.dateUnavailable").cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }
    }
}

/// RunCard title: `{zone}漫游`, or 城市漫游 for the placeholder zone.
struct RoamRunCardTitle: View {
    let record: RoamHistoryRecord
    var font: Font = .title3
    /// RHIST-5: a type token wins over `font` (Dynamic Type through `.cyText`).
    var style: CYTextStyle? = nil
    var body: some View {
        switch RoamRunCardPresentation(record).title {
        case .zone(let zone): styled(Text("roamSub.w208.history.zoneTitle \(zone)"))
        case .city: styled(Text("roam.experience.cityWalk"))
        }
    }
    private func styled(_ text: Text) -> Text {
        if let style { return text.cyText(style).bold() }
        return text.font(font).bold()
    }
}

/// RunCard date (M/D/YY), 公里 / 探店 / 用时, medal marks and `{n} 枚邮票`.
struct RoamRunCardParityMeta: View {
    let record: RoamHistoryRecord
    @ScaledMetric(relativeTo: .footnote) private var medalTile: CGFloat = 26
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        let card = RoamRunCardPresentation(record)
        VStack(alignment: .leading, spacing: 8) {
            let statLayout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm)) : AnyLayout(HStackLayout(spacing: 0))
            statLayout {
                stat(card.distanceText, "roamSub.w208.history.km")
                stat(card.shopsText, "roamSub.w208.history.shops")
                stat(card.timeText, "roamSub.w208.history.duration")
            }
            if !card.medals.isEmpty || card.stamps > 0 {
                Divider().overlay(CYColor.borderSubtle)
                // MP rc__badges: each medal is a filled star in a small elevated tile (status-warning ink), then the plain
                // tertiary `{n} 枚邮票` label with no icon.
                HStack(spacing: 8) {
                    ForEach(Array(card.medals.enumerated()), id: \.offset) { _, medal in
                        Image(systemName: "star.fill")
                            .font(.footnote)
                            .foregroundStyle(CYColor.warningText)
                            .frame(width: medalTile, height: medalTile)
                            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                            .accessibilityLabel(Text(verbatim: medal))
                    }
                    if card.stamps > 0 {
                        Text("roamSub.w208.history.stamps \(card.stamps)")
                            .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    }
                }
            }
        }.accessibilityElement(children: .combine)
            .accessibilityIdentifier("roamSub.w208.history.runCard")
    }
    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.headline.monospacedDigit())
                .cyWrapText()
            Text(label).cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum RoamHistoryToolDestination: Hashable {
    case anniversary, recap, export
}

/// 那年今日 / 月度回顾 / 导出 row inside the history page. Export is listed only with its owner-only tools.
/// The links are buttons plus a hosted anchor: a `NavigationLink` inside this list row is destroyed while its
/// push is still idle when the list rebuilds (`InvalidTransition` idle → `failed(deinit)`).
@MainActor struct RoamHistoryToolsRow: View {
    let reader: (any RoamPassportToolsReading)?
    var privateTools: (any RoamPrivateToolsServing)? = nil
    var anniversaryRouteDestination: ((String) -> AnyView)? = nil
    var openTool: (RoamHistoryToolDestination) -> Void = { _ in }
    var body: some View {
        HStack(spacing: 12) {
            toolButton(.anniversary, "roamSub.w208.history.tool.anniversary", "calendar", id: "roamSub.w208.history.tool.anniversary")
            toolButton(.recap, "roamSub.w208.history.tool.recap", "list.bullet", id: "roamSub.w208.history.tool.recap")
            if privateTools != nil {
                toolButton(.export, "roamSub.w208.history.tool.export", "arrow.down.doc", id: "roamSub.w208.history.tool.export", accessibilityLabel: "roamSub.w208.history.tool.exportLabel")
            }
        }.buttonStyle(CYPressableStyle())
    }
    private func toolButton(_ destination: RoamHistoryToolDestination, _ key: LocalizedStringKey, _ symbol: String, id: String, accessibilityLabel: LocalizedStringKey? = nil) -> some View {
        Button { openTool(destination) } label: { tool(key, symbol) }
            .accessibilityLabel(Text(accessibilityLabel ?? key))
            .accessibilityIdentifier(id)
            .background { RoamHostedAccessibilityAnchor(identifier: id, action: { openTool(destination) }) }
    }
    /// pp11: MP `.hs-tool` is a pill with the icon beside the label (`border-radius: pill`); Liquid Dark card fill.
    private func tool(_ key: LocalizedStringKey, _ symbol: String) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: symbol).cyText(.label, weight: .medium).accessibilityHidden(true)
            Text(key).cyText(.label, weight: .medium).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.vertical, CYDS.Space.x2)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(CYDS.Tone.card, in: Capsule())
    }
}

struct RoamExportUnavailableView: View {
    var body: some View {
        CYEmptyState(systemImage: "arrow.down.doc", "roamSub.w208.history.tool.exportLabel", detail: "roamSub.w208.history.exportUnavailable")
            .accessibilityIdentifier("roamSub.w208.history.exportUnavailable")
    }
}

/// `subpackageRoam/session` page subtitle under the 本次漫游 title: `dateFull · startTime` (session index.wxml:8,
/// index.js:170-173: `M月D日 周X` without a year, then the start time `HH:mm`). The native record's `ts` is its start.
struct RoamSessionParityHeader: View {
    let record: RoamHistoryRecord
    var body: some View {
        if let date = record.recordedAt {
            HStack(spacing: 4) {
                Text(date, format: .dateTime.month().day().weekday(.abbreviated))
                if let start = Self.startTime(record) { Text(verbatim: "· " + start).monospacedDigit() }
            }
            .cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
            .accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.session.header")
        }
    }
    /// MP `formatStartTime`: zero-padded `HH:mm` of the start; nil when the record has no usable timestamp.
    static func startTime(_ record: RoamHistoryRecord, timeZone: TimeZone = .current) -> String? {
        guard let date = record.recordedAt else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        guard let hour = parts.hour, let minute = parts.minute else { return nil }
        return String(format: "%02d:%02d", hour, minute)
    }
}

/// `routeName` (session index.js) without inventing a place name.
struct RoamSessionRouteNameText: View {
    let name: RoamSessionRouteName
    var body: some View {
        switch name {
        case .zone(let zone): Text(verbatim: zone)
        case .places(let first, let count): Text("roamSub.w208.session.route.places \(first) \(count)")
        case .place(let place): Text("roamSub.w208.session.route.place \(place)")
        case .date(let month, let day):
            Text("roamSub.w208.session.route.date \(month) \(day)")
                .accessibilityLabel(Text("roamSub.w208.session.route.date.a11y \(PageTemplateVoiceOver.monthDay(month: month, day: day))"))
        case .generic: Text("roamSub.w208.session.route.generic")
        }
    }
}

/// Footprint card additions: route name, 已完成本次漫游, 探索度, 点亮 and the brand line.
/// No share link is published from iOS; the card says so with the source's own wording.
struct RoamShareCardParityFooter: View {
    let record: RoamHistoryRecord
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoamSessionRouteNameText(name: RoamSessionRouteName(record)).cyText(.cardTitle)
                .accessibilityIdentifier("roamSub.w208.share.routeName")
            Text("roamSub.w208.session.completeFact").cyText(.body)
            HStack(spacing: 20) {
                VStack(alignment: .leading) {
                    if let percent = record.explorePct { Text(verbatim: "\(percent)%").cyText(.cardTitle, monospacedDigit: true) }
                    else { Text(verbatim: "--%").cyText(.cardTitle, monospacedDigit: true).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil)) }
                    Text("roamSub.w208.share.explore").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }.accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.share.explore")
                VStack(alignment: .leading) {
                    Text(verbatim: record.shops.map(String.init) ?? "—").cyText(.cardTitle, monospacedDigit: true)
                        .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: record.shops.map(String.init)))
                    Text("roamSub.w208.share.lit").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }.accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.share.lit")
                if record.footprintCount > 0 {
                    VStack(alignment: .leading) {
                        Text(verbatim: String(record.footprintCount)).cyText(.cardTitle, monospacedDigit: true)
                        Text("roamSub.w208.share.footprints").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }.accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.share.footprints")
                }
            }
            // MP session `ss-card-brand`: 城瘾 · CityFog.
            Text("roamSub.w208.share.brand.session").cyText(.meta, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
        }
    }
}

struct RoamShareLinkDormantNotice: View {
    var body: some View {
        Label("roamSub.w208.share.linkNotGenerated", systemImage: "link.badge.plus")
            .cyText(.meta).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("roamSub.w208.share.linkNotGenerated")
    }
}

/// Receiver mode of `subpackageRoam/session?shareToken=`: anonymous read of the coarse snapshot.
/// Without a reviewed reader the page states that it cannot open shared footprints.
@MainActor struct RoamSharedFootprintView: View {
    @Environment(\.locale) private var locale
    let token: String
    let reader: (any RoamShareSnapshotReading)?
    var onOpenRoam: (() -> Void)? = nil
    @State private var outcome: RoamShareSnapshotOutcome?
    @State private var generation = 0
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch outcome {
                case nil:
                    CYSkeleton(label: "roamSub.w208.shared.loading")
                        .accessibilityIdentifier("roamSub.w208.shared.loading")
                case .error?:
                    // MP session shared error: 这条足迹无法打开 + 重试, no sub line.
                    CYEmptyState(systemImage: "wifi.exclamationmark", "roamSub.w208.shared.errorTitle",
                                 actionTitle: "roamSub.w208.shared.retry", actionIdentifier: "roamSub.w208.shared.retry",
                                 action: { Task { await load() } })
                        .accessibilityIdentifier("roamSub.w208.shared.error")
                case .gone?:
                    // MP session `gone`: 这条足迹已不再公开 + 去漫游看看, no sub line.
                    CYEmptyState(systemImage: "eye.slash", "roamSub.w208.shared.goneTitle",
                                 actionTitle: onOpenRoam == nil ? nil : "roamSub.w208.shared.goRoam",
                                 action: onOpenRoam)
                        .accessibilityIdentifier("roamSub.w208.shared.gone")
                case .unavailable?:
                    CYEmptyState(systemImage: "lock", "roamSub.w208.shared.unavailable",
                                 detail: "roamSub.w208.shared.unavailableHint")
                        .accessibilityIdentifier("roamSub.w208.shared.unavailable")
                case .ready(let snapshot)?:
                    snapshotCard(snapshot)
                }
            }.padding()
        }.navigationTitle(Text("roamSub.w208.session.title"))
            .navigationBarTitleDisplayMode(.inline)
            .task(id: token) { await load() }
        .cyDomainScreen(.player)
    }
    /// K50 `subpackageRoam/session` shared mode renders `scene-roam-session` with the snapshot, in MP order:
    /// date under 本次漫游 → 本次路线 card (route map, or 这次没有记录到轨迹) → 总距离 / 时长 / 探店 / 到达 / 探索度
    /// → 解锁奖励 (or its empty line) → 点亮地点 (or its empty line). No share CTA on a friend's snapshot.
    private func snapshotCard(_ snapshot: RoamShareSnapshot) -> some View {
        let recordedAt = Date(timeIntervalSince1970: Double(snapshot.ts) / 1000)
        let medals = [snapshot.medal, snapshot.shopMedalName].filter { !$0.isEmpty }
        return VStack(alignment: .leading, spacing: 20) {
            // CheinZone rule 1 (replaces QA-261): a shared walk reads its day on the reader's clock, like a post.
            Text(recordedAt, format: .dateTime.month().day().weekday(.abbreviated))
                .environment(\.timeZone, CheinZone.player)
                .cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("roamSub.w208.shared.date")
            RoamExperienceCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("roamSub.w208.session.routeEyebrow").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        Text(recordedAt, format: .dateTime.month().day().weekday(.abbreviated))
                            .environment(\.timeZone, CheinZone.player)
                            .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                    Text(verbatim: snapshot.routeName).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("roamSub.w208.shared.routeName")
                    snapshotRouteMap(snapshot)
                }
            }
            VStack(spacing: 0) {
                // scene-roam-session UI-04: an unread distance, shop count, or explore percent paints 0.
                // Duration stays the em dash the page already stored on `time`.
                statRow("roam.experience.distance") { distanceValue(snapshot.distance) }
                statRow("roam.experience.duration") { Text(verbatim: snapshot.time) }
                statRow("roam.experience.shops") { Text("roamSub.w208.session.shopsValue \(snapshot.shops ?? 0)") }
                statRow("roam.session.arrived") { Text("roam.session.arrivedValue \(Self.footprintCount(snapshot))") }
                statRow("roam.experience.explorePct") {
                    Text(verbatim: "\(Int(snapshot.explorePct ?? 0))%")
                }
            }.monospacedDigit()
            Text("roam.experience.rewards").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
            if medals.isEmpty {
                Text("roam.experience.rewardsEmpty").foregroundStyle(CYColor.textSecondary)
            }
            ForEach(Array(medals.enumerated()), id: \.offset) { _, medal in
                HStack(spacing: CYSpacing.md) {
                    Image(systemName: "star.fill").font(.title3).foregroundStyle(CYColor.brand)
                        .frame(width: 32).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: medal).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        Text("roamSub.w208.session.medalCategory").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            Text("roam.experience.recordedPlaces").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
            if snapshot.pois.isEmpty {
                Text("roam.experience.recordedPlacesEmpty").foregroundStyle(CYColor.textSecondary)
            }
            ForEach(Array(snapshot.pois.enumerated()), id: \.offset) { _, place in
                HStack(spacing: CYSpacing.md) {
                    Image(systemName: place.cat == "merchant" ? "storefront" : (place.cat == "park" ? "leaf" : "mappin"))
                        .font(.title3).foregroundStyle(CYDS.Tone.text2)
                        .frame(width: 32).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: place.name).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        if place.catLabel.isEmpty { Text("roamSub.w208.share.lit").cyText(.caption).foregroundStyle(CYColor.textSecondary) }
                        else { Text(verbatim: place.catLabel).cyText(.caption).foregroundStyle(CYColor.textSecondary) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("roamSub.w208.shared.card")
    }
    @ViewBuilder private func snapshotRouteMap(_ snapshot: RoamShareSnapshot) -> some View {
        let line = snapshot.track.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
        if line.count >= 2, let region = RoamRouteThumbView.region(fitting: line) {
            Map(initialPosition: .region(region), interactionModes: []) {
                MapPolyline(coordinates: line).stroke(CYColor.brand, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .allowsHitTesting(false)
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("roam.experience.routeSketch"))
        } else {
            // Scene empty route (not the share-card tip): 这次没有记录到连续轨迹.
            G8JS.text("g8js.session.noTrack").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("roamSub.w208.shared.noTrack")
        }
    }
    /// Live scene distance: a known value keeps one decimal; an unread value is `0`, then `km`.
    @ViewBuilder private func distanceValue(_ kilometers: Double?) -> some View {
        let number = kilometers.map {
            LocaleDisplay.roadNumber(kilometers: $0, locale: locale)
                .formatted(.number.precision(.fractionLength(1)).locale(locale))
        } ?? "0"
        Text(verbatim: number) + Text(verbatim: " ") + distanceUnit
    }
    private var distanceUnit: Text {
        LocaleDisplay.usesMiles(locale) ? Text("unit.mile.abbr") : Text("roam.session.kmUnit")
    }
    /// MP `footprintCount`: a place without an id counts by row. Snapshots carry no id, so every place counts.
    static func footprintCount(_ snapshot: RoamShareSnapshot) -> Int {
        snapshot.pois.count
    }
    private func statRow(_ label: LocalizedStringKey, @ViewBuilder value: () -> some View) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(label).cyText(.body).foregroundStyle(CYColor.textSecondary)
                Spacer(minLength: CYSpacing.md)
                value().cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
            }
            .frame(minHeight: 52)
            .accessibilityElement(children: .combine)
            Divider().overlay(CYColor.borderSubtle)
        }
    }
    private func load() async {
        generation += 1; let ticket = generation
        guard let parsed = RoamShareToken(token) else { outcome = .gone; return }
        guard let reader else { outcome = .unavailable; return }
        outcome = nil
        let result = await reader.snapshot(parsed)
        guard ticket == generation, !Task.isCancelled else { return }
        outcome = result
    }
}

/// `scene-roam-poi-detail` node card. Favorite, interaction and completion are writes and stay
/// read-only labels here; 出示核销码 only opens the existing approval-gated voucher view.
@MainActor struct RoamPOINodeParityCard: View {
    let node: RoamNodeDetail
    var stampDestination: (() -> AnyView)? = nil
    /// RPOI-2: false when the 我的进度 action row already carries the favorite toggle, so the state shows once.
    var showsFavorite = true
    var body: some View {
        let card = RoamPOINodePresentation(node)
        VStack(alignment: .leading, spacing: 10) {
            // G8-journey S: MP scene-roam-poi-detail wxml:8 `官方据点 · 免费地点挑战` for a node without a merchant.
            if node.merchantId == nil {
                G8JS.text("g8js.poi.role").cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("g8js.poi.role")
            }
            Text("roamSub.w208.poi.badge").cyText(.meta, weight: .semibold).foregroundStyle(.tint)
            // MP wxml:38 `node.templateTitle || node.name || '—'`.
            Text(verbatim: G8JSPOINodeLines.title(node)).cyText(.cardTitle)
            if card.offline {
                // MP wxml:39 节点已下线，保留历史记录(，已打卡待核销的券仍可出码领取).
                G8JS.text(card.offlineKeepsVoucher ? "g8js.poi.offlineVoucher" : "g8js.poi.offline")
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("roamSub.w208.poi.offline")
            }
            HStack(spacing: 0) {
                // MP wxml:40: a photo node says 到场拍照，观察答题，收藏勋章 instead of the method label.
                if node.photoRequired { G8JS.text("g8js.poi.metaPhoto") } else { Text(LocalizedStringKey(card.validationKey)) }
                if card.grantsCoupon { Text("roamSub.w208.poi.coupon") }
            }.cyText(.bodyCompact).accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.poi.method")
            if node.photoRequired {
                // MP wxml:41-42: the photo brief, then the privacy line.
                if let brief = G8JSPOINodeLines.photoBrief(node) { Text(verbatim: brief).cyText(.bodyCompact) }
                G8JS.text("g8js.poi.photoPrivacy").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
            if let badgeKey = G8JSPOINodeLines.badgeKey(node) {
                // MP wxml:45: the badge line for a node with a badge code.
                G8JS.text(LocalizedStringKey(badgeKey)).cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("g8js.poi.badgeLine")
            }
            if showsFavorite {
                Label(LocalizedStringKey(node.favorited ? "roamSub.w208.poi.favorited" : "roamSub.w208.poi.favorite"), systemImage: node.favorited ? "heart.fill" : "heart")
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("roamSub.w208.poi.favoriteState")
            }
            if node.coordinate == nil { Label("roamSub.w208.poi.noNavigation", systemImage: "location.slash").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2) }
            // 投一张 is hidden: this card has no stamp-exchange coordinator to send with, so the
            // flow could only end on a disabled send button.
            if card.primary == .showVoucher {
                NavigationLink { RoamCityVoucherCodeView(poiID: node.poiId, name: node.name) } label: {
                    Label(LocalizedStringKey(card.primaryKey), systemImage: "qrcode")
                }.buttonStyle(.cy(.primary, .l, fullWidth: false)).frame(minHeight: 44)
                    .accessibilityIdentifier("roamSub.w208.poi.primary")
            } else if card.primary != .interact {
                // Completed / pending states are status, not an action. MP wxml:80: 挑战已完成, or the disabled 开始挑战.
                Label { G8JS.text(LocalizedStringKey(G8JSPOINodeLines.statusKey(card.primary))) } icon: {
                    Image(systemName: card.primary == .completed ? "checkmark.seal" : "lock")
                }
                    .cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("roamSub.w208.poi.primary")
            }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("roamSub.w208.poi.node")
    }
}

/// 据点未开放或已下线 (HTTP/business 410). Not retryable.
struct RoamPOIUnavailableView: View {
    var onBack: (() -> Void)? = nil
    var body: some View {
        // MP scene-roam-poi-detail `unavailable`: 节点未开放或已下线 + 返回地图, no sub line.
        // G8-journey S: wave2 copy 节点未开放或已下线 (wxml:3).
        CYEmptyState(systemImage: "mappin.slash", "g8js.poi.unavailable", tableName: G8JS.table,
                     actionTitle: onBack == nil ? nil : "g8js.poi.backToMap", action: onBack)
            .accessibilityIdentifier("roamSub.w208.poi.unavailable")
    }
}

/// 找不到这个据点: the entry carried no poiId, so a retry cannot help.
struct RoamPOIMissingView: View {
    var onBack: (() -> Void)? = nil
    var body: some View {
        // MP scene-roam-poi-detail `empty`: missing-param (info glyph), 找不到这个节点 + 返回地图, no sub line.
        // G8-journey S: wave2 copy 找不到这个节点 (wxml:4).
        CYEmptyState(systemImage: "info.circle", "g8js.poi.missing", tableName: G8JS.table,
                     actionTitle: onBack == nil ? nil : "g8js.poi.backToMap", action: onBack)
            .accessibilityIdentifier("roamSub.w208.poi.missing")
    }
}

/// `subpackageRoam/citynode-code`: opened from a known city node, the code is requested on appear
/// (still behind the existing VerificationCodeApproval). A missing poiId has no retry.
@MainActor struct RoamCityVoucherCodeView: View {
    let poiID: Int?
    /// Kept for callers. The embedded voucher does not paint the node name; the page title is 据点核销码.
    var name: String? = nil
    @Environment(\.verificationCodeFactory) private var codeFactory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    var body: some View {
        if let poiID, poiID > 0 {
            if let codeFactory {
                VerificationCodeView(model: codeFactory(.init(kind: .cityVoucher, id: poiID)),
                                     title: appLocalized("verificationCode.city.title", locale: locale), autoIssue: true)
            } else {
                CYEmptyState(systemImage: "lock", "roamSub.w208.voucher.disabled",
                             detail: "roamSub.w208.voucher.desc")
                    .accessibilityIdentifier("roamSub.w208.voucher.disabled")
            }
        } else {
            // Mini-program missing-param shell: one line and 返回, no extra hint.
            CYEmptyState(systemImage: "info.circle", "roamSub.w208.voucher.missing",
                         actionTitle: "roamSub.w208.voucher.back", actionIdentifier: "roamSub.w208.voucher.back",
                         action: { dismiss() })
                .accessibilityIdentifier("roamSub.w208.voucher.missing")
        }
    }
}

/// `subpackageRoam/citystamp` cam → write step (MP order: the camera opens first, the shot sits in the note
/// header). The photo comes from the existing stamp camera; posting
/// and exchanging run only through RoamStampExchangeCoordinator, which stays dormant until its
/// executor is approved. A receipt (live or DEBUG fixture) moves to the print slip.
@MainActor struct RoamCityStampFlowView: View {
    let kind: String?
    let place: String?
    var cameraDestination: (() -> AnyView)? = nil
    var exchange: RoamStampExchangeCoordinator? = nil
    var draft: RoamStampExchangeDraft? = nil
    var fixtureReceipt: RoamStampExchangeReceipt? = nil
    @State private var note = ""
    @State private var receipt: RoamStampExchangeReceipt?
    @State private var working = false
    @State private var failed = false
    /// MP `step === 'cam'`: the page opens on the camera; the write step follows the shot (or close).
    @State private var showsCamera = false
    @State private var cameraOffered = false
    /// MP `onNoteDown/Move/Up`: the note can be dragged onto the mailbox; dropping it there sends, else it springs back.
    @State private var noteDrag: CGSize = .zero
    @State private var noteGrabbed = false
    @State private var boxArmed = false
    @State private var boxFrame: CGRect = .zero
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    private static let writeSpace = "roamStampWrite"
    private let openedAt = Date()
    private var placeText: Text { place.map { Text(verbatim: $0) } ?? Text("roamSub.w208.stamp.defaultPlace") }
    private var canSend: Bool { exchange != nil && draft != nil && !working }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CityStampPaper.stackGap) {
                if let receipt { RoamStampSlipView(slip: RoamStampSlip(receipt), place: placeText, openedAt: openedAt) }
                else { writeStep }
            }
            // vf 12-11 (MP citystamp wxss `.sg`): 38rpx side gutter.
            .padding(.horizontal, CityStampPaper.pageX).padding(.vertical, CYDS.Space.x2)
                .cyAnimation(CYMotion.smooth, value: receipt != nil)
        }.navigationTitle(Text(LocalizedStringKey(RoamStampSlip.titleKey(kind: kind))))
            .navigationBarTitleDisplayMode(.inline)
            // vf 12-11 (MP citystamp wxml:20-24 `sg__navt`): the kind title (31rpx semibold) with `date · place` (23rpx,
            // white 55 %) under it, centred in the bar — the MP has no separate header line in the content.
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text(LocalizedStringKey(RoamStampSlip.titleKey(kind: kind))).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                        HStack(spacing: 4) { Text(verbatim: RoamStampSlip.dateLabel(openedAt, locale: locale) + " ·"); placeText }
                            .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.stamp.header")
                    }
                    .accessibilityElement(children: .contain)
                }
            }
            // pp11 (MP citystamp wxml:58-62 `sgfoot`): 投进信箱 is the page footer, pinned above the home indicator.
            .cyBottomCTA { if receipt == nil { sendButton } }
            .cyLiquidCanvas()
            .navigationDestination(isPresented: $showsCamera) { cameraView }
            .onAppear(perform: openCameraFirst)
            // Next-round motion: success when the note lands in the mailbox, warning on a failed send,
            // a selection tick when the dragged note arms the mailbox.
            .cyHaptic(.success, trigger: receipt != nil, where: CYHapticTransition.turnedOn)
            .cyHaptic(.warning, trigger: failed, where: CYHapticTransition.turnedOn)
            .cyHaptic(.selection, trigger: boxArmed, where: CYHapticTransition.turnedOn)
            .accessibilityIdentifier("roamSub.w208.stamp.flow")
        .cyDomainScreen(.player)
    }
    private var writeStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            noteCard
            // MP citystamp send step: the mailbox photo (`subpackageRoam/citystamp/mailbox.png`) above 投进信箱.
            // It lifts a little while the dragged note is over it (MP `boxArmed`).
            MPAsset.Other.mailbox.resizable().scaledToFit().frame(maxWidth: CityStampPaper.mailboxWidth)
                .scaleEffect(boxArmed ? 1.035 : 1)
                .cyAnimation(CYMotion.snappy, value: boxArmed)
                .background(GeometryReader { proxy in
                    Color.clear
                        .onAppear { boxFrame = proxy.frame(in: .named(Self.writeSpace)) }
                        .onChange(of: proxy.frame(in: .named(Self.writeSpace))) { _, frame in boxFrame = frame }
                })
                .frame(maxWidth: .infinity).accessibilityHidden(true)
            // MP `sghint`: 把它拖进信箱，或点下面 / 松手，投进去.
            // vf 12-11 (MP wxss `.sghint`): 23rpx, white 60 %, centred.
            Text(LocalizedStringKey(boxArmed ? "roamSub.w208.stamp.releaseHint" : "roamSub.w208.stamp.dragHint"))
                .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("roamSub.w208.stamp.hint")
            if failed { Text("roamSub.w208.stamp.retry").cyText(.bodyCompact).foregroundStyle(CYColor.dangerText).accessibilityIdentifier("roamSub.w208.stamp.failed") }
            if exchange == nil && fixtureReceipt == nil && !RoamExperienceCapabilities.stampExchange {
                Text("roamSub.w208.stamp.dormant").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("roamSub.w208.stamp.dormant")
            }
        }
        .coordinateSpace(name: Self.writeSpace)
    }
    /// MP `sgbtn` 投进信箱 / 换 TA 那张… (sending), in the bottom CTA.
    private var sendButton: some View {
        Button {
            Task { await send() }
        } label: { Text(LocalizedStringKey(working ? "roamSub.w208.stamp.sending" : "roamSub.w208.stamp.send")) }
            .buttonStyle(.cy(.primary)).disabled(!canSend && fixtureReceipt == nil)
            .accessibilityIdentifier("roamSub.w208.stamp.send")
    }
    /// MP `sgnote`: header + text field on one paper that follows the finger (tilt ±6°, scale .88 while held).
    /// The 投进信箱 button below stays the accessible way to send.
    private var noteCard: some View {
        VStack(alignment: .leading, spacing: CityStampPaper.noteGap) {
            // MP `sgnote__h`: title + counter on the left, the square photo on the right (tap = 拍一张 / 重拍).
            HStack(alignment: .top, spacing: CityStampPaper.noteGap) {
                VStack(alignment: .leading, spacing: 2) {
                    // vf 12-11: `.sgnote__ht` 25rpx 600 ink, `.sgnote__c` 21rpx hex 8A9099.
                    Text("roamSub.w208.stamp.noteHeader").cyText(.meta, weight: .semibold).foregroundStyle(CityStampPaper.ink).accessibilityAddTraits(.isHeader)
                    Text(verbatim: "\(note.count)/\(RoamStampSlip.captionLimit)").accessibilityLabel(Text("a11y.value.characters \(Int(note.count)) \(Int(RoamStampSlip.captionLimit))")).cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CityStampPaper.key)
                        .accessibilityIdentifier("roamSub.w208.stamp.counter")
                }
                Spacer(minLength: 0)
                Button { showsCamera = true } label: { photoSquare.frame(width: CYDS.Size.touch, height: CYDS.Size.touch).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(LocalizedStringKey(draft == nil ? "roamSub.w208.stamp.takePhoto" : "roamSub.w208.stamp.retake")))
                    .accessibilityIdentifier("roamSub.w208.stamp.takePhoto")
            }
            // vf 12-11 (MP `.sgnote__ta`): ink 29rpx 600 on the paper, a dashed rule under it (no raised field).
            TextField("roamSub.w208.stamp.placeholder", text: $note, axis: .vertical)
                .lineLimit(2...4)
                .cyText(.bodyCompact, weight: .semibold).foregroundStyle(CityStampPaper.ink)
                .padding(.vertical, CYDS.Space.x2)
                .overlay(alignment: .bottom) { CityStampDashRule().stroke(CityStampPaper.dash, style: CityStampPaper.dashStyle).frame(height: 1) }
                .onChange(of: note) { _, value in if value.count > RoamStampSlip.captionLimit { note = String(value.prefix(RoamStampSlip.captionLimit)) } }
                .accessibilityLabel(G8JS.text("g8js.stamp.noteLabel")) // MP citystamp wxml:45 aria-label
                .accessibilityIdentifier("roamSub.w208.stamp.note")
            // pp11 (MP citystamp wxml:47 `sgnote__meta`): the place on the left, the time the page opened on the right.
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                placeText
                Spacer(minLength: CYDS.Space.x2)
                Text(openedAt, format: .dateTime.hour().minute()).monospacedDigit()
            }
            .cyText(.caption).foregroundStyle(CityStampPaper.key)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roamSub.w208.stamp.noteMeta")
        }
        // vf 12-11 (MP `.sgnote`): white paper, padding 27/31/23rpx, radius 6rpx, the prototype paper shadow.
        .padding(.top, CityStampPaper.paperPadTop).padding(.horizontal, CityStampPaper.paperPadX).padding(.bottom, CityStampPaper.paperPadBottom)
        .background(CityStampPaper.paper, in: RoundedRectangle(cornerRadius: CityStampPaper.noteRadius, style: .continuous))
        .padding(.horizontal, CityStampPaper.paperInset)
        .scaleEffect(noteGrabbed ? 0.88 : 1)
        .rotationEffect(.degrees(noteTilt))
        .offset(noteDrag)
        .zIndex(1)
        .gesture(noteDragGesture)
        .accessibilityIdentifier("roamSub.w208.stamp.noteCard")
    }
    private var noteTilt: Double {
        Double(max(-6, min(6, noteDrag.width / 18)))
    }
    private var noteDragGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .named(Self.writeSpace))
            .onChanged { value in
                guard receipt == nil, !working else { return }
                noteGrabbed = true
                noteDrag = value.translation
                boxArmed = overBox(value.location)
            }
            .onEnded { value in
                let over = overBox(value.location)
                noteGrabbed = false
                boxArmed = false
                withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                    noteDrag = .zero
                }
                if over && (canSend || fixtureReceipt != nil) {
                    Task { await send() }
                }
            }
    }
    /// MP `_overBox`: judged by the finger, not the paper centre; 34 pt wider on each side, 24 pt above the box.
    private func overBox(_ point: CGPoint) -> Bool {
        guard boxFrame.width > 0 else { return false }
        let target = CGRect(x: boxFrame.minX - 34, y: boxFrame.minY - 24,
                            width: boxFrame.width + 68, height: boxFrame.height + 24)
        return target.contains(point)
    }
    @ViewBuilder private var cameraView: some View {
        if let cameraDestination { cameraDestination() } else { RoamStampCameraView() }
    }
    /// MP `sgnote__shot`: the shot as a square, else a dashed square with the camera glyph.
    /// vf 12-11 (MP `.sgnote__shot`): 69rpx square, radius 15rpx; solid ink ring with a shot, else dashed hex C9CDD3.
    @ViewBuilder private var photoSquare: some View {
        let shape = RoundedRectangle(cornerRadius: CityStampPaper.shotRadius, style: .continuous)
        if let raw = draft?.pictureURL, let url = URL(string: raw), url.scheme == "https" {
            CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { CYColor.skeletonBase }
                .frame(width: CityStampPaper.shot, height: CityStampPaper.shot).clipShape(shape)
                .overlay(shape.strokeBorder(CityStampPaper.ink, lineWidth: 1))
                .accessibilityHidden(true)
        } else {
            Image(systemName: "camera").cyText(.bodyCompact).foregroundStyle(CityStampPaper.small)
                .frame(width: CityStampPaper.shot, height: CityStampPaper.shot)
                .overlay(shape.strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(CityStampPaper.dash))
                .accessibilityHidden(true)
        }
    }
    /// MP opens on `cam` once; live routes only (fixtures and tests have no camera destination).
    private func openCameraFirst() {
        guard !cameraOffered, cameraDestination != nil, draft == nil, receipt == nil, fixtureReceipt == nil else { return }
        cameraOffered = true
        showsCamera = true
    }
    private func send() async {
        if let fixtureReceipt { receipt = fixtureReceipt; return }
        guard let exchange, let draft, !working else { return }
        working = true; failed = false
        defer { working = false }
        await exchange.submitOrRetry(draft)
        switch exchange.phase {
        case .exchanged, .noExchange: receipt = exchange.receipt
        case .unavailable: failed = false
        default: failed = true
        }
    }
}

/// Print step: slip fields, deterministic bars, tear (drag ≥ 80 pt) and scratch reveal. Reduce
/// Motion and VoiceOver get plain buttons; 收下，出发 stays locked until the caption is revealed.
@MainActor struct RoamStampSlipView: View {
    let slip: RoamStampSlip
    let place: Text
    let openedAt: Date
    /// Design fixture only (`e5b-stamp`): open on the collected slip (torn + revealed), so the sweep shows the stamp moment.
    var revealedAtStart: Bool = false
    /// Design fixture only: bundled MP art in place of the remote stamp photo (same art as the album tile).
    var sampleArt: Image? = nil
    @Environment(\.dismiss) private var dismiss
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.locale) private var locale
    @State private var torn = false
    @State private var pull: CGFloat = 0
    @State private var scratched: CGFloat = 0
    @State private var revealed = false
    private static let tearDistance: CGFloat = 80
    private static let scratchNeeded: CGFloat = 600
    private var plainControls: Bool { reduceMotion || voiceOver }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // vf 12-11 (MP citystamp wxml:76-81 `.sgprinter`): the brushed-silver printer sits above the slip again
            // (supersedes N-r11-4); no drop shadow under it (N-RSTAMP r10). After the tear a paper stub stays in the slot.
            RoamStampPrinterView(torn: torn)
                .padding(.horizontal, CityStampPaper.printerInset)
                .zIndex(2)
            if !slip.got {
                // MP `.sgempty`: centred 31rpx 600 white line + 25rpx white 60 % note.
                VStack(spacing: CYDS.Space.x2) {
                    if let reason = slip.reason { Text(verbatim: reason).cyText(.bodyCompact, weight: .semibold) }
                    else { Text("roamSub.w208.stamp.noTicket").cyText(.bodyCompact, weight: .semibold) }
                    Text("roamSub.w208.stamp.noTicketHint").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CityStampPaper.emptyMinHeight)
                .accessibilityElement(children: .combine).accessibilityIdentifier("roamSub.w208.stamp.noExchange")
            } else {
                paper.padding(.horizontal, CityStampPaper.slipInset)
                    .padding(.top, -CityStampPaper.slipTuck)
                    .offset(y: torn ? 0 : pull)
                    .gesture(DragGesture().onChanged { value in
                        guard !torn, !plainControls else { return }
                        pull = max(0, value.translation.height)
                    }.onEnded { _ in
                        guard !torn else { return }
                        if pull >= Self.tearDistance { torn = true }
                        withAnimation(reduceMotion ? nil : .spring) { pull = 0 }
                    })
                if !torn {
                    Text("roamSub.w208.stamp.tearHint").cyText(.caption).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
                    if plainControls {
                        Button("roamSub.w208.stamp.tear") { torn = true }.accessibilityIdentifier("roamSub.w208.stamp.tear")
                    }
                } else if !revealed {
                    Text("roamSub.w208.stamp.scratchHint").cyText(.caption).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
                    Button("roamSub.w208.stamp.scratch") { revealed = true }.accessibilityIdentifier("roamSub.w208.stamp.scratch")
                } else {
                    Text("roamSub.w208.stamp.takeHint").cyText(.caption).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
                }
            }
            // pp11 (MP citystamp wxml:122-126 `sgfoot`): 保存到相册 (only with a ticket) then 收下，出发.
            if RoamStampSlipPhotoPort.shouldShowPhotoBlock(got: slip.got) {
                RoamStampSlipSaveRow(torn: torn, pictureURL: slip.pictureURL)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            Button {
                dismiss()
            } label: { Text("roamSub.w208.stamp.done") }
                .buttonStyle(.cy(.primary)).disabled(slip.got && !revealed)
                .accessibilityIdentifier("roamSub.w208.stamp.done")
            if slip.got && !revealed { Text("roamSub.w208.stamp.revealFirst").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
        }
        .cyAnimation(CYMotion.smooth, value: torn)
        .cyAnimation(CYMotion.smooth, value: revealed)
        .cyHaptic(.impactMedium, trigger: torn, where: CYHapticTransition.turnedOn)
        .cyHaptic(.success, trigger: revealed, where: CYHapticTransition.turnedOn)
        .onAppear(perform: openRevealedIfAsked)
    }
    private func openRevealedIfAsked() {
        guard revealedAtStart, slip.got, !revealed else { return }
        torn = true
        revealed = true
    }
    /// vf 12-11 (MP citystamp wxss `.sgslip`): the white thermal slip — ink hex 17191C, keys 20rpx hex 8A9099, dashed rules
    /// hex D7DAE0 with 17rpx margins, 33rpx bold place, 50rpx bold serial, 288rpx photo, grey poem well, barcode strip.
    private var paper: some View {
        VStack(alignment: .leading, spacing: CityStampPaper.ruleGap) {
            HStack(alignment: .center, spacing: CityStampPaper.ruleGap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("roamSub.w208.stamp.departure").cyText(.caption).foregroundStyle(CityStampPaper.key)
                    place.cyText(.cardTitle, weight: .bold)
                    Text(openedAt, format: .dateTime.hour().minute()).cyText(.caption).foregroundStyle(CityStampPaper.small)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("roamSub.w208.stamp.serialLabel").cyText(.caption).foregroundStyle(CityStampPaper.key)
                    // MP .sgslip__od-r: 签号 + the number only.
                    Text(verbatim: slip.serial).cyText(.pageTitle, weight: .bold, monospacedDigit: true).accessibilityIdentifier("roamSub.w208.stamp.serial")
                }
            }
            CityStampDashRule().stroke(CityStampPaper.dash, style: CityStampPaper.dashStyle).frame(height: 1)
            HStack(alignment: .top, spacing: CityStampPaper.ruleGap) {
                VStack(alignment: .leading, spacing: 2) { Text("roamSub.w208.stamp.leftBy").cyText(.caption).foregroundStyle(CityStampPaper.key); Text("roamSub.w208.stamp.someone").cyText(.meta, weight: .semibold) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text("roamSub.w208.stamp.leftAt").cyText(.caption).foregroundStyle(CityStampPaper.key)
                    Text(verbatim: slip.leftAtText(locale: locale) ?? "—").cyText(.meta, weight: .semibold, monospacedDigit: true)
                        .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: slip.leftAtText(locale: locale)))
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            CityStampDashRule().stroke(CityStampPaper.dash, style: CityStampPaper.dashStyle).frame(height: 1)
            if RoamStampSlipPhotoPort.shouldShowPhotoBlock(got: slip.got) {
                RoamStampSlipPhotoView(pictureURL: slip.pictureURL, sampleArt: sampleArt)
                CityStampDashRule().stroke(CityStampPaper.dash, style: CityStampPaper.dashStyle).frame(height: 1)
            }
            Text("roamSub.w208.stamp.forYou").cyText(.caption).foregroundStyle(CityStampPaper.key)
            ZStack {
                Group {
                    if let caption = slip.caption { Text(verbatim: caption) } else { Text("roamSub.w208.stamp.noCaption") }
                }.cyText(.bodyCompact, weight: .semibold).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .padding(.top, CityStampPaper.poemPadTop).padding(.horizontal, CityStampPaper.poemPadX).padding(.bottom, CityStampPaper.poemPadBottom)
                    .frame(minHeight: CityStampPaper.poemMinHeight)
                    .background(CityStampPaper.well, in: RoundedRectangle(cornerRadius: CityStampPaper.poemRadius, style: .continuous))
                    .accessibilityHidden(!revealed)
                    .accessibilityIdentifier("roamSub.w208.stamp.caption")
                if !revealed {
                    RoundedRectangle(cornerRadius: CityStampPaper.poemRadius).fill(Color.gray.opacity(max(0.15, 1 - Double(scratched / Self.scratchNeeded))))
                        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                            guard torn, !plainControls else { return }
                            scratched += abs(value.translation.width) / 8 + abs(value.translation.height) / 8
                            if scratched >= Self.scratchNeeded * 0.6 { revealed = true }
                        })
                        .accessibilityHidden(true)
                }
            }
            CityStampDashRule().stroke(CityStampPaper.dash, style: CityStampPaper.dashStyle).frame(height: 1)
            // vf 12-11 (MP `.sgbar`): the barcode strip is back — 58rpx tall, 82 % wide, bars from `RoamStampSlip.bars`.
            CityStampBarcode(bars: slip.bars)
                .frame(height: CityStampPaper.barHeight)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
        .foregroundStyle(CityStampPaper.ink)
        .padding(.top, CityStampPaper.paperPadTop).padding(.horizontal, CityStampPaper.paperPadX).padding(.bottom, CityStampPaper.slipPadBottom)
        .background(CityStampPaper.paper)
            .accessibilityElement(children: .contain).accessibilityIdentifier("roamSub.w208.stamp.slip")
            .roamStampCollectedBurst(revealed)
    }
}

/// `citynode-code` title (node name, default 据点). 出示给商家扫码,即可领取优惠券 sits under the code in VerificationCodeView.
/// Exchanged stamp photo on the city-stamp print slip (mini-program `sgslip__photo`).
/// Reuses the album card's remote-image rule; strings are existing keys.
/// MP citystamp `.sgprinter`: brushed-silver body (`printer-body.jpg`) with the paper slot (`printer-slot.jpg`);
/// after the tear a stub of paper stays in the slot. Sizes are the MP rpx values at 750 rpx = 375 pt. Decoration only.
struct RoamStampPrinterView: View {
    let torn: Bool
    var body: some View {
        ZStack(alignment: .top) {
            MPAsset.Other.printerBody.resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: 63.5).clipped()
            MPAsset.Other.printerSlot.resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: 14.5).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                .padding(.horizontal, 15.5).padding(.top, 24)
            if torn {
                Rectangle().fill(Color.white).frame(height: 6.5)
                    .padding(.horizontal, 19).padding(.top, 31.5)
            }
        }
        .frame(height: 63.5)
        .clipShape(RoundedRectangle(cornerRadius: 12.5, style: .continuous))
        // N-RSTAMP (r10): no drop shadow under the printer art.
        .accessibilityHidden(true)
    }
}

struct RoamStampSlipPhotoView: View {
    let pictureURL: String?
    var sampleArt: Image? = nil
    var body: some View {
        Group {
            if let sampleArt {
                sampleArt.resizable().scaledToFill()
            } else if let url = RoamStampSlipPhotoPort.displayURL(pictureURL) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else if phase.error != nil { Label("roam.experience.imageUnavailable", systemImage: "photo.badge.exclamationmark") }
                    else { CYSkeleton(label: "roam.loading") }
                }
            } else {
                Label("roam.experience.imageUnavailable", systemImage: "photo")
            }
        }
        // vf 12-11 (MP `.sgslip__photo`): 288rpx tall, radius 6rpx.
        .frame(maxWidth: .infinity).frame(height: CityStampPaper.photoHeight)
        .clipShape(RoundedRectangle(cornerRadius: CityStampPaper.noteRadius))
        .accessibilityLabel(Text("roam.experience.stampImage"))
        .accessibilityIdentifier("roamSub.w208.stamp.photo")
    }
}

/// G8-journey S: wave2 `scene-roam-poi-detail` node-card lines (wxml:38-45, 80) as pure rules.
enum G8JSPOINodeLines {
    /// `node.templateTitle || node.name || '—'`.
    static func title(_ node: RoamNodeDetail) -> String {
        for raw in [node.templateTitle, node.name] {
            if let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return "—"
    }
    /// `photoRequireDesc`, shown only on a photo node; blank → nothing.
    static func photoBrief(_ node: RoamNodeDetail) -> String? {
        guard node.photoRequired, let text = node.photoRequireDesc?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
    /// Badge line only when the node carries a badge code: done → 地点挑战已完成…, else 完成挑战，收藏….
    static func badgeKey(_ node: RoamNodeDetail) -> String? {
        guard let code = node.badgeCode?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty else { return nil }
        return node.completed ? "g8js.poi.badge.done" : "g8js.poi.badge.todo"
    }
    /// Status label for a non-interactive primary: 挑战已完成, or the MP disabled 开始挑战.
    static func statusKey(_ primary: RoamPOINodePresentation.PrimaryAction) -> String {
        primary == .completed ? "g8js.poi.primary.completed" : "g8js.poi.primary.start"
    }
}

/// vf 12-11: mini-program city-stamp paper values (subpackageRoam/citystamp/index.wxss), rpx × 390 / 750.
/// The paper colours are the play-story tokens (white page, hex 111 ink, hex 8C91A0 muted) — the nearest tokens to the
/// prototype's hex FFFFFF / hex 17191C / hex 8A9099; no raw hex in App/.
enum CityStampPaper {
    private static var palette: CYDomainPalette { CYDomainPalette(.player) }
    static var paper: Color { palette.playStoryPage }
    static var ink: Color { palette.playStoryText }
    static var key: Color { palette.playStoryAccentFade }
    static var small: Color { palette.playStoryMuted }
    static var well: Color { palette.playStorySurface }
    static var dash: Color { palette.playStoryAccentFade.opacity(0.5) }
    // The prototype paper `box-shadow` is left out: the app's design gates allow no drop shadows on content (v3).
    static var dashStyle: StrokeStyle { StrokeStyle(lineWidth: 1, dash: [3, 2]) }
    /// `.sg` padding 38rpx.
    static let pageX: CGFloat = 20
    static let stackGap: CGFloat = 10
    /// `.sgnote` margin 42rpx (relative to the page gutter: 42 − 38 rpx).
    static let paperInset: CGFloat = 2
    /// `.sgnote` / `.sgslip` padding 27rpx 31rpx 23rpx (slip bottom 19rpx).
    static let paperPadTop: CGFloat = 14
    static let paperPadX: CGFloat = 16
    static let paperPadBottom: CGFloat = 12
    static let slipPadBottom: CGFloat = 10
    /// `.sgnote` radius 6rpx; `.sgnote__h` gap 19rpx.
    static let noteRadius: CGFloat = 3
    static let noteGap: CGFloat = 10
    /// `.sgnote__shot` 69rpx, radius 15rpx.
    static let shot: CGFloat = 36
    static let shotRadius: CGFloat = 8
    /// `.sgpb__wrap` max-width 431rpx.
    static let mailboxWidth: CGFloat = 224
    /// `.sgprinter` margin 0 8rpx; `.sgpaperwrap` margin 0 42rpx + padding 15rpx; −63rpx tuck under the slot.
    static let printerInset: CGFloat = 4
    static let slipInset: CGFloat = 30
    static let slipTuck: CGFloat = 16
    /// `.sgslip__hr` margin 17rpx.
    static let ruleGap: CGFloat = 9
    /// `.sgslip__photo` 288rpx.
    static let photoHeight: CGFloat = 150
    /// `.sgslip__poem` padding 15/19/12rpx, radius 12rpx, min-height 123rpx.
    static let poemPadTop: CGFloat = 8
    static let poemPadX: CGFloat = 10
    static let poemPadBottom: CGFloat = 6
    static let poemRadius: CGFloat = 6
    static let poemMinHeight: CGFloat = 64
    /// `.sgbar` 58rpx.
    static let barHeight: CGFloat = 30
    /// `.sgempty` keeps the centre of the free space.
    static let emptyMinHeight: CGFloat = 160
}

/// MP `.sgslip__hr` / `.sgnote__ta` dashed rule (one horizontal line, stroked by the caller).
struct CityStampDashRule: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// MP `.sgbar`: bars from `RoamStampSlip.bars` (width / gap in px), 82 % of the slip width, ink colour.
struct CityStampBarcode: View {
    let bars: [RoamStampSlip.Bar]
    var body: some View {
        GeometryReader { proxy in
            let total = CGFloat(bars.reduce(0) { $0 + $1.width + $1.gap })
            let scale = total > 0 ? proxy.size.width * 0.82 / total : 0
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, bar in
                    Rectangle().fill(CityStampPaper.ink)
                        .frame(width: CGFloat(bar.width) * scale)
                        .padding(.trailing, CGFloat(bar.gap) * scale)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

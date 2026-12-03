import SwiftUI

@MainActor struct RoamVoucherEntryView: View {
    @State private var poiID = ""
    @Environment(\.verificationCodeFactory) private var codeFactory
    private var target: VerificationCodeTarget? {
        guard let id = Int(poiID), id > 0 else { return nil }
        return .init(kind: .cityVoucher, id: id)
    }
    var body: some View {
        List {
            Section {
                TextField("roam.experience.poiID", text: $poiID).keyboardType(.numberPad)
                    .accessibilityIdentifier("roam.experience.voucher.poiID")
                if let target {
                    if let codeFactory {
                        NavigationLink("verificationCode.city.open") { VerificationCodeView(model: codeFactory(target)) }
                            .accessibilityIdentifier("verificationCode.city.open")
                    } else { CYEmptyState(systemImage: "lock", "verificationCode.phase.disabled") }
                } else {
                    Label("roam.experience.voucherMissing", systemImage: "questionmark.circle")
                    Text("roam.experience.voucherMissingHint").cyText(.meta)
                }
                Text("verificationCode.city.authority").cyText(.bodyCompact).foregroundStyle(.secondary)
            }
        }
        .cyGroupedSurface()
        .cyPageTitle("roam.experience.voucher")
        .cyTransparentEdgeNav()
        .accessibilityIdentifier("roam.experience.voucher")
        .cyDomainScreen(.player)
    }
}

// MARK: - Hangout v2 & Map POI Taxonomy

/// City hangout POI taxonomy ported from the Hangout v2 / Map Taxonomy system.
enum CYHangoutTaxonomy: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all
    case cafe
    case bar
    case venue
    case bookstore
    case nightwalk

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .cafe: return "咖啡茶饮"
        case .bar: return "小酒馆"
        case .venue: return "展演空间"
        case .bookstore: return "书店买手"
        case .nightwalk: return "城市夜游"
        }
    }

    var systemImage: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .cafe: return "cup.and.saucer.fill"
        case .bar: return "wineglass.fill"
        case .venue: return "theatermasks.fill"
        case .bookstore: return "book.closed.fill"
        case .nightwalk: return "moon.stars.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .all: return "附近全部城市聚会"
        case .cafe: return "手冲 · 特调 · 午后漫谈"
        case .bar: return "精酿 · 爵士 · 微醺夜话"
        case .venue: return "看展 · 演出 · 剧场同好"
        case .bookstore: return "独立书店 · 选物 · 城市漫步"
        case .nightwalk: return "滨江夜行 · 街头摄影 · 城市光影"
        }
    }
}

/// Horizontal category filter rail for the city hangout taxonomy.
struct CYHangoutTaxonomyBar: View {
    @Binding var selection: CYHangoutTaxonomy
    var counts: [CYHangoutTaxonomy: Int] = [:]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(CYHangoutTaxonomy.allCases) { category in
                        CYChip(
                            verbatim: category.title,
                            systemImage: category.systemImage,
                            count: counts[category],
                            isSelected: selection == category
                        ) {
                            CYHaptics.selection.play()
                            withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                                selection = category
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            HStack(spacing: CYDS.Space.x2) {
                Circle()
                    .fill(CYDS.Tone.accent)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Image(systemName: selection.systemImage)
                    .imageScale(.small)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                Text(verbatim: selection.subtitle)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.hangout.taxonomyBar")
    }
}

/// View model item for an OLED-dark Liquid Glass hangout gathering card.
struct CYHangoutGatheringItem: Identifiable, Hashable, Sendable {
    let id: String
    let taxonomy: CYHangoutTaxonomy
    let title: String
    let spotName: String
    let distanceText: String
    let timeText: String
    let hostName: String
    let participantNames: [String]
    let capacity: Int

    var joinedCount: Int { participantNames.count }
    var remainingSlots: Int { max(0, capacity - joinedCount) }

    static let curatedSamples: [CYHangoutGatheringItem] = [
        CYHangoutGatheringItem(
            id: "hangout-cafe-1",
            taxonomy: .cafe,
            title: "安福路手冲拼豆与胶片闲聊",
            spotName: "永康路 · 独立咖啡馆",
            distanceText: "320m",
            timeText: "今天 15:30",
            hostName: "林屿",
            participantNames: ["林屿", "阿梨", "陈默"],
            capacity: 5
        ),
        CYHangoutGatheringItem(
            id: "hangout-bar-1",
            taxonomy: .bar,
            title: "黑胶爵士微醺拼桌局",
            spotName: "巨鹿路 · 隐秘小酒馆",
            distanceText: "680m",
            timeText: "今晚 20:30",
            hostName: "周骁",
            participantNames: ["周骁", "苏白", "陆念", "嘉禾"],
            capacity: 6
        ),
        CYHangoutGatheringItem(
            id: "hangout-venue-1",
            taxonomy: .venue,
            title: "当代影像展同行导览与映后谈",
            spotName: "西岸 · 艺术展演空间",
            distanceText: "1.2km",
            timeText: "明天 14:00",
            hostName: "沈清",
            participantNames: ["沈清", "言蹊"],
            capacity: 4
        ),
        CYHangoutGatheringItem(
            id: "hangout-bookstore-1",
            taxonomy: .bookstore,
            title: "独立书店盲选一本书交换计划",
            spotName: "愚园路 · 书店买手集合店",
            distanceText: "540m",
            timeText: "周六 16:00",
            hostName: "夏至",
            participantNames: ["夏至", "南风", "清和"],
            capacity: 6
        ),
        CYHangoutGatheringItem(
            id: "hangout-nightwalk-1",
            taxonomy: .nightwalk,
            title: "苏州河沿岸城市夜游与霓虹扫街",
            spotName: "北外滩 · 河畔步道起点",
            distanceText: "850m",
            timeText: "今晚 21:00",
            hostName: "顾城",
            participantNames: ["顾城", "北辰", "知秋"],
            capacity: 8
        )
    ]
}

/// Shared host + participant avatar stack used across Hangout v2 and Nearby Teams cards.
struct CYHangoutAvatarStack: View {
    let hostName: String
    let participantNames: [String]
    let capacity: Int
    var extraJoined: Bool = false

    private var visibleNames: [String] {
        let base = participantNames.isEmpty ? [hostName] : participantNames
        return Array(base.prefix(4))
    }

    private var displayCount: Int {
        let baseCount = max(participantNames.count, hostName.isEmpty ? 0 : 1)
        return min(capacity, baseCount + (extraJoined ? 1 : 0))
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            HStack(spacing: -CYDS.Space.x2) {
                ForEach(Array(visibleNames.enumerated()), id: \.offset) { index, name in
                    CYAvatarView(
                        name: name,
                        size: .xs,
                        showAccentRing: index == 0
                    )
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "\(hostName) 发起")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Text(verbatim: "\(displayCount)/\(capacity) 人在局")
                    .cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
}

/// OLED-dark Liquid Glass gathering card for Hangout v2.
struct CYHangoutCard: View {
    let item: CYHangoutGatheringItem
    let isJoined: Bool
    let onToggleJoin: () -> Void

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
    }

    private var spotsLeft: Int {
        max(0, item.remainingSlots - (isJoined ? 1 : 0))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            headerRow
            titleBlock
            Divider()
            participantRow
            CYButton(variant: isJoined ? .secondary : .primary, action: onToggleJoin) {
                Text(verbatim: isJoined ? "已加入 · 取消报名" : "报名入局")
            }
        }
        .padding(CYDS.Space.x4)
        .cyGlass(in: cardShape)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.hangout.card.\(item.id)")
    }

    private var headerRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: item.taxonomy.systemImage)
                .imageScale(.small)
                .foregroundStyle(CYDS.Tone.accent)
                .accessibilityHidden(true)
            Text(verbatim: item.taxonomy.title)
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            HStack(spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "location")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    Text(verbatim: item.distanceText)
                }
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "clock")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    Text(verbatim: item.timeText)
                }
            }
            .cyText(.meta, monospacedDigit: true)
            .foregroundStyle(CYDS.Tone.text2)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: item.title)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "mappin.and.ellipse")
                    .imageScale(.small)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text(verbatim: item.spotName)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
    }

    private var participantRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            CYHangoutAvatarStack(
                hostName: item.hostName,
                participantNames: item.participantNames,
                capacity: item.capacity,
                extraJoined: isJoined
            )
            Spacer(minLength: CYDS.Space.x2)
            Text(verbatim: spotsLeft > 0 ? "余 \(spotsLeft) 位" : "已满员")
                .cyText(.meta, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(spotsLeft > 0 ? CYDS.Tone.success : CYDS.Tone.text2)
        }
    }
}

struct RoamHangoutUnavailableView: View {
    @State private var selectedTaxonomy: CYHangoutTaxonomy = .all
    @State private var joinedIDs: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items = CYHangoutGatheringItem.curatedSamples

    private var filteredItems: [CYHangoutGatheringItem] {
        guard selectedTaxonomy != .all else { return items }
        return items.filter { $0.taxonomy == selectedTaxonomy }
    }

    private var taxonomyCounts: [CYHangoutTaxonomy: Int] {
        var result: [CYHangoutTaxonomy: Int] = [.all: items.count]
        for category in CYHangoutTaxonomy.allCases where category != .all {
            result[category] = items.filter { $0.taxonomy == category }.count
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                CYHangoutTaxonomyBar(selection: $selectedTaxonomy, counts: taxonomyCounts)
                    .padding(.top, CYDS.Space.x2)

                VStack(spacing: CYDS.Space.x3) {
                    ForEach(filteredItems) { item in
                        let joined = joinedIDs.contains(item.id)
                        CYHangoutCard(item: item, isJoined: joined) {
                            toggleJoin(item.id)
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .animation(reduceMotion ? nil : CYMotion.snappy, value: selectedTaxonomy)

                statusNoticeCard
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x6)
            }
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPageTitle("roam.experience.hangout")
        .cyTransparentEdgeNav()
        .accessibilityIdentifier("roam.experience.hangout.unavailable")
        .cyDomainScreen(.player)
    }

    private var statusNoticeCard: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Image(systemName: "person.3")
                .imageScale(.medium)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("roam.experience.hangoutUnavailable")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Text("roam.experience.hangoutHint")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CYDS.Space.x4)
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private func toggleJoin(_ id: String) {
        let joining = !joinedIDs.contains(id)
        if joining {
            CYHaptics.success.play()
        } else {
            CYHaptics.selection.play()
        }
        withAnimation(reduceMotion ? nil : CYMotion.snappy) {
            if joining {
                joinedIDs.insert(id)
            } else {
                joinedIDs.remove(id)
            }
        }
    }
}

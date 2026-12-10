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

    var title: LocalizedStringKey {
        switch self {
        case .all: return "roam.hangout.taxonomy.all"
        case .cafe: return "roam.hangout.taxonomy.cafe"
        case .bar: return "roam.hangout.taxonomy.bar"
        case .venue: return "roam.hangout.taxonomy.venue"
        case .bookstore: return "roam.hangout.taxonomy.bookstore"
        case .nightwalk: return "roam.hangout.taxonomy.nightwalk"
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

    var subtitle: LocalizedStringKey {
        switch self {
        case .all: return "roam.hangout.taxonomy.all.subtitle"
        case .cafe: return "roam.hangout.taxonomy.cafe.subtitle"
        case .bar: return "roam.hangout.taxonomy.bar.subtitle"
        case .venue: return "roam.hangout.taxonomy.venue.subtitle"
        case .bookstore: return "roam.hangout.taxonomy.bookstore.subtitle"
        case .nightwalk: return "roam.hangout.taxonomy.nightwalk.subtitle"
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
                            category.title,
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
                Text(selection.subtitle)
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

    /// The Hangout v2 sample gatherings shown while hangouts are unavailable, in the reader's language.
    static func curatedSamples(locale: Locale) -> [CYHangoutGatheringItem] {
        func text(_ key: String) -> String { appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale) }
        func distance(_ meters: Double) -> String { LocaleDisplay.distance(meters: meters, locale: locale) ?? "" }
        func names(_ keys: [String]) -> [String] { keys.map { text("roam.hangout.sample.name.\($0)") } }
        return [
            CYHangoutGatheringItem(
                id: "hangout-cafe-1",
                taxonomy: .cafe,
                title: text("roam.hangout.sample.cafe.title"),
                spotName: text("roam.hangout.sample.cafe.spot"),
                distanceText: distance(320),
                timeText: text("roam.hangout.sample.cafe.time"),
                hostName: text("roam.hangout.sample.name.linyu"),
                participantNames: names(["linyu", "ali", "chenmo"]),
                capacity: 5
            ),
            CYHangoutGatheringItem(
                id: "hangout-bar-1",
                taxonomy: .bar,
                title: text("roam.hangout.sample.bar.title"),
                spotName: text("roam.hangout.sample.bar.spot"),
                distanceText: distance(680),
                timeText: text("roam.hangout.sample.bar.time"),
                hostName: text("roam.hangout.sample.name.zhouxiao"),
                participantNames: names(["zhouxiao", "subai", "lunian", "jiahe"]),
                capacity: 6
            ),
            CYHangoutGatheringItem(
                id: "hangout-venue-1",
                taxonomy: .venue,
                title: text("roam.hangout.sample.venue.title"),
                spotName: text("roam.hangout.sample.venue.spot"),
                distanceText: distance(1200),
                timeText: text("roam.hangout.sample.venue.time"),
                hostName: text("roam.hangout.sample.name.shenqing"),
                participantNames: names(["shenqing", "yanxi"]),
                capacity: 4
            ),
            CYHangoutGatheringItem(
                id: "hangout-bookstore-1",
                taxonomy: .bookstore,
                title: text("roam.hangout.sample.bookstore.title"),
                spotName: text("roam.hangout.sample.bookstore.spot"),
                distanceText: distance(540),
                timeText: text("roam.hangout.sample.bookstore.time"),
                hostName: text("roam.hangout.sample.name.xiazhi"),
                participantNames: names(["xiazhi", "nanfeng", "qinghe"]),
                capacity: 6
            ),
            CYHangoutGatheringItem(
                id: "hangout-nightwalk-1",
                taxonomy: .nightwalk,
                title: text("roam.hangout.sample.nightwalk.title"),
                spotName: text("roam.hangout.sample.nightwalk.spot"),
                distanceText: distance(850),
                timeText: text("roam.hangout.sample.nightwalk.time"),
                hostName: text("roam.hangout.sample.name.gucheng"),
                participantNames: names(["gucheng", "beichen", "zhiqiu"]),
                capacity: 8
            )
        ]
    }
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
                Text("roam.hangout.hostedBy \(hostName)")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                Text("roam.hangout.inCount \(displayCount) \(capacity)")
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
                Text(isJoined ? "roam.hangout.joined.cancel" : "roam.hangout.join")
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
            Text(item.taxonomy.title)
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
                    .lineLimit(2)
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
            Text(spotsLeft > 0 ? "roam.hangout.spotsLeft \(spotsLeft)" : "roam.hangout.full")
                .cyText(.meta, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(spotsLeft > 0 ? CYDS.Tone.success : CYDS.Tone.text2)
        }
    }
}

struct RoamHangoutUnavailableView: View {
    @State private var selectedTaxonomy: CYHangoutTaxonomy = .all
    @State private var joinedIDs: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var items: [CYHangoutGatheringItem] { CYHangoutGatheringItem.curatedSamples(locale: locale) }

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

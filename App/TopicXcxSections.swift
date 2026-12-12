import SwiftUI

/// Mini-program `pages/topic/index` sections layered onto the existing topic detail list.
enum TopicXcxTab: Int, CaseIterable, Identifiable {
    case details, nodes, route
    var id: Int { rawValue }
    /// Free exploration names the third tab 地点; city orienteering keeps 路线.
    /// Same keys as `titleKey`, for `appLocalized` (CYTabs takes resolved titles).
    func titleKeyString(productType: Int) -> String {
        switch self {
        case .details: return "topicXcx.tab.details"
        case .nodes: return "topicXcx.tab.nodes"
        case .route: return productType == 2 ? "topicXcx.tab.places" : "topicXcx.tab.route"
        }
    }
    func titleKey(productType: Int) -> LocalizedStringKey {
        switch self {
        case .details: return "topicXcx.tab.details"
        case .nodes: return "topicXcx.tab.nodes"
        case .route: return productType == 2 ? "topicXcx.tab.places" : "topicXcx.tab.route"
        }
    }
    var anchor: String { "topicXcx.anchor.\(rawValue)" }
}

/// Mini-program 详情 / 故事 / 路线 tabs as a system segmented `Picker` (native r2);
/// jumps to each section cleanly so every row stays reachable. Free exploration uses 地点 for the third tab.
struct TopicXcxTabs: View {
    let proxy: ScrollViewProxy
    var productType: Int = 0
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var ownSelection: TopicXcxTab = .details
    /// Shared selection, so the inline and the pinned copy of the tabs show the same tab.
    private var shared: Binding<TopicXcxTab>?

    init(proxy: ScrollViewProxy, productType: Int = 0) {
        self.proxy = proxy; self.productType = productType
    }

    /// Binds the selected tab to a value the page owns (the pinned copy reads the same one).
    func selection(_ binding: Binding<TopicXcxTab>) -> Self { var copy = self; copy.shared = binding; return copy }

    private var selection: Binding<TopicXcxTab> { shared ?? $ownSelection }

    var body: some View {
        Picker(selection: selection) {
            ForEach(TopicXcxTab.allCases) { tab in
                Text(verbatim: appLocalized(String.LocalizationValue(tab.titleKeyString(productType: productType)), locale: locale))
                    .tag(tab)
            }
        } label: {
            Text(TopicXcxTab.details.titleKey(productType: productType))
        }
        .cyAdaptiveSegmented()
        .labelsHidden()
            .accessibilityIdentifier("topic.tabs")
            .cyHaptic(.selection, trigger: selection.wrappedValue)
            .onChange(of: selection.wrappedValue) { _, tab in
                withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) {
                    proxy.scrollTo(tab.anchor, anchor: .top)
                }
            }
    }
}

/// Full-bleed progressive-blur hero for the topic entry (`CYFullBleedHero` + `CYProgressiveBlur`).
/// Bleeds 0 pt edge-to-edge behind the transparent nav bar and melts seamlessly into `CYDS.Tone.bg`.
/// When multiple covers are provided, renders a full-bleed swipeable paging carousel.
struct TopicXcxCinematicHero: View {
    let topic: TopicDetail
    let covers: [String]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @State private var selectedCoverIndex = 0

    /// vf 12-11 (MP `.topic .det1.dt`): the hero is `height: 90vh; min-height: 1300rpx`, the photo melting into #000.
    private var heroHeight: CGFloat {
        max(TopicXcxMP.rpx(1300), TopicXcxMP.screenHeight * 0.9)
    }

    private var showsCarousel: Bool {
        RetainedPublicImageReader().enabled && covers.count > 1
    }

    var body: some View {
        Group {
            if showsCarousel {
                carouselHero
            } else {
                // MP `dt__shade`: clear until ~48 %, then black by 90 % (no extra blur band above the caption).
                CYFullBleedHero(height: heroHeight, blurStart: 0.6) {
                    heroArtwork
                } caption: {
                    captionBlock
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var carouselHero: some View {
        ZStack(alignment: .bottomLeading) {
            TabView(selection: $selectedCoverIndex) {
                ForEach(Array(covers.enumerated()), id: \.offset) { index, source in
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay { coverPhoto(source) }
                        .clipped()
                        .tag(index)
                }
            }
            // MP `dt__dots` are drawn above the caption, not the system page dots.
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxWidth: .infinity)
            .frame(height: heroHeight)

            // MP `dt__shade`: rgba(0,0,0,.2) at the top, clear 12–48 %, .58 at 68 %, .92 at 82 %, #000 from 90 %.
            LinearGradient(
                stops: [
                    .init(color: CYDS.Tone.bg.opacity(0.2), location: 0),
                    .init(color: .clear, location: 0.12),
                    .init(color: .clear, location: 0.48),
                    .init(color: CYDS.Tone.bg.opacity(0.58), location: 0.68),
                    .init(color: CYDS.Tone.bg.opacity(0.92), location: 0.82),
                    .init(color: CYDS.Tone.bg, location: 0.9)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                coverDots
                    .padding(.bottom, TopicXcxMP.rpx(40))
                captionBlock
            }
            .foregroundStyle(CYDS.Tone.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: heroHeight)
        .clipped()
    }

    /// MP `dt__dot`: 6 pt dots, the current one a 15.5 pt white pill, others white .4.
    private var coverDots: some View {
        HStack(spacing: TopicXcxMP.rpx(10)) {
            ForEach(covers.indices, id: \.self) { index in
                let on = index == selectedCoverIndex
                Capsule()
                    .fill(on ? Color.white : Color.white.opacity(0.4))
                    .frame(width: on ? TopicXcxMP.rpx(31) : TopicXcxMP.rpx(12), height: TopicXcxMP.rpx(12))
            }
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// MP `hero-info dt__txt`: 23 pt side inset, 27 pt from the bottom (the hero container adds its own 16 / 20 pt).
    private var captionBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            heroCaption
        }
        .padding(.horizontal, max(0, TopicXcxMP.rpx(46) - CYDS.Space.pageX))
        .padding(.bottom, max(0, TopicXcxMP.rpx(54) - CYDS.Space.x5))
        .allowsHitTesting(false)
    }

    /// vf 12-11 (MP index.wxml:88-95): publisher → place → title → one-line intro. The type, rating, medal, category
    /// and club chips are not on the MP hero (the stat bar carries rating and medal; the lineup carries the club).
    @ViewBuilder private var heroCaption: some View {
        // pp7 (MP index.wxml:89-92, 102): publisher (avatar + name + 发布) over the title; the owner sees the review state.
        if topic.publisher != nil || topic.ownerReviewLabel != nil {
            publisherRow
                .padding(.bottom, TopicXcxMP.rpx(23))
        }
        if let place = Self.placeLine(topic.addressName) {
            // MP `hero-place`: 12 pt secondary line over the title.
            Text(verbatim: place)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.bottom, TopicXcxMP.rpx(8))
                .accessibilityIdentifier("topic.hero.place")
        }
        // MP `hero-title`: 69rpx, weight 600, line-height 1.08.
        Text(verbatim: topic.name)
            .cyText(.display, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("topic.detail.title")
            .cyHeroTitleRise()
        if let intro = TopicXcxFacts.heroIntro(topic.subtitle) {
            // MP `hero-desc`: 27rpx, white .8, 27rpx under the title.
            Text(verbatim: intro)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text.opacity(0.8))
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                .padding(.top, TopicXcxMP.rpx(27))
        }
    }

    /// MP `placeLine(addressName)` (topic-detail-facts.js): 「城市 · 区」 from the address head, else nothing.
    /// The pattern is written with escapes: 省 / 自治区 / 特别行政区 / 市 / 区 / 县 / 旗 / 城.
    static func placeLine(_ addressName: String?) -> String? {
        guard let raw = addressName, !raw.isEmpty else { return nil }
        let head = String(raw.split(whereSeparator: { $0 == "\u{B7}" || $0 == "\u{30FB}" }).first ?? "")
            .filter { !$0.isWhitespace }
        let pattern = "^(?:[^\u{7701}]{2,8}\u{7701}|[^\u{533A}]{2,8}\u{81EA}\u{6CBB}\u{533A})?([^\u{5E02}]{2,8}?)"
            + "(?:\u{7279}\u{522B}\u{884C}\u{653F}\u{533A}|\u{5E02})"
            + "(.{1,8}?(?:\u{533A}|\u{53BF}|\u{65D7})|.{1,8}?(?:\u{5E02}|\u{57CE}))?"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: head, range: NSRange(head.startIndex..., in: head)),
              let cityRange = Range(match.range(at: 1), in: head) else { return nil }
        let city = String(head[cityRange])
        if let districtRange = Range(match.range(at: 2), in: head) {
            return city + " \u{B7} " + String(head[districtRange])
        }
        return city
    }

    private var publisherRow: some View {
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1))
            : AnyLayout(HStackLayout(spacing: TopicXcxMP.rpx(15)))) {
            if let publisher = topic.publisher {
                HStack(spacing: TopicXcxMP.rpx(15)) {
                    // MP `.hero-by cy-avatar`: xs avatar with a 3rpx white .6 ring.
                    CYAvatarView(url: publisher.avatar.flatMap(URL.init(string:)), name: publisher.name, size: .xs)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: TopicXcxMP.rpx(3)))
                        .accessibilityHidden(true)
                    Text(verbatim: publisher.name)
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                    Text("topicXcx.publisher.posted")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.6))
                        .fixedSize()
                }
            }
            if let review = topic.ownerReviewLabel {
                // MP `hero-type--held`: 25rpx semibold warning text, no chip.
                Text(LocalizedStringKey(TopicXcxHero.reviewKey(review)))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.warning)
                    .accessibilityIdentifier("topic.ownerReviewState")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("topic.publisher")
    }

    @ViewBuilder private func coverPhoto(_ source: String) -> some View {
        if let url = QuestifyCardArtwork.safeURL(source) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 1024,
                placeholder: { fallbackArtwork },
                failure: { fallbackArtwork }
            )
            .accessibilityHidden(true)
        } else {
            fallbackArtwork
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var heroArtwork: some View {
        if RetainedPublicImageReader().enabled,
           let first = covers.first,
           let url = QuestifyCardArtwork.safeURL(first) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 1024,
                placeholder: { fallbackArtwork },
                failure: { fallbackArtwork }
            )
            .accessibilityHidden(true)
        } else {
            fallbackArtwork
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var fallbackArtwork: some View {
        if let art = TemplateShelfArt.topicCover(topic.name) {
            art.resizable().scaledToFill()
        } else if topic.productType == 2 {
            MPAsset.BannerCover.feNight.resizable().scaledToFill()
        } else {
            MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
        }
    }
}

/// Mini-program rpx → pt (screen width / 750; 375 pt board fallback). View code on the main actor only.
fileprivate enum TopicXcxMP {
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
    /// Portrait screen height (812 pt board fallback), for the MP `vh` units.
    static var screenHeight: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let h = scenes.first.map { max($0.screen.bounds.width, $0.screen.bounds.height) } ?? 812
        return h > 0 ? h : 812 } }
}

struct TopicXcxHero: View {
    let topic: TopicDetail
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `TopicDetail.ownerReviewLabel` is the MP's Chinese `ownerStateText`; each value has its own catalog key.
    static func reviewKey(_ label: String) -> String {
        let keys: [String: String] = ["审核中": "topicXcx.review.pending", "未通过": "topicXcx.review.rejected"]
        return keys[label] ?? "topicXcx.review.unlisted"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            // skill-r2 hand-off / verify-r1 3.1 (`169:6954`): no blue type chip; the type is the eyebrow over the title.
            // native r2: categories are one secondary line, not chips.
            if !topic.categoryNames.isEmpty {
                Text(verbatim: topic.categoryNames.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // R7-PC-B1-9 (MP index.wxml:89-91, 101): publisher row (avatar + name + 发布) and the owner-only review chip.
            if topic.publisher != nil || topic.ownerReviewLabel != nil {
                // en-layout r3: at accessibility sizes the review chip ("Under review") moves under the publisher line.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                    : AnyLayout(HStackLayout(spacing: CYSpacing.sm))) {
                    if let publisher = topic.publisher {
                        HStack(spacing: CYSpacing.sm) {
                            CYAvatarView(url: publisher.avatar.flatMap(URL.init(string:)), name: publisher.name, size: .xs)
                                .accessibilityHidden(true)
                            Text(verbatim: publisher.name)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Text("topicXcx.publisher.posted")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                    }
                    if let review = topic.ownerReviewLabel {
                        Label(LocalizedStringKey(TopicXcxHero.reviewKey(review)), systemImage: "hourglass")
                            .font(.subheadline)
                            .foregroundStyle(CYColor.warningText)
                            .accessibilityIdentifier("topic.ownerReviewState")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("topic.publisher")
            }
            if let club = topic.clubName { Label { Text("topicXcx.clubHost \(club)") } icon: { Image(systemName: "person.3").accessibilityHidden(true) }.font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// verify-r1 3.1 / PL-23 (`169:6954`): the stat cells in one row (native r2: no card), value over a caption label.
/// Only known facts appear (a missing duration or distance is left out, never `—` or `0`).
/// G8-journey T (MP `topic-detail-facts.js buildTopicStatBar`, index.wxml `statbar` scroll-x): every cell the MP shows,
/// in a horizontal scroll (no cell is dropped), with no invented 站数 cell. Free exploration has its own cells:
/// 评价 / 有效期 N 天 / 参与商家 N 家 / 路线 不限 · 任意顺序.
struct TopicXcxStatBar: View {
    let cells: [TopicXcxFacts.StatCell]
    /// MP `info.productType`; 2 is free exploration.
    var productType: Int = 1
    /// MP `validDays` (free exploration only); 0 hides the cell.
    var validDays: Int = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Tile: Identifiable {
        let id: String
        let value: Text
        let label: Text
        var unit: Text? = nil
        var numericValue: Double? = nil
        var stars: Int = 0
    }
    private var tiles: [Tile] {
        var out: [Tile] = []
        if productType == 2 {
            // MP topic-detail-facts.js:60-69: free exploration has no route or duration cells.
            for cell in cells {
                if case .rating(let value, let stars) = cell {
                    out.append(Tile(id: "rating", value: Text(verbatim: String(format: "%.1f", value)), label: Text("topicXcx.stat.rating"), numericValue: value, stars: stars))
                }
            }
            if validDays > 0 {
                out.append(Tile(id: "valid", value: Text(verbatim: String(validDays)), label: G8JT.text("g8jt.stat.valid"), unit: G8JT.text("g8jt.stat.validUnit"), numericValue: Double(validDays)))
            }
            for cell in cells {
                if case .merchants(let count) = cell {
                    out.append(Tile(id: "merchants", value: Text(verbatim: String(count)), label: Text("topicXcx.stat.merchants"), unit: Text("topicXcx.stat.merchantsUnit"), numericValue: Double(count)))
                }
            }
            out.append(Tile(id: "route", value: G8JT.text("g8jt.stat.routeAny"), label: G8JT.text("g8jt.stat.route"), unit: G8JT.text("g8jt.stat.routeAnyOrder")))
            return out
        }
        for cell in cells {
            switch cell {
            case .rating(let value, let stars): out.append(Tile(id: "rating", value: Text(verbatim: String(format: "%.1f", value)), label: Text("topicXcx.stat.rating"), numericValue: value, stars: stars))
            case .hours(let text): out.append(Tile(id: "hours", value: Text(verbatim: text), label: Text("topicXcx.stat.hours"), unit: Text("topicXcx.stat.hoursUnit")))
            case .open(let start, let end): out.append(Tile(id: "open", value: Text(verbatim: start + "\u{2013}" + end), label: Text("topicXcx.stat.open")))
            case .mileage(let text): out.append(Tile(id: "mileage", value: Text(verbatim: text), label: Text("topicXcx.stat.mileage"), unit: Text("topicXcx.stat.mileageUnit")))
            case .merchants(let count): out.append(Tile(id: "merchants", value: Text(verbatim: String(count)), label: Text("topicXcx.stat.merchants"), unit: Text("topicXcx.stat.merchantsUnit"), numericValue: Double(count)))
            }
        }
        return out
    }

    /// Whether the row has any cell (MP `wx:if="{{statBar.length}}"`): free exploration always has the 路线 cell.
    static func hasCells(_ cells: [TopicXcxFacts.StatCell], productType: Int) -> Bool {
        productType == 2 || !cells.isEmpty
    }

    private func tileView(_ tile: Tile) -> some View {
        VStack(alignment: .center, spacing: CYDS.Space.x1) {
            tile.label
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
            Group {
                if let numeric = tile.numericValue {
                    tile.value
                        .cyText(.numericTitle)
                        .cyNumericRoll(numeric)
                        .foregroundStyle(CYDS.Tone.text)
                } else {
                    tile.value
                        .cyText(.numericTitle)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            .lineLimit(1)
            if tile.stars > 0 {
                HStack(spacing: 2) {
                    ForEach(0..<tile.stars, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .cyText(.micro)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }
                .accessibilityHidden(true)
            } else if let unit = tile.unit {
                unit
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, CYDS.Space.x3)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        let tiles = tiles
        if !tiles.isEmpty {
            Group {
                if typeSize.isAccessibilitySize {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYSpacing.sm, alignment: .topLeading), count: 2),
                              alignment: .leading, spacing: CYSpacing.md) {
                        ForEach(tiles) { tile in
                            tileView(tile).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                } else {
                    // MP `scroll-view scroll-x class="statbar"`: all cells with vertical hairline dividers.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .center, spacing: 0) {
                            ForEach(Array(tiles.enumerated()), id: \.element.id) { idx, tile in
                                if idx > 0 {
                                    Divider()
                                        .frame(height: 36)
                                        .overlay(CYDS.Tone.hairline)
                                }
                                tileView(tile)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x1)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("topic.statBar")
        }
    }
}

struct TopicXcxDurationText: View {
    let seconds: Int?
    var body: some View {
        // pages/topic/index: a missing duration is an em dash, never "0 h". A literal 0 keeps the zero copy.
        if let seconds, seconds >= 0 { known(seconds) } else { Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil)) }
    }
    @ViewBuilder private func known(_ seconds: Int) -> some View {
        switch TopicXcxFacts.duration(seconds: seconds) {
        case .zero: Text("topicXcx.duration.zero")
        case .underMinute: Text("topicXcx.duration.underMinute")
        case .minutes(let m): Text("topicXcx.duration.minutes \(m)")
        case .hours(let h): Text("topicXcx.duration.hours \(h)")
        case .hoursMinutes(let h, let m): Text("topicXcx.duration.hoursMinutes \(h) \(m)")
        }
    }
}

struct TopicXcxLineup: View {
    @Environment(\.ugcSafetySubjectID) private var safetySubjectID
    @Environment(\.topicLineupClubDestination) private var clubDestination
    let members: [TopicXcxFacts.LineupMember]
    /// R7-PC-B1-10 (MP `lineup-row` tap → club detail / merchant home). Nil context leaves merchant cards static.
    var publicMerchant: PublicMerchantHomeContext? = nil
    /// Optional cover image lookup keyed by `"club"`, `"merchant:<id>"`, or `"name:<name>"`.
    var imagesByKey: [String: String] = [:]
    var isFreeExplore: Bool = false

    @ViewBuilder private func destination(_ member: TopicXcxFacts.LineupMember) -> some View {
        switch member.kind {
        case .club:
            if member.targetID > 0, let clubDestination { clubDestination(member.targetID) }
        case .merchant:
            if let owner = PublicMerchantOwnerID(member.targetID), let publicMerchant {
                PublicMerchantHomeView(target: .ownerMemberID(owner), context: publicMerchant)
            }
        }
    }
    private func opens(_ member: TopicXcxFacts.LineupMember) -> Bool {
        switch member.kind {
        case .club: return member.targetID > 0 && clubDestination != nil
        case .merchant: return PublicMerchantOwnerID(member.targetID) != nil && publicMerchant != nil
        }
    }

    private var lineupReportTarget: UGCSafetyReportTarget {
        .topic(id: max(1, safetySubjectID ?? 1))
    }

    private func imageSource(for member: TopicXcxFacts.LineupMember) -> String? {
        if member.kind == .club {
            return imagesByKey["club"]
        }
        if member.targetID > 0, let hit = imagesByKey["merchant:\(member.targetID)"] {
            return hit
        }
        return imagesByKey["name:\(member.name)"]
    }

    private var fallbackPartnerPhoto: some View {
        (isFreeExplore ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
    }

    /// vf 12-11 (MP `cy-avatar size="88"`): a 44 pt round image.
    @ViewBuilder private func partnerAvatar(_ member: TopicXcxFacts.LineupMember) -> some View {
        let side = TopicXcxMP.rpx(88)
        Color.clear
            .frame(width: side, height: side)
            .overlay {
                if let raw = imageSource(for: member),
                   TopicChapterCards.isDisplayable(raw),
                   let url = QuestifyCardArtwork.safeURL(raw) {
                    PlayerFeedRemoteImage(
                        url: url,
                        maxPixel: 200,
                        placeholder: { fallbackPartnerPhoto },
                        failure: { fallbackPartnerPhoto }
                    )
                } else {
                    fallbackPartnerPhoto
                }
            }
            .clipped()
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    /// vf 12-11 (MP `.topic .lineup-card`): one brand per row — avatar, name 29rpx/600 white, role 23rpx grey,
    /// 23rpx vertical padding and a white .08 hairline under each row.
    private func partnerCard(_ member: TopicXcxFacts.LineupMember) -> some View {
        HStack(alignment: .center, spacing: TopicXcxMP.rpx(23)) {
            partnerAvatar(member)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: member.name)
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(member.kind == .club ? "topicXcx.lineup.club" : "topicXcx.lineup.merchant")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, TopicXcxMP.rpx(23))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: CYDS.Size.hairline)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                UGCBlockedFilterContainer(authorName: member.name) {
                    Group {
                        if opens(member) {
                            NavigationLink { destination(member) } label: { partnerCard(member) }
                                .buttonStyle(CYPressScaleStyle())
                                .accessibilityIdentifier("topic.lineup.\(member.kind == .club ? "club" : "merchant").\(member.targetID)")
                        } else {
                            partnerCard(member)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .contextMenu {
                        UGCReviewSafetyFooter(
                            target: lineupReportTarget,
                            subjectTitle: member.name,
                            authorName: member.name
                        )
                    }
                }
            }
        }
    }
}

/// Source bottom bar. Purchase/sign-up keep their existing flows; nothing here dispatches a write.
/// verify-r1 3.1 / PL-23 (`169:6954`): the sticky bar is the price on the left (with one caption line) and one
/// primary on the right. 查看场次 is a quiet text action under the price; share and favourite live in the navigation bar.
struct TopicXcxActionBar: View {
    @Environment(\.locale) private var locale
    /// en-layout r3: at accessibility sizes the price stacks above the primary button (English CTA + price overflow one row).
    @Environment(\.dynamicTypeSize) private var typeSize
    let topic: TopicDetail
    var openSessions: () -> Void
    var openSelfPlay: () -> Void
    var openPricing: (() -> Void)?
    var openEditor: (() -> Void)? = nil
    /// `via=session`: the bar opens the session picker before self-play.
    var preferSession = false
    /// mp-home r3 (release-readiness 14): false when this build cannot sell the pass; the bar then shows no price and
    /// says 暂未开售 instead of a buy button that only opens the "unavailable" sheet.
    var selfPlayOnSale = true
    var openTickets: (() -> Void)? = nil
    var shareURL: URL? = nil
    var shareTitle: String? = nil
    var isFavorited: Bool? = nil
    var onToggleFavorite: (() -> Void)? = nil
    /// Continuity r1 (6): the host's namespace. Each bar button is the zoom source of the sheet it opens; nil keeps plain buttons.
    var heroNamespace: Namespace.ID? = nil

    /// The cheapest known ticket, for 「¥X 起」 / 免费 on a sign-up topic. Unknown prices are left out.
    private var lowestTicketPrice: Decimal? { topic.tickets.compactMap(\.price).min() }
    private var signUpTitleKey: LocalizedStringKey { signUpBrowseOnly ? "topicXcx.cta.sessions" : "topicXcx.cta.signUp" }
    /// Owner 2026-12-01 (v1 without IAP): payment closed and no ¥0 ticket (an unknown price counts as paid).
    private var signUpBrowseOnly: Bool {
        guard !ReleaseMoneyWriteSwitch.paymentEnabled else { return false }
        guard let lowest = lowestTicketPrice else { return true }
        return lowest > 0
    }

    @ViewBuilder private func priceText(_ amount: Decimal?) -> some View {
        if let amount {
            if amount == 0 { Text("topicXcx.bar.free") }
            else {
                Text(verbatim: LocaleDisplay.money(amount, locale: locale))  // owner decision 9: ¥12.50
                    .cyNumericRoll(NSDecimalNumber(decimal: amount).doubleValue)
            }
        }
    }

    @ViewBuilder private var priceColumn: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch TopicXcxFacts.action(topic, preferSession: preferSession) {
            case .ticketWallet:
                Text("topicXcx.bar.signedUp").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
            case .locked, .closed:
                EmptyView()
            case .selfPlay(let price):
                if selfPlayOnSale { priceText(price).cyText(.numericTitle).foregroundStyle(CYDS.Tone.text) }
                // mp-home r3 (MP topic/index.wxml:339): 查看场次 only when the topic has sessions (activityList).
                if topic.activities?.isEmpty == false {
                Button(action: openSessions) {
                    Text("topicXcx.cta.sessions")
                        .cyText(.meta, weight: .medium)
                        .foregroundStyle(CYDS.Tone.link)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .modifier(TopicBarHeroSource(sheet: .sessions, namespace: heroNamespace, cornerRadius: CYRadius.sm))
                .pageTemplateControl(label: Text("topicXcx.cta.sessions"), traits: .isButton)
                .pageTemplateReadingOrder(2)
                .accessibilityIdentifier("topic.cta.sessions")
                }
            case .signUp:
                if !signUpBrowseOnly, let lowest = lowestTicketPrice {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        priceText(lowest).cyText(.numericTitle)
                        if lowest > 0 { Text("topicXcx.bar.from").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                    }
                    .foregroundStyle(CYDS.Tone.text)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var socialActions: some View {
        if onToggleFavorite != nil || shareURL != nil {
            HStack(spacing: CYDS.Space.x1) {
                if let shareURL {
                    ShareLink(item: shareURL, subject: shareTitle.map { Text(verbatim: $0) }) {
                        Image(systemName: "square.and.arrow.up")
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("topic.share.mp"))
                    .accessibilityIdentifier("topic.bar.share")
                }
                if let onToggleFavorite {
                    Button(action: onToggleFavorite) {
                        Image(systemName: isFavorited == true ? "bookmark.fill" : "bookmark")
                            .cyText(.bodyMedium)
                            .foregroundStyle(isFavorited == true ? CYDS.Tone.text : CYDS.Tone.text2)
                            .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(LocalizedStringKey(isFavorited == true ? "topic.favorite.remove" : "topic.favorite.add")))
                    .accessibilityIdentifier("topic.bar.favorite")
                }
            }
        }
    }

    private var showsMerchantClosedBanner: Bool { topic.merchantClosed && !topic.isSignUp }

    private var hasLeadingContent: Bool {
        switch TopicXcxFacts.action(topic, preferSession: preferSession) {
        case .ticketWallet:
            return true
        case .locked, .closed:
            return false
        case .selfPlay(let price):
            return (selfPlayOnSale && price != nil) || topic.activities?.isEmpty == false
        case .signUp:
            return !signUpBrowseOnly && lowestTicketPrice != nil
        }
    }

    private var hasSocialOrLeading: Bool {
        hasLeadingContent || shareURL != nil || onToggleFavorite != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider().overlay(CYDS.Tone.hairline)
            barContent
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .frame(maxWidth: .infinity)
        }
        .background(CYDS.Tone.bg)
    }

    private var barContent: some View {
            VStack(spacing: CYDS.Space.x2) {
                if showsMerchantClosedBanner {
                    Text("topicXcx.merchantClosed")
                        .cyText(.meta, weight: .medium)
                        .foregroundStyle(CYDS.Tone.danger)
                }
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x3))) {
                    socialActions
                    if hasLeadingContent {
                        priceColumn
                    }
                    if hasSocialOrLeading && !typeSize.isAccessibilitySize {
                        Spacer(minLength: CYDS.Space.x2)
                    }
                    switch TopicXcxFacts.action(topic, preferSession: preferSession) {
                    case .ticketWallet:
                        if let openTickets {
                            Button(action: openTickets) {
                                Label("topicXcx.bar.toTickets", systemImage: "ticket").frame(minWidth: 132)
                            }
                            .buttonStyle(.cy(.primary, fullWidth: false))
                            .modifier(TopicBarHeroSource(sheet: .tickets, namespace: heroNamespace))
                            // R7-PC-B1-23 (r1 PC-B-1-17): the spoken label is the visible 去票夹.
                            .accessibilityIdentifier("topic.cta.tickets")
                        } else {
                            Label("topicXcx.cta.ticketWallet", systemImage: "ticket").foregroundStyle(CYDS.Tone.text2)
                        }
                    case .locked(let lifecycle):
                        switch TopicXcxFacts.ownerSaleRoute(topic) {
                        case .pricing where openPricing != nil:
                            Button(action: { openPricing?() }) { Text("topicXcx.cta.confirmPrice").frame(maxWidth: .infinity) }.buttonStyle(.cy(.primary))
                                .modifier(TopicBarHeroSource(sheet: .pricing, namespace: heroNamespace))
                                .pageTemplateControl(label: Text("topicXcx.cta.confirmPrice"), traits: .isButton)
                                .accessibilityIdentifier("topic.cta.pricing")
                        case .editor where openEditor != nil:
                            // R7-PC-B1-19 (MP index.js:1177-1182): 去设置票价 opens the editor for a free-explore owner.
                            Button(action: { openEditor?() }) { Text("topicXcx.cta.editPrice").frame(maxWidth: .infinity) }.buttonStyle(.cy(.primary))
                                .pageTemplateControl(label: Text("topicXcx.cta.editPrice"), traits: .isButton)
                                .accessibilityIdentifier("topic.cta.editor")
                        default:
                            Text(LocalizedStringKey("topicXcx.cta.locked." + String(lifecycle))).frame(maxWidth: .infinity).foregroundStyle(CYDS.Tone.text2)
                        }
                    case .closed:
                        // PC-B-1-3: after the sale deadline the bar only states 已截止 (MP is-off pill); no buy entry.
                        Text("topicXcx.cta.closed").frame(maxWidth: .infinity).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("topic.cta.closed")
                    case .selfPlay:
                        if selfPlayOnSale {
                        Button(action: openSelfPlay) {
                            Text("topicXcx.cta.selfPlayNoPrice")
                                .frame(maxWidth: hasSocialOrLeading ? nil : .infinity)
                                .frame(minWidth: hasSocialOrLeading ? 132 : nil)
                        }.buttonStyle(.cy(.primary, fullWidth: !hasSocialOrLeading)).disabled(!topic.canOfferPurchase)
                            .modifier(TopicBarHeroSource(sheet: .selfPlay, namespace: heroNamespace))
                            .accessibilityAddTraits(.isButton)
                            .pageTemplateReadingOrder(1)
                            .accessibilityIdentifier("topic.cta.selfPlay")
                        } else {
                            Text("topicXcx.cta.selfPlayNotOnSale").frame(maxWidth: .infinity).foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("topic.cta.selfPlayNotOnSale")
                        }
                    case .signUp:
                        // Owner 2026-12-01 (v1 without IAP): a priced topic with payment closed is browsed (查看场次), not bought.
                        Button(action: openSessions) {
                            Text(signUpTitleKey)
                                .frame(maxWidth: hasSocialOrLeading ? nil : .infinity)
                                .frame(minWidth: hasSocialOrLeading ? 132 : nil)
                        }
                        .buttonStyle(.cy(.primary, fullWidth: !hasSocialOrLeading))
                            .modifier(TopicBarHeroSource(sheet: .sessions, namespace: heroNamespace))
                            .pageTemplateControl(label: Text(signUpTitleKey), traits: .isButton)
                            .disabled(topic.merchantClosed && !signUpBrowseOnly)
                            .accessibilityIdentifier("topic.cta.signUp")
                    }
                }
                .accessibilityIdentifier("topic.actionBar")
            }
    }
}

/// The sheets the topic bottom bar opens. Each is the zoom id that pairs a bar button with its sheet (continuity r1 item 6).
/// 立即报名 and 查看场次 both open the session sheet but never show together (sign-up vs self-play states), so one id is unique.
enum TopicBarSheet: Hashable { case sessions, selfPlay, tickets, pricing }

/// R10-PC-B-N6: the custom zoom source (and its `CYRadius` clip) is gone; the system sheet presentation is the only motion.
/// Kept as a pass-through so the bar's call sites stay unchanged.
private struct TopicBarHeroSource: ViewModifier {
    let sheet: TopicBarSheet
    let namespace: Namespace.ID?
    var cornerRadius: CGFloat = CYRadius.md
    func body(content: Content) -> some View { content }
}

/// R10-PC-B-N6: pass-through partner of `TopicBarHeroSource` (no source, so no zoom destination either).
struct TopicBarHeroDestination: ViewModifier {
    let sheet: TopicBarSheet
    let origin: TopicBarSheet?
    let namespace: Namespace.ID
    func body(content: Content) -> some View { content }
}

/// native r2: decorative recede removed; the system sheet presentation is the only motion. Kept as a pass-through so
/// hosts keep their call sites.
struct TopicBarRecede: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
    }
}

/// Share and favourite for the topic, as glass circles in the navigation bar (`169:6954` top-trailing).
struct TopicXcxToolbarActions: View {
    var shareURL: URL?
    var shareTitle: String?
    var isFavorited: Bool? = nil
    var onToggleFavorite: (() -> Void)? = nil
    /// R7-PC-B1-22 (MP index.wxml:545 `cy-share-card`): the share card beside the system share; nil hides it.
    var posterCover: String? = nil
    var posterSubtitle: String? = nil
    @Environment(\.locale) private var locale
    @State private var showsPoster = false
    var body: some View {
        HStack(spacing: 0) {
            if shareURL != nil, shareTitle != nil {
                Button { showsPoster = true } label: {
                    Image(systemName: "photo.on.rectangle")
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                }
                .accessibilityLabel(Text("topicShare.poster"))
                .accessibilityIdentifier("topic.cta.poster")
            }
            if let onToggleFavorite {
                Button(action: onToggleFavorite) {
                    // Round 4 image parity: MP hero-fav `icon_bm_on.svg` / `icon_bm.svg` (topic/index.wxml:97).
                    (isFavorited == true ? MPAsset.FeatureIcon.iconBmOn : MPAsset.FeatureIcon.iconBm)
                        .resizable().scaledToFit()
                        .accessibilityHidden(true)
                        .frame(width: 22, height: 22)
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                }
                .accessibilityLabel(Text(LocalizedStringKey(isFavorited == true ? "topic.favorite.remove" : "topic.favorite.add"))) // MP aria 取消收藏 / 收藏主题
                .accessibilityIdentifier("topic.cta.favorite")
            }
            if shareURL != nil, shareTitle != nil {
                Button { showsPoster = true } label: {
                    Image(systemName: "square.and.arrow.up")
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                }
                .accessibilityLabel(Text("topic.share.mp")) // MP topic/index.wxml:113 aria 分享主题
                .accessibilityIdentifier("topic.cta.share")
            }
        }
        .cySheet(isPresented: $showsPoster) {
            if let shareURL, let shareTitle {
                PlayerShareCardSheet(
                    content: TopicShareImageCard.content(title: shareTitle, subtitle: posterSubtitle, url: shareURL, locale: locale),
                    coverHTTPS: posterCover,
                    titleKey: "topicShare.poster",
                    saveKey: "playerShare.session.save",
                    backKey: "action.done",
                    showsCopy: true
                )
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
            }
        }
    }
}

private struct TopicPricingDestinationKey: EnvironmentKey { static let defaultValue: ((Int) -> AnyView)? = nil }
private struct TopicPricingScopeKey: EnvironmentKey { static let defaultValue: String? = nil }
private struct TopicEditorDestinationKey: EnvironmentKey { static let defaultValue: ((Int, String?) -> AnyView)? = nil }
extension EnvironmentValues {
    /// Owner-only final-price page (source `pages/topic/pricing`); nil hides the entry.
    var topicPricingDestination: ((Int) -> AnyView)? {
        get { self[TopicPricingDestinationKey.self] }
        set { self[TopicPricingDestinationKey.self] = newValue }
    }
    /// R7-PC-B4-6 (MP topic index.js:1178 `&scope=MERCHANT`): the owner sale route's scope for the pricing page.
    var topicPricingScope: String? {
        get { self[TopicPricingScopeKey.self] }
        set { self[TopicPricingScopeKey.self] = newValue }
    }
    /// Owner lifecycle-2 free explore opens `pages/publish/fabu/index`. Nil hides the entry. This does not grant pricing.
    var topicEditorDestination: ((Int, String?) -> AnyView)? {
        get { self[TopicEditorDestinationKey.self] }
        set { self[TopicEditorDestinationKey.self] = newValue }
    }
}

/// Source tab "路线": every stop in order with its walking estimate.
struct TopicXcxRouteSection: View {
    @Environment(\.locale) private var locale
    /// a11y-dt r3: stop addresses wrap to 3 lines at AX sizes instead of truncating after a few glyphs.
    @Environment(\.dynamicTypeSize) private var addressTypeSize
    /// Stop photo grows with the text beside it (capped so the stop name keeps the row width at AX sizes).
    @ScaledMetric(relativeTo: .body) private var stopImageSide: CGFloat = 56
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.openURL) private var openURL
    /// R7-PC-B1-6: MP `_loadProgress` reads the buyer's own `/api/play/nodes` total/doneCount (bought only; otherwise 0, no fake
    /// progress) (pages/topic/index/index.js:765-780).
    @Environment(\.topicRouteGapService) private var makeGapService
    @State private var routeProgress: (done: Int, total: Int) = (0, 0)
    /// R7-PC-B1-6: MP index.js:665-669 free-explore merchant cards from `/api/free-explore/bundle/catalog` (productType 2 only).
    @State private var merchantCards: [TopicFreeExploreMerchantCard] = []
    let topic: TopicDetail
    /// R7-PC-B1-6: opens the tapped merchant card's public home (MP index.js:850-853 `onMerchantOpen` → lineup merchant).
    @Environment(\.topicLineupMerchantDestination) private var merchantDestination
    @State private var openedMerchantMemberID: Int?
    /// R7-PC-B1-6: MP `_applyMotionData` (pages/topic/index/index.js:489) builds the cards from the chapters (no sign-in), then
    /// `mergeExploreCatalog` overlays the catalog perk line (topic-motion.js:246-261) when the signed-in read is there.
    private func loadMerchantCards() async {
        guard topic.productType == 2 else { merchantCards = []; return }
        let base = TopicFreeExploreMerchantCard.cards(fromChapters: topic.chapters)
        merchantCards = base
        guard let service = makeGapService?() else { return }
        let catalog = await service.fetchFreeExploreCatalog(topicID: topic.id).data
        guard !Task.isCancelled else { return }
        merchantCards = base.isEmpty ? TopicFreeExploreMerchantCard.cards(fromCatalog: catalog)
                                     : TopicFreeExploreMerchantCard.overlay(base, catalog: catalog)
    }
    private var selectMerchant: ((TopicFreeExploreMerchantCard) -> Void)? {
        guard merchantDestination != nil else { return nil }
        return { card in if card.memberID > 0 { openedMerchantMemberID = card.memberID } }
    }
    private func loadRouteProgress() async {
        let fallback = TopicRouteProgress.fallback(topic)
        guard topic.isSignUp, let service = makeGapService?() else { routeProgress = fallback; return }
        let data = await service.fetchTopicRouteNodes(topicID: topic.id).data
        guard !Task.isCancelled else { return }
        routeProgress = TopicRouteProgress.bought(data) ?? fallback
    }
    private var routeNoteText: String {
        let separator = appLocalized("i18nR3.clauseSeparator", locale: locale)
        let end = appLocalized("i18nR3.sentenceEnd", locale: locale)
        if topic.productType == 2 {
            let shops = topic.merchantCount ?? 0
            return shops > 0 ? appLocalized("topicXcx.routeNote.freeShops \(shops)", locale: locale)
                             : appLocalized("topicXcx.routeNote.free", locale: locale)
        }
        var parts = [appLocalized("topicXcx.routeNote.inOrder", locale: locale)]
        let stops = topic.chapters.reduce(0) { $0 + $1.nodes.count }
        if stops > 0 { parts.append(appLocalized("topicXcx.routeNote.stops \(stops)", locale: locale)) }
        if let km = topic.totalMileage, km > 0 {
            let value = km.formatted(.number.precision(.fractionLength(0...1)))
            let walk = LocaleDisplay.distanceArgument(meters: km * 1000, zhText: appLocalized("playx.finishRoute.km \(value)", locale: locale), locale: locale)
            parts.append(appLocalized("topicXcx.routeNote.walkDistance \(walk)", locale: locale))
        }
        let gifts = TopicXcxFacts.giftStopCount(topic)
        if gifts > 0 { parts.append(appLocalized("topicXcx.routeNote.gifts \(gifts)", locale: locale)) }
        return parts.joined(separator: separator) + end
    }
    /// MP topic/index.wxml:434: the first merchant's name when it has one, else the stop name.
    static func stopTitle(_ node: TopicNode) -> String {
        let merchantName: String = node.merchants.first?.name ?? ""
        return merchantName.isEmpty ? node.name : merchantName
    }
    /// Flow gap PC-B-1-5 (MP index.wxml route `<map>`): every stop with a usable coordinate, numbered in route order.
    static func mapPins(_ topic: TopicDetail) -> [TopicRouteNodePin] {
        var pins: [TopicRouteNodePin] = []
        var sequence = 0
        for chapter in topic.chapters {
            for node in chapter.nodes {
                sequence += 1
                guard let lat = node.latitude, let lng = node.longitude, (-90...90).contains(lat), (-180...180).contains(lng),
                      lat != 0 || lng != 0 else { continue }
                pins.append(TopicRouteNodePin(id: "\(chapter.id)-\(node.id)-\(sequence)", sequence: sequence, name: node.name,
                                              latitude: lat, longitude: lng, address: node.address))
            }
        }
        return pins
    }
    var body: some View {
        CYGroupedSectionCard(topic.productType == 2 ? "topicXcx.tab.places" : "topicXcx.tab.route") {
            // Route map. Progress is the buyer's /api/play/nodes read, or 0 of the known stop count.
            let pins = Self.mapPins(topic)
            if !pins.isEmpty || !merchantCards.isEmpty {
                TopicRouteMapAndTeamsSection(pins: pins, completedCount: routeProgress.done, totalCount: routeProgress.total, isFreeExplore: topic.productType == 2,
                                             merchantCards: merchantCards,
                                             onSelectPin: { pin in
                                                 let node = topic.chapters.flatMap(\.nodes).first { $0.name == pin.name && $0.latitude == pin.latitude && $0.longitude == pin.longitude }
                                                 if let node, let url = TopicStopMapsLink.url(for: node) { openURL(url) }
                                             },
                                             onSelectMerchant: selectMerchant)
                    .navigationDestination(item: $openedMerchantMemberID) { memberID in
                        if let merchantDestination { merchantDestination(memberID) }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("topic.route.map")
                    .task(id: TopicRouteProgressKey(topicID: topic.id, bought: topic.isSignUp)) { await loadRouteProgress() }
            }
            // Source `route-note`: 固定路线 for city orienteering, 没有固定路线 for free explore.
            Text(topic.productType == 2 ? "u9cde.topic.routeNote.free" : "u9cde.topic.routeNote.fixed")
                .cyText(.bodyCompact, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("topic.route.note")
                .task(id: topic.id) { await loadMerchantCards() }
            // R7-PC-B1-18, MP pages/topic/utils/topic-motion.js routeNote: the gift count is in the sentence.
            Text(verbatim: routeNoteText)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("topic.route.noteText")
            if topic.chapters.allSatisfy({ $0.nodes.isEmpty }) {
                // mp-home r3 (MP index.wxml:405 `cy-empty` 路线配置中 + cta 浏览其他主题): the shared empty pattern, not a bare line.
                ContentUnavailableView {
                    Label { Text("u9cde.topic.routeConfiguring") } icon: { Image(systemName: "map") }
                        .accessibilityIdentifier("topic.route.empty")
                } actions: { CYStateActions {
                    // R7-PC-B1-17 (MP index.wxml:358, js:1120 `goTopicList` → pages/template/index, the 发布/模板 tab).
                    if rootTabSwitch.isAvailable {
                        Button { rootTabSwitch(.publish) } label: {
                            Text("topicXcx.route.browseOthers")
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("topic.route.browseOthers")
                    }
                } }
            }
            ForEach(Array(topic.chapters.enumerated()), id: \.offset) { _, chapter in
                if !chapter.nodes.isEmpty {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: chapter.title)
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        TopicChapterMetaStrip(chapter: chapter)
                    }
                    .padding(.top, CYDS.Space.x2)
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(TopicChapterItinerary(chapter: chapter).stops) { stop in
                        if stop.id > 0, stop.estimatedWalkingMinutes != nil || stop.straightLineMeters != nil {
                            walkingConnector(stop)
                        }
                        routeStopCard(stop)
                    }
                }
            }
        }
    }

    private func walkingConnector(_ stop: TopicChapterItinerary.Stop) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "figure.walk")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            if let mins = stop.estimatedWalkingMinutes {
                Text(verbatim: PlayCloseCopy.text("约 \(mins) 分钟步行", "~\(mins) min walk", locale))
                    .cyText(.caption, weight: .medium)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if let meters = stop.straightLineMeters {
                let dist = LocaleDisplay.isChinese(locale)
                    ? TopicChapterItinerary.distanceText(meters: meters, chinese: true)
                    : (LocaleDisplay.distance(meters: meters, locale: locale) ?? "")
                if !dist.isEmpty {
                    Text(verbatim: "· \(dist)")
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
        }
        .padding(.leading, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x1)
        .accessibilityElement(children: .combine)
    }

    private func routeStopCard(_ stop: TopicChapterItinerary.Stop) -> some View {
        let node = stop.node
        let imageCount = node.merchants.isEmpty ? node.images.count : 0
        let mapURL = TopicStopMapsLink.url(for: node)
        return HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Text(verbatim: "\(stop.id + 1)")
                .cyText(.caption, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.bg)
                .frame(width: 24, height: 24)
                .background(CYDS.Tone.text, in: Circle())
                .padding(.top, CYDS.Space.x1)

            ZStack(alignment: .bottomTrailing) {
                Color.clear
                    .frame(width: 64, height: 64)
                    .overlay { stopCoverImage(for: node) }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                if imageCount > 1 {
                    Text("contentGaps.stop.photos \(imageCount)")
                        .cyText(.micro, weight: .semibold)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x1)
                        .padding(.vertical, 2)
                        .background(CYDS.Tone.bg.opacity(0.72), in: Capsule())
                        .padding(CYDS.Space.x1)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let hours = node.businessTime?.trimmingCharacters(in: .whitespacesAndNewlines), !hours.isEmpty, hours != "null" {
                    Text(verbatim: hours)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
                Text(verbatim: Self.stopTitle(node))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let address = node.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty, address != "null" {
                    HStack(alignment: .top, spacing: CYDS.Space.x1) {
                        Image(systemName: "mappin")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                        Text(verbatim: address)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(addressTypeSize.isAccessibilitySize ? 3 : 2)
                            .multilineTextAlignment(.leading)
                    }
                }
                if let gift = node.shopGift {
                    Label {
                        Text(verbatim: appLocalized("topicXcx.stop.gift \(gift)", locale: locale))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    } icon: {
                        Image(systemName: "gift")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .accessibilityIdentifier("topic.route.stop.\(stop.id).gift")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let mapURL {
                Link(destination: mapURL) {
                    Image(systemName: "map.fill")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.link)
                        .frame(width: 36, height: 36)
                        .background(CYDS.Tone.card, in: Circle())
                }
                .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                .accessibilityIdentifier("topic.route.stop.\(stop.id).map")
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    @ViewBuilder
    private func stopCoverImage(for node: TopicNode) -> some View {
        let candidates: [String?] = [
            node.merchants.first?.imageURL,
            node.merchants.first?.coverImage,
            node.images.first,
            node.template?.imageURL,
            topic.imageURL
        ]
        if let raw = candidates.compactMap({ $0 }).first(where: { !$0.isEmpty && TopicChapterCards.isDisplayable($0) }),
           let url = QuestifyCardArtwork.safeURL(raw) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 240,
                placeholder: { stopFallbackCover },
                failure: { stopFallbackCover }
            )
            .accessibilityHidden(true)
        } else {
            stopFallbackCover
                .accessibilityHidden(true)
        }
    }

    private var stopFallbackCover: some View {
        (topic.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
    }
}

/// MP 3-icon chapter meta strip (`clock` duration, `mappin` stops, `play` game count).
/// Shared by Tab 1 (故事) and Tab 2 (路线).
struct TopicChapterMetaStrip: View {
    let chapter: TopicChapter
    @Environment(\.locale) private var locale

    private var hasDuration: Bool {
        (chapter.totalTimeSeconds ?? 0) > 0 || TopicChapterCards.minutes(chapter) != nil
    }
    private var stopCount: Int { chapter.nodes.count }
    private var gameCount: Int { chapter.templateCount ?? 0 }

    var body: some View {
        if hasDuration || stopCount > 0 || gameCount > 0 {
            HStack(spacing: CYDS.Space.x3) {
                if let seconds = chapter.totalTimeSeconds, seconds > 0 {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "clock")
                            .cyText(.caption)
                            .accessibilityHidden(true)
                        TopicXcxDurationText(seconds: seconds)
                            .cyText(.caption)
                            .monospacedDigit()
                    }
                } else if let minutes = TopicChapterCards.minutes(chapter) {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "clock")
                            .cyText(.caption)
                            .accessibilityHidden(true)
                        Text("topic.chapterCard.minutes \(minutes)")
                            .cyText(.caption)
                            .monospacedDigit()
                    }
                }
                if stopCount > 0 {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "mappin")
                            .cyText(.caption)
                            .accessibilityHidden(true)
                        Text("topicXcx.routeNote.stops \(stopCount)")
                            .cyText(.caption)
                            .monospacedDigit()
                    }
                }
                if gameCount > 0 {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "play.fill")
                            .cyText(.micro)
                            .accessibilityHidden(true)
                        Text("topic.chapterCard.games \(gameCount)")
                            .cyText(.caption)
                            .monospacedDigit()
                    }
                }
            }
            .foregroundStyle(CYDS.Tone.text2)
            .lineLimit(1)
        }
    }
}

/// Source session chip: `周X M.D HH:mm` (time omitted at 00:00).
struct TopicXcxSessionChip: View {
    let startDate: String?
    @Environment(\.locale) private var locale
    var body: some View {
        if let chip = TopicXcxFacts.sessionChip(startDate) {
            HStack(spacing: 4) {
                if let english = englishText(chip) {
                    Text(verbatim: english)
                } else {
                    Text(LocalizedStringKey("topicXcx.weekday." + String(chip.weekday)))
                    Text(verbatim: chip.monthDay)
                    if let time = chip.time { Text(verbatim: time) }
                }
            }.font(.subheadline.weight(.semibold)).monospacedDigit().accessibilityElement(children: .combine).accessibilityIdentifier("topic.sessionChip")
        }
    }

    /// English: `Sat, Dec 6 · 2:00 PM` (the MP `周X M.D HH:mm` reads as a decimal in English). Chinese keeps the MP text.
    private func englishText(_ chip: TopicXcxFacts.SessionChip) -> String? {
        guard !LocaleDisplay.isChinese(locale), let raw = startDate,
              let date = SquareXcxTime.date(raw.count == 10 ? raw + " 00:00:00" : raw),
              let zone = TimeZone(secondsFromGMT: 8 * 3600) else { return nil }
        var day = Date.FormatStyle(date: .omitted, time: .omitted).weekday(.abbreviated).month(.abbreviated).day()
        day.locale = locale
        day.timeZone = zone
        guard chip.time != nil else { return date.formatted(day) }
        var time = Date.FormatStyle(date: .omitted, time: .shortened)
        time.locale = locale
        time.timeZone = zone
        return date.formatted(day) + " · " + date.formatted(time)
    }
}

/// Source node card foot: `{商家}（{节点}）` plus `等 N 家`.
struct TopicXcxNodeFootView: View {
    let node: TopicNode
    var body: some View {
        let foot = TopicXcxFacts.nodeFoot(node)
        if let merchant = foot.merchant {
            HStack(spacing: 4) {
                Text("topicXcx.nodeFoot \(merchant) \(foot.node)").font(.subheadline)
                if foot.merchantCount > 1 { Text("topicXcx.moreMerchants \(foot.merchantCount)").font(.footnote).foregroundStyle(.secondary) }
            }.accessibilityIdentifier("topic.nodeFoot")
        }
    }
}

/// 「出发前」 (MP `index.wxml` `topic-includes`, `pages/topic/utils/depart-notes.js`, 2026-11-21; port plan r1 C13):
/// one short line per fact the route already has. Nothing shows when nothing is known.
struct TopicDepartSection: View {
    @Environment(\.locale) private var locale
    let items: [TopicDepartNotes.Item]

    var body: some View {
        if !items.isEmpty {
            // vf 12-11 (MP `.topic-includes`): no card — a 24rpx/600 title over 「·」 lines (24rpx, body grey, 12rpx apart).
            VStack(alignment: .leading, spacing: TopicXcxMP.rpx(12)) {
                Text("topic.depart")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, TopicXcxMP.rpx(4))
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: TopicXcxMP.rpx(16)) {
                        Text(verbatim: "\u{B7}")
                            .accessibilityHidden(true)
                        row(item)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.leading, TopicXcxMP.rpx(16))
                    .accessibilityIdentifier("topic.depart.\(index)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, TopicXcxMP.rpx(24))
            .padding(.horizontal, TopicXcxMP.rpx(31))
        }
    }

    @ViewBuilder private func row(_ item: TopicDepartNotes.Item) -> some View {
        switch item {
        case .price(let name, let amount, let from, let sharedBy):
            // REV-B B-02: the one money switch (`MoneyDisplay`), not a locale currency formatter.
            let price = LocaleDisplay.money(amount, locale: locale)
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                if let name { Text(verbatim: name) } else { Text("topic.depart.selfPlay") }
                Spacer(minLength: CYDS.Space.x2)
                VStack(alignment: .trailing, spacing: CYDS.Space.x1) {
                    Group {
                        if from { Text("topic.depart.priceFrom \(price)") } else { Text(verbatim: price) }
                    }
                    .monospacedDigit()
                    if let sharedBy {
                        Text("topic.depart.sharedBy \(sharedBy)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        case .includes(let parts):
            Text("topic.depart.includes \(includesText(parts))")
        case .pauseResume:
            Text("topic.depart.pauseResume")
        case .badge(let name):
            if let name { Text("topic.depart.badge \(name)") } else { Text("topic.depart.badgeUnnamed") }
        case .coupon:
            Text("topic.depart.coupon")
        case .note(let line):
            Text(verbatim: line)
        }
    }

    /// 含 N 个章节、N 个站点、N 个玩法、语音导览: the same include copy as the rest of the page, joined like the MP.
    private func includesText(_ parts: [TopicXcxFacts.Include]) -> String {
        let texts: [String] = parts.compactMap { part in
            switch part {
            case .chapters(let n): return appLocalized("topicXcx.include.chapters \(n)", locale: locale)
            // REV-B B-06 (MP depart-notes.js:73): 出发前 says 「N 个章节」 (story + endings, no breakdown) and 「N 个节点」.
            case .chapterBreakdown(let story, let endings):
                return appLocalized("topicXcx.include.chapters \(story + endings)", locale: locale)
            case .stops(let n): return appLocalized("topic.depart.stops \(n)", locale: locale)
            case .plays(let n): return appLocalized("topicXcx.include.plays \(n)", locale: locale)
            case .audioMinutes(let n): return appLocalized("topicXcx.include.audioMinutes \(n)", locale: locale)
            case .audio: return appLocalized("topicXcx.include.audio", locale: locale)
            case .medal, .coupon: return nil
            }
        }
        return texts.joined(separator: appLocalized("topic.depart.separator", locale: locale))
    }
}

private struct TopicLineupClubDestinationKey: EnvironmentKey { static let defaultValue: ((Int) -> AnyView)? = nil }
extension EnvironmentValues {
    /// Club detail for a topic lineup card (club id). Nil leaves club cards static.
    var topicLineupClubDestination: ((Int) -> AnyView)? {
        get { self[TopicLineupClubDestinationKey.self] }
        set { self[TopicLineupClubDestinationKey.self] = newValue }
    }
}

/// Apple Maps link for a topic stop: coordinate when present, else the address text.
enum TopicStopMapsLink {
    static func url(for node: TopicNode) -> URL? {
        if let lat = node.latitude, let lng = node.longitude, (-90...90).contains(lat), (-180...180).contains(lng), lat != 0 || lng != 0 {
            var components = URLComponents(string: "https://maps.apple.com/")
            components?.queryItems = [URLQueryItem(name: "ll", value: "\(lat),\(lng)"), URLQueryItem(name: "q", value: node.name)]
            return components?.url
        }
        return HomeFeedMapsLink.url(for: node.address)
    }
}

private struct TopicLineupMerchantDestinationKey: EnvironmentKey { static let defaultValue: ((Int) -> AnyView)? = nil }
extension EnvironmentValues {
    /// Public merchant home for a partner owner member id. Nil hides 查看 on merchant partner pages.
    var topicLineupMerchantDestination: ((Int) -> AnyView)? {
        get { self[TopicLineupMerchantDestinationKey.self] }
        set { self[TopicLineupMerchantDestinationKey.self] = newValue }
    }
}

private struct TopicRouteProgressKey: Hashable { let topicID: Int; let bought: Bool }

/// MP `pages/topic/index/index.js` `_loadProgress` and `topic-motion.js` `progressFallback`.
/// Bought + `/api/play/nodes` `total > 0` uses that total and `doneCount`. Otherwise done is 0 and the
/// total is the chapter node count, or `locationCount` when that is larger. An unknown total is never full.
enum TopicRouteProgress {
    static func fallback(_ topic: TopicDetail) -> (done: Int, total: Int) {
        let nodes = topic.chapters.reduce(0) { $0 + $1.nodes.count }
        return (0, max(nodes, topic.locationCount ?? 0))
    }

    static func bought(_ data: PlayWireValue?) -> (done: Int, total: Int)? {
        guard let data, let total = data["total"].tolerantInteger, total > 0 else { return nil }
        return (min(total, max(0, data["doneCount"].tolerantInteger ?? 0)), total)
    }
}

private struct TopicSessionActivityDetailKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) async throws -> ActivityDetailAccess)? = nil
}
extension EnvironmentValues {
    /// Session picker reads `POST /api/activity/info` for the club gate. Nil keeps the topic's own tickets.
    var topicSessionActivityDetail: (@MainActor (Int) async throws -> ActivityDetailAccess)? {
        get { self[TopicSessionActivityDetailKey.self] }
        set { self[TopicSessionActivityDetailKey.self] = newValue }
    }
}

private struct TopicRouteGapServiceKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> PlayerContentGapService?)? = nil
}
extension EnvironmentValues {
    /// R7-PC-B1-6: signed-in player-content gap reads for the topic route (play nodes progress).
    var topicRouteGapService: (@MainActor () -> PlayerContentGapService?)? {
        get { self[TopicRouteGapServiceKey.self] }
        set { self[TopicRouteGapServiceKey.self] = newValue }
    }
}

extension AppSession {
    func makeTopicRouteGapService() -> PlayerContentGapService? {
        guard (account?.id ?? 0) > 0, let token, let api = regionalConfiguration?.apiConfiguration else { return nil }
        return PlayerContentGapService(baseURL: api.baseURL, token: { token }, transport: runtimeHTTPTransport)
    }
}

/// MP `cy-merchant-cards` (pages/topic/components/cy/merchant-cards): horizontal cards, not a shop count.
struct TopicMerchantCardsBlock: View {
    let cards: [TopicFreeExploreMerchantCard]
    var owned = false
    /// Details uses 参与商家 · N 家. The route tab's heading is 参与商家.
    var counted = true
    var onSelect: ((TopicFreeExploreMerchantCard) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: TopicXcxMP.rpx(23)) {
            Group {
                if counted {
                    Text("topic.merchant.count \(cards.count)")
                        .accessibilityIdentifier("topic.detail.merchants")
                } else {
                    Text("topicRoute.merchants.title")
                        .accessibilityIdentifier("topic.route.merchants")
                }
            }
                // vf 12-11 (MP `.topic .det-type`): 33rpx/600 light grey section heading, 31rpx page gutter.
                .cyText(.cardTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text.opacity(0.87))
                .padding(.horizontal, TopicXcxMP.rpx(31))
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    ForEach(cards) { card in
                        TopicMerchantCardFace(card: card, owned: owned, onSelect: onSelect)
                    }
                }
                .padding(.horizontal, TopicXcxMP.rpx(31))
            }
        }
        .accessibilityIdentifier("topic.merchants")
    }
}

private struct TopicMerchantCardFace: View {
    let card: TopicFreeExploreMerchantCard
    let owned: Bool
    var onSelect: ((TopicFreeExploreMerchantCard) -> Void)? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let cover = card.coverURL, !cover.isEmpty {
                CYCachedAsyncImage(cover, role: .cover)
                    .frame(height: 112)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)
            }
            if let gift = card.gift, !gift.isEmpty {
                Text("topic.merchant.gift \(gift)")
                    .cyText(.micro, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
            }
            Text(verbatim: card.merchantName)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(2)
            if let perk = card.perkTitle, !perk.isEmpty {
                Text(verbatim: perk)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(3)
            }
            if let blurb = card.blurb, !blurb.isEmpty, blurb != card.perkTitle {
                Text(verbatim: blurb)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(2)
            }
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                if let place = card.address, !place.isEmpty {
                    Text(verbatim: place)
                        .cyText(.micro)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if onSelect != nil, card.memberID > 0 {
                    Button {
                        onSelect?(card)
                    } label: {
                        Text(owned ? "topic.merchant.redeem" : "topic.merchant.look")
                    }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("topic.merchant.open.\(card.id)")
                }
            }
        }
        .padding(CYDS.Space.x3)
        .frame(width: 240, alignment: .leading)
        .background(CYDS.Tone.card, in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("topic.merchant.card.\(card.id)")
    }
}

/// MP topic/index.wxml:375 故事 tab with no chapters: `cy-empty` 路线配置中 + cta 浏览其他主题 (`goTopicList` → the
/// 发布/模板 tab), the same empty view as the 路线 tab (`topic.route.empty`).
struct TopicXcxStoryEmpty: View {
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    var body: some View {
        ContentUnavailableView {
            Label { Text("u9cde.topic.routeConfiguring") } icon: { Image(systemName: "book.closed") }
        } actions: { CYStateActions {
            if rootTabSwitch.isAvailable {
                Button { rootTabSwitch(.publish) } label: {
                    Text("topicXcx.route.browseOthers")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("topic.story.browseOthers")
            }
        } }
        .accessibilityIdentifier("topic.story.empty")
    }
}

/// Design System v2 — Compact `···` menu in `.topBarTrailing` grouping Share, Poster, Favorite, and Report/Support.
@MainActor
struct TopicXcxMoreMenu: View {
    @Environment(\.ugcSafetyContext) private var safety
    @Environment(\.locale) private var locale
    let topic: TopicDetail
    var shareURL: URL?
    var isFavorited: Bool? = nil
    var onToggleFavorite: (() -> Void)? = nil

    @State private var showsPoster = false
    @State private var reportPresented: UGCReportPresentationTarget?
    @State private var confirmBlock = false
    @State private var showSupport = false
    @State private var feedbackMessage: String?
    @State private var showFeedback = false

    private var reportTarget: UGCReportPresentationTarget {
        UGCReportPresentationTarget(
            target: .topic(id: topic.id),
            subjectTitle: topic.name,
            authorMemberID: topic.ownerMemberID,
            authorName: topic.clubName
        )
    }

    private var canReport: Bool {
        let allowedByAuthor = safety?.canActOnAuthor(memberID: topic.ownerMemberID) ?? true
        return topic.reportableTopic && allowedByAuthor
    }

    private var hasBlockTarget: Bool {
        (reportTarget.authorMemberID ?? 0) > 0 || (reportTarget.authorName?.isEmpty == false)
    }

    private var canBlockAuthor: Bool {
        hasBlockTarget && (safety?.canActOnAuthor(memberID: reportTarget.authorMemberID) ?? true)
    }

    private var currentlyBlocked: Bool {
        safety?.isBlocked(memberID: reportTarget.authorMemberID, authorName: reportTarget.authorName) ?? false
    }

    var body: some View {
        Menu {
            if let onToggleFavorite {
                Button(action: onToggleFavorite) {
                    Label(
                        LocalizedStringKey(isFavorited == true ? "topic.favorite.remove" : "topic.favorite.add"),
                        systemImage: isFavorited == true ? "bookmark.fill" : "bookmark"
                    )
                }
                .accessibilityIdentifier("topic.cta.favorite")
            }
            if shareURL != nil {
                Button { showsPoster = true } label: {
                    Label("topic.share.mp", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("topic.cta.share")

                Button { showsPoster = true } label: {
                    Label("topicShare.poster", systemImage: "photo.on.rectangle")
                }
                .accessibilityIdentifier("topic.cta.poster")
            }
            Divider()
            if canReport {
                Button {
                    reportPresented = reportTarget
                } label: {
                    Label {
                        Text("ugc.safety.action.report", tableName: "UGCSafety")
                    } icon: {
                        Image(systemName: "flag")
                    }
                }
                .accessibilityLabel(Text("ugc.safety.action.report", tableName: "UGCSafety"))
                .accessibilityIdentifier("ugc.safety.menu.report")
            }
            if canBlockAuthor {
                if currentlyBlocked {
                    Button {
                        Task { await toggleBlock(unblock: true) }
                    } label: {
                        Label {
                            Text("ugc.safety.action.unblock", tableName: "UGCSafety")
                        } icon: {
                            Image(systemName: "hand.raised.slash")
                        }
                    }
                    .accessibilityLabel(Text("ugc.safety.action.unblock", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.menu.unblock")
                } else {
                    Button(role: .destructive) {
                        confirmBlock = true
                    } label: {
                        Label {
                            Text("ugc.safety.action.block", tableName: "UGCSafety")
                        } icon: {
                            Image(systemName: "hand.raised")
                        }
                    }
                    .accessibilityLabel(Text("ugc.safety.action.block", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.menu.block")
                }
            }
            Button {
                showSupport = true
            } label: {
                Label {
                    Text("ugc.safety.action.contactSupport", tableName: "UGCSafety")
                } icon: {
                    Image(systemName: "headphones")
                }
            }
            .accessibilityIdentifier("ugc.safety.menu.contactSupport")
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel(Text("ugc.safety.menu.accessibility", tableName: "UGCSafety"))
        .accessibilityIdentifier("topic.safety.menu")
        .cySheet(isPresented: $showsPoster) {
            if let shareURL {
                PlayerShareCardSheet(
                    content: TopicShareImageCard.content(title: topic.name, subtitle: topic.subtitle, url: shareURL, locale: locale),
                    coverHTTPS: topic.imageURL,
                    titleKey: "topicShare.poster",
                    saveKey: "playerShare.session.save",
                    backKey: "action.done",
                    showsCopy: true
                )
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
            }
        }
        .cySheet(item: $reportPresented) { item in
            UGCReportSheet(presentation: item)
                .cySheet(detents: [.large])
        }
        .cySheet(isPresented: $showSupport) {
            NavigationStack {
                SettingsSupportSafetyView()
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $confirmBlock,
            title: String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale)),
            message: String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)),
            primaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)),
            secondaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)),
            onPrimary: {
                confirmBlock = false
                Task { await toggleBlock(unblock: false) }
            }
        )
        .cyRevolutFloatingConfirmCard(
            isPresented: $showFeedback,
            headline: String(localized: LocalizedStringResource("ugc.safety.sheet.title", table: "UGCSafety", locale: locale)),
            subtitle: feedbackMessage.map { String(localized: LocalizedStringResource(String.LocalizationValue($0), table: "UGCSafety", locale: locale)) }
        )
    }

    private func toggleBlock(unblock: Bool) async {
        guard let safety else {
            feedbackMessage = "ugc.safety.error.signedOut"
            showFeedback = true
            return
        }
        do {
            if unblock {
                try await safety.unblockUser(
                    memberID: reportTarget.authorMemberID,
                    authorName: reportTarget.authorName,
                    clubID: reportTarget.clubID
                )
                feedbackMessage = "ugc.safety.unblock.done"
            } else {
                try await safety.blockUser(
                    memberID: reportTarget.authorMemberID,
                    authorName: reportTarget.authorName,
                    clubID: reportTarget.clubID
                )
                feedbackMessage = "ugc.safety.block.done"
            }
            showFeedback = true
        } catch UGCContentSafetyError.signedOut {
            feedbackMessage = "ugc.safety.error.signedOut"
            showFeedback = true
        } catch {
            feedbackMessage = "ugc.safety.error.submitFailed"
            showFeedback = true
        }
    }
}

/// Design System v2 — Interactive 3D flip story deck (`CY3DFlipCard`) for the Story tab.
struct TopicXcxStoryDeckView: View {
    let topic: TopicDetail
    @Environment(\.locale) private var locale

    private struct DeckCard: Identifiable {
        let id: Int
        let index: Int
        let title: String
        let imageSource: String?
        let description: String?
        let minutes: Int?
        let gameCount: Int?
        let stopCount: Int
        let locked: Bool
    }

    private var cards: [DeckCard] {
        let chapterCards = TopicChapterCards.cards(chapters: topic.chapters, routeCover: topic.imageURL)
        if !chapterCards.isEmpty {
            return chapterCards.enumerated().map { idx, card in
                let chapter = topic.chapters.first { $0.id == card.id }
                return DeckCard(
                    id: card.id,
                    index: idx + 1,
                    title: card.title,
                    imageSource: card.imageSource,
                    description: card.description,
                    minutes: card.minutes,
                    gameCount: card.gameCount,
                    stopCount: chapter?.nodes.count ?? 0,
                    locked: chapter?.locked ?? false
                )
            }
        }
        return topic.chapters.enumerated().map { idx, chapter in
            DeckCard(
                id: chapter.id,
                index: idx + 1,
                title: chapter.title,
                imageSource: chapter.imageSources.first(where: TopicChapterCards.isDisplayable) ?? topic.imageURL,
                description: chapter.description?.trimmingCharacters(in: .whitespacesAndNewlines),
                minutes: TopicChapterCards.minutes(chapter),
                gameCount: (chapter.templateCount ?? 0) > 0 ? chapter.templateCount : nil,
                stopCount: chapter.nodes.count,
                locked: chapter.locked
            )
        }
    }

    var body: some View {
        let items = cards
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: CYDS.Space.x3) {
                    ForEach(items) { card in
                        CY3DFlipCard(width: 220, height: 280) {
                            cardFront(card)
                        } back: {
                            cardBack(card)
                        }
                        .accessibilityIdentifier("topic.storyDeck.card.\(card.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x1)
            }
            .accessibilityIdentifier("topic.storyDeck")
        }
    }

    private func cardFront(_ card: DeckCard) -> some View {
        ZStack(alignment: .bottomLeading) {
            deckArtwork(card.imageSource)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

            // §8: the title sits on the 6-layer progressive blur instead of a flat black gradient.
            CYProgressiveCardBlur(start: 0.30, scrimOpacity: 0.88) {
                deckArtwork(card.imageSource)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack {
                    Text(verbatim: String(format: "%02d", card.index))
                        .cyText(.micro, weight: .bold)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                    Spacer(minLength: 0)
                    Image(systemName: card.locked ? "lock.fill" : "arrow.trianglehead.2.clockwise.rotate.90")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(CYDS.Space.x2)
                        .cyGlass(in: Circle())
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                Text(verbatim: card.title)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let meta = cardMeta(card) {
                    Text(verbatim: meta)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            .padding(CYDS.Space.x3)
        }
    }

    private func cardBack(_ card: DeckCard) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Text(verbatim: String(format: "%02d", card.index))
                    .cyText(.micro, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
                Spacer(minLength: 0)
                Image(systemName: "arrow.uturn.backward")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            Text(verbatim: card.title)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(2)
            if let desc = card.description, !desc.isEmpty {
                Text(verbatim: desc)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(6)
                    .multilineTextAlignment(.leading)
            } else {
                Text(verbatim: PlayCloseCopy.text("解锁章节查看完整剧情与探索线索。", "Unlock to reveal the full story and clues.", locale))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(4)
            }
            Spacer(minLength: 0)
            if let meta = cardMeta(card) {
                Text(verbatim: meta)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
            }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CYDS.Tone.card)
    }

    @ViewBuilder
    private func deckArtwork(_ source: String?) -> some View {
        if let source, let url = QuestifyCardArtwork.safeURL(source) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 480,
                placeholder: { deckFallbackArtwork },
                failure: { deckFallbackArtwork }
            )
            .accessibilityHidden(true)
        } else {
            deckFallbackArtwork
                .accessibilityHidden(true)
        }
    }

    private var deckFallbackArtwork: some View {
        (topic.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
    }

    private func cardMeta(_ card: DeckCard) -> String? {
        var parts: [String] = []
        if let minutes = card.minutes {
            parts.append(appLocalized("topic.chapterCard.minutes \(minutes)", locale: locale))
        }
        if let games = card.gameCount {
            parts.append(appLocalized("topic.chapterCard.games \(games)", locale: locale))
        }
        if parts.isEmpty, card.stopCount > 0 {
            parts.append(appLocalized("topicXcx.routeNote.stops \(card.stopCount)", locale: locale))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

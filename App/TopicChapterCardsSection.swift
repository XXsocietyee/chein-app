import SwiftUI

/// Route detail 「节点介绍」 (owner request 2026-11-19; MP `index.wxml` `det4`, `pages/topic/utils/chapter-cards.js`).
/// The chapters are the mini-program's story fan (`pages/topic/components/cy/story-fan`): the cards fan out, a tap
/// brings one to the centre and turns it over to its description, and the fan folds as it scrolls under the bar.
/// At accessibility text sizes the cards are the plain row with in-place disclosure (the fan's card back is too
/// small to hold AX text). Ending chapters are already excluded by `TopicChapterCards`.
struct TopicChapterCardsSection: View {
    let cards: [TopicChapterCard]
    @State private var openID: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if !cards.isEmpty {
            if dynamicTypeSize.isAccessibilitySize {
                CYGroupedSectionCard("topicXcx.section.nodeIntro") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                            ForEach(cards) { card in
                                TopicChapterCardView(card: card, isOpen: openID == card.id) { toggle(card.id) }
                            }
                        }
                        .padding(.vertical, CYDS.Space.x1)
                    }
                    .accessibilityIdentifier("topic.chapterCards")
                }
            } else {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("topicXcx.section.nodeIntro")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x1)
                    TopicStoryFan(cards: cards)
                        .accessibilityIdentifier("topic.chapterCards")
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
    }

    private func toggle(_ id: Int) {
        let next = TopicChapterCards.toggle(open: openID, tapped: id)
        // Reduce Motion: the description is simply there (plan C9: "instant under Reduce Motion").
        guard !reduceMotion else { openID = next; return }
        withAnimation(CYMotion.smooth) { openID = next }
    }
}

/// Where one card of the story fan sits. The numbers are the mini-program's v13 prototype values in px
/// (`story-fan/index.js` `poseOf`, rpx / 1.923).
struct TopicStoryFanPose: Equatable {
    var x: CGFloat
    var y: CGFloat
    var degrees: Double
    var scale: CGFloat
    var z: Double
    var opacity: Double

    /// The scale of the focused card. Cards are laid out at this size and drawn smaller at rest, so text stays sharp.
    static let focusScale: CGFloat = 1.55

    /// MP `centerIdx`: the middle card, the left one of the two for an even count.
    static func initialCenter(count: Int) -> Int { count > 0 ? (count - 1) / 2 : 0 }

    /// - Parameters:
    ///   - spread: 1 = fanned out, 0 = folded under the bar. A focused fan is always fully spread.
    ///   - focus: the card that is centred and turned over, or nil.
    ///   - center: the card the fan is centred on.
    static func pose(index: Int, spread: CGFloat, focus: Int?, center: Int) -> TopicStoryFanPose {
        let open = focus == nil ? min(max(spread, 0), 1) : 1
        let k = CGFloat(index - center)
        let fold = 1 - open
        var x = k * 46 * open
        var y = abs(k) * 10 * open + fold * 60
        var degrees = Double(k) * 14 * Double(open)
        var scale = 1 - 0.45 * fold
        var z = 20 - Double(abs(k))
        // Far cards dim, and the whole fan fades out over the last 30% of the fold.
        let distance: Double = abs(k) > 2.6 && focus == nil ? 0.25 : 1
        let fade: Double = fold <= 0.7 ? 1 : max(0, 1 - Double(fold - 0.7) / 0.3)
        if let focus {
            if index == focus {
                x = 0; y = -22; degrees = 0; scale = focusScale; z = 40
            } else {
                x = k * 56 + (index < focus ? -14 : 14)
                y = abs(k) * 12 + 18
                degrees = Double(k) * 16
            }
        }
        return TopicStoryFanPose(x: x, y: y, degrees: degrees, scale: scale, z: z, opacity: fade * distance)
    }

    /// MP `_observe`: how far the fan has gone under the bar, 0...1 in tenths. `top` is the fan's top edge and
    /// `barBottom` the bottom edge of the navigation bar, both from the top of the scroll view.
    static func collapse(top: CGFloat, barBottom: CGFloat, height: CGFloat) -> CGFloat {
        guard height > 0, top < barBottom else { return 0 }
        let raw = min(max((barBottom - top) / height, 0), 1)
        return (raw * 10).rounded() / 10
    }
}

/// The story fan (MP `cy-story-fan`). Every move is a tap: tap a card to centre it and turn it over, tap it again
/// to turn it back. Nothing needs a swipe.
struct TopicStoryFan: View {
    let cards: [TopicChapterCard]
    /// The bottom edge of the navigation bar, from the top of the page's scroll view (which runs under the bar);
    /// the fan folds as it passes under it.
    var barBottom: CGFloat = 100

    @State private var focus: Int?
    @State private var center: Int
    @State private var collapse: CGFloat = 0
    @State private var entered = false
    @QuestifyReduceMotion private var reduceMotion

    /// MP `.sf` 577rpx.
    private static let height: CGFloat = 300
    /// MP `.sf__c` 200 x 280 rpx (104 x 146 px), laid out at the focused size.
    private static let cardSize = CGSize(width: 104 * TopicStoryFanPose.focusScale, height: 146 * TopicStoryFanPose.focusScale)
    /// The resting card's centre from the top of the fan (MP `top: 142rpx` + half a card).
    private static let cardCenterY: CGFloat = 147

    init(cards: [TopicChapterCard], barBottom: CGFloat = 100) {
        self.cards = cards
        self.barBottom = barBottom
        _center = State(initialValue: TopicStoryFanPose.initialCenter(count: cards.count))
    }

    var body: some View {
        ZStack {
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                fanCard(card, at: index)
            }
            caption
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .background(
            RadialGradient(colors: [CYDS.Tone.raised, CYDS.Tone.bg], center: UnitPoint(x: 0.5, y: 0.2),
                           startRadius: 0, endRadius: Self.height * 0.9)
        )
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .background {
            GeometryReader { proxy in
                // The fan's top edge inside the page's scroll view, and that scroll view's height.
                let top = proxy.frame(in: .scrollView).minY
                let viewport = proxy.bounds(of: .scrollView)?.height ?? 800
                Color.clear
                    .onAppear { arrive(top: top, viewport: viewport) }
                    .onChange(of: top) { _, next in
                        arrive(top: next, viewport: viewport)
                        fold(top: next)
                    }
            }
        }
        .onChange(of: cards.count) { _, count in
            focus = nil
            center = TopicStoryFanPose.initialCenter(count: count)
        }
    }

    private func fanCard(_ card: TopicChapterCard, at index: Int) -> some View {
        let pose = TopicStoryFanPose.pose(index: index, spread: 1 - collapse, focus: focus, center: center)
        let flipped = focus == index
        return Button { tap(index) } label: {
            TopicStoryFanCard(card: card, size: Self.cardSize, flipped: flipped, reduceMotion: reduceMotion)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: card.title))
        .accessibilityValue(flipped
            ? Text(verbatim: card.description ?? "")
            : Text("topic.chapterCard.collapsed"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("topic.chapterCard.\(card.id)")
        // MP `.sf__e.is-pre`: 60 px below at 0.6 scale, 70 ms apart (the list stagger token here).
        .scaleEffect(entered || reduceMotion ? 1 : 0.6)
        .offset(y: entered || reduceMotion ? 0 : 60)
        .opacity(entered || reduceMotion ? 1 : 0)
        .cyMotion(.enter, delay: CYMotion.Stagger.itemDelay(index), value: entered)
        // CSS `translate() rotate() scale()`: scale first, then turn, then move.
        .scaleEffect(pose.scale / TopicStoryFanPose.focusScale)
        .rotationEffect(.degrees(pose.degrees))
        .offset(x: pose.x, y: pose.y + Self.cardCenterY - Self.height / 2)
        .opacity(pose.opacity)
        .zIndex(pose.z)
    }

    /// MP `.sf__cap`: the hint, or the focused chapter's title. It fades as the fan folds.
    private var caption: some View {
        Group {
            if let focus, cards.indices.contains(focus) {
                Text(verbatim: cards[focus].title)
            } else {
                Text("topic.storyFan.hint")
            }
        }
        .cyText(.caption)
        .foregroundStyle(CYDS.Tone.text2)
        .lineLimit(1)
        .padding(.horizontal, CYDS.Space.x4)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, CYDS.Space.x3)
        .opacity(Double(1 - collapse))
        .accessibilityHidden(true)
    }

    /// MP `onCard`: the tapped card becomes the centre; tapping the focused card turns it back.
    private func tap(_ index: Int) {
        let next: Int? = focus == index ? nil : index
        move(.morph) {
            focus = next
            center = index
        }
    }

    /// MP `_enter`: the cards fly in from below, one after another, the first time the fan is on screen (the
    /// stagger and the curve are on each card). Reduce Motion: they are simply there.
    private func arrive(top: CGFloat, viewport: CGFloat) {
        guard !entered, top < viewport - Self.height / 3 else { return }
        entered = true
    }

    /// MP `_observe`: fold with the scroll; past 30% a focused card is let go.
    private func fold(top: CGFloat) {
        let next = TopicStoryFanPose.collapse(top: top, barBottom: barBottom, height: Self.height)
        guard next != collapse else { return }
        move(.smooth) {
            collapse = next
            if next > 0.3 { focus = nil }
        }
    }

    /// Reduce Motion (MP `.sf__c--still`): the cards change places with no transition.
    private func move(_ token: CYMotion.Token, _ change: () -> Void) {
        if reduceMotion { change() } else { CYMotion.animate(token, reduceMotion: false, change) }
    }
}

/// One fan card: the chapter image with its title at the top, and on the back the chapter's own words.
/// No outline, only a shadow (MP `.sf__f`, `.sf__b`).
struct TopicStoryFanCard: View {
    let card: TopicChapterCard
    let size: CGSize
    let flipped: Bool
    let reduceMotion: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        ZStack {
            front
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
                .opacity(flipped ? 0 : 1)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : (flipped ? 180 : 0)), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            back
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
                .opacity(flipped ? 1 : 0)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : (flipped ? 0 : -180)), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        }
        .shadow(color: .black.opacity(0.6), radius: 24, y: 12)
        .contentShape(shape)
    }

    private var front: some View {
        Color.clear
            .overlay {
                if card.imageSource == nil {
                    // MP chapter-cards.js FALLBACK_COVER: no chapter or route image → `route_city_cover.png`.
                    MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
                } else {
                    // The cover tile is 16:10; sized by the card's height it fills the portrait card.
                    CYCachedAsyncImage(card.imageSource, role: .cover)
                        .frame(width: size.height * CYCachedAsyncImageRole.cover.aspectRatio, height: size.height)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .top) {
                Text(verbatim: card.title)
                    .cyText(.bodyCompact, weight: .bold)
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x6)
                    .background(LinearGradient(colors: [Color.black.opacity(0.7), Color.black.opacity(0)],
                                               startPoint: .top, endPoint: .bottom))
            }
    }

    private var back: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if let metaText {
                metaText
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
            Text(verbatim: card.title)
                .cyText(.bodyCompact, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(2)
            if let description = card.description {
                Text(verbatim: description)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.leading)
                    .lineLimit(9)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(CYDS.Space.x3)
        .background(LinearGradient(colors: [CYDS.Tone.raised, CYDS.Tone.card], startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    /// 含 N 个玩法 · 约 M 分钟; a missing part is left out, never written as zero.
    private var metaText: Text? {
        let games = card.gameCount.map { Text("topic.chapterCard.games \($0)") }
        let minutes = card.minutes.map { Text("topic.chapterCard.minutes \($0)") }
        switch (games, minutes) {
        case let (g?, m?): return g + Text(verbatim: " · ") + m
        case let (g?, nil): return g
        case let (nil, m?): return m
        default: return nil
        }
    }
}

struct TopicChapterCardView: View {
    let card: TopicChapterCard
    let isOpen: Bool
    let toggle: () -> Void
    private static let width: CGFloat = 156
    /// a11y-dt r3: in the 156 pt rail card one AX5 line holds a few glyphs; title and meta wrap there instead of truncating.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var titleLines: Int { dynamicTypeSize.isAccessibilitySize ? 3 : 1 }

    var body: some View {
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                // The image's own retry button must not swallow the card tap; a later appearance retries it.
                Group {
                    if card.imageSource == nil {
                        // REV-B B-05 (MP chapter-cards.js FALLBACK_COVER): no chapter or route image → `route_city_cover.png`.
                        Color.clear
                            .aspectRatio(CYCachedAsyncImageRole.cover.aspectRatio, contentMode: .fit)
                            .overlay { MPAsset.BannerCover.routeCityCover.resizable().scaledToFill() }
                            .clipped()
                            .accessibilityIdentifier("topic.chapterCard.fallbackCover")
                    } else {
                        CYCachedAsyncImage(card.imageSource, role: .cover)
                    }
                }
                    .frame(width: Self.width)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Text(verbatim: card.title)
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(titleLines)
                if let metaText {
                    metaText
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(titleLines)
                }
                if isOpen, let description = card.description {
                    Text(verbatim: description)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: Self.width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(Text(isOpen ? LocalizedStringKey("topic.chapterCard.expanded") : LocalizedStringKey("topic.chapterCard.collapsed")))
        .accessibilityIdentifier("topic.chapterCard.\(card.id)")
    }

    /// 含 N 个玩法 · 约 M 分钟; a missing part is left out, never written as zero (plan Q3a).
    private var metaText: Text? {
        let games = card.gameCount.map { Text("topic.chapterCard.games \($0)") }
        let minutes = card.minutes.map { Text("topic.chapterCard.minutes \($0)") }
        switch (games, minutes) {
        case let (g?, m?): return g + Text(verbatim: " · ") + m
        case let (g?, nil): return g
        case let (nil, m?): return m
        default: return nil
        }
    }
}

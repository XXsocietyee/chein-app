import SwiftUI

/// Detail tab 「节点介绍」 (MP `pages/topic/index/index.wxml` `det4`, `chapter-cards.js`).
/// A horizontal row of chapter cards; a tap expands that card's own words in place (`onChapterCardTap`).
/// The story fan (`cy-story-fan`) belongs on the 剧情 tab, not in this row. Ending chapters are already
/// excluded by `TopicChapterCards`. The whole block stays hidden when there are no cards.
struct TopicChapterCardsSection: View {
    let cards: [TopicChapterCard]
    @State private var openID: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !cards.isEmpty {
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
                    .foregroundStyle(CYDS.Tone.onMedia)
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

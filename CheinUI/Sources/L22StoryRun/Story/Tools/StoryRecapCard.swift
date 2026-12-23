import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 这一趟：分数、走了多少、三颗骰子、结局、他们怎么看你、成就、收藏。没有数据的那一段整段不出现。
struct StoryRecapCard: View {
    let data: StoryToolsRead
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 56
    @ScaledMetric(relativeTo: .title) private var die: CGFloat = 64
    @State private var filled = false

    var body: some View {
        let trip = StoryRecapView(data)
        VStack(alignment: .leading, spacing: 18) {
            if let score = trip.score { self.score(score) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: trip.facts.count == 4 ? 4 : max(1, min(3, trip.facts.count))), spacing: 8) {
                ForEach(Array(trip.facts.enumerated()), id: \.offset) { _, fact in
                    let (value, name) = StoryToolsCopy.fact(fact)
                    VStack(spacing: 3) {
                        Text(verbatim: value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(skin.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(name.text(lang)).font(.caption).foregroundStyle(skin.inkSoft).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 4).padding(.vertical, 12).frame(maxWidth: .infinity)
                    .background(skin.fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
            if !trip.dice.isEmpty {
                StoryToolsHead(StoryToolsCopy.dice)
                HStack(spacing: 18) {
                    ForEach(Array(trip.dice.enumerated()), id: \.offset) { _, roll in
                        StoryDieFace(roll: roll, size: min(die, 96))
                            .accessibilityElement(children: .ignore).accessibilityLabel(Text(StoryEndingCopy.rolled(roll).text(lang)))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            if let ending = trip.ending {
                StoryToolsHead(StoryToolsCopy.ending)
                Text(verbatim: ending).font(.title2.weight(.bold)).foregroundStyle(skin.ink)
            }
            if let verdict = trip.verdict {
                StoryToolsHead(StoryToolsCopy.eyes)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: data.speaker ?? StoryToolsCopy.companion.text(lang)).font(.footnote.weight(.bold)).foregroundStyle(skin.accent)
                    Text(StoryToolsCopy.verdict(verdict).text(lang)).font(skin.body()).foregroundStyle(skin.ink).lineSpacing(6)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(skin.fill, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 6, bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            if !trip.chips.isEmpty {
                StoryToolsHead(StoryToolsCopy.medals)
                StoryToolsFlow(spacing: 8) {
                    ForEach(Array(trip.chips.enumerated()), id: \.offset) { _, chip in
                        Text(StoryToolsCopy.chip(chip).text(lang)).font(.footnote.weight(.semibold)).foregroundStyle(skin.ink)
                            .padding(.horizontal, 14).padding(.vertical, 9).background(skin.fill, in: Capsule())
                    }
                }
            }
            StoryStampShelf(stamps: StoryStamp.all(data), all: data.stops.count)
        }
        .onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.9).delay(0.15)) { filled = true } }
    }

    private func score(_ score: StoryRecapView.Score) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(score.total)").font(.system(size: min(big, 92), weight: .heavy).monospacedDigit()).foregroundStyle(skin.ink)
                Text(StoryToolsCopy.outOf(score.full).text(lang)).font(.subheadline.weight(.semibold)).foregroundStyle(skin.inkSoft)
            }
            Capsule().fill(skin.ink.opacity(0.14)).frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { box in
                        // 颜色按整条铺，走到哪露到哪。
                        LinearGradient(colors: [0x34C759, 0x32ADE6, 0xAF52DE, 0xFF7A18].map { Color.storyBar($0) }, startPoint: .leading, endPoint: .trailing)
                            .mask(alignment: .leading) { Capsule().frame(width: box.size.width * (filled ? score.part : 0)) }
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(score.total) " + StoryToolsCopy.outOf(score.full).text(lang)))
    }
}

/// 一个接一个排，放不下就换行。
struct StoryToolsFlow: Layout {
    var spacing: Double
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (_, size) = place(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, place(subviews, width: bounds.width).0) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
    private func place(_ views: Subviews, width: Double) -> ([CGRect], CGSize) {
        var frames: [CGRect] = [], x = 0.0, y = 0.0, row = 0.0, widest = 0.0
        for view in views {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing; row = max(row, size.height); widest = max(widest, x - spacing)
        }
        return (frames, CGSize(width: widest, height: y + row))
    }
}

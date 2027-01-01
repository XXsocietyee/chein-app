import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 这一趟：分数、走了多少、三颗骰子、结局、他们怎么看你、成就、收藏。没有数据的那一段整段不出现。
struct StoryRecapCard: View {
    let data: StoryToolsRead
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 56

    var body: some View {
        let data = StoryTrip.record(self.data)
        let trip = StoryRecapView(data), stamps = StoryStamp.all(data)
        VStack(alignment: .leading, spacing: 0) {
            if let score = trip.score { self.score(score) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 78 * unit))], spacing: 8) {
                ForEach(Array(trip.facts.enumerated()), id: \.offset) { _, fact in
                    let (value, name) = StoryToolsCopy.fact(fact)
                    StoryToolsFact(value: value, name: name.text(lang), size: 18, side: 4)
                }
            }
            .padding(.bottom, 6)
            if !trip.dice.isEmpty {
                HStack(spacing: 10) {
                    ForEach(Array(trip.dice.enumerated()), id: \.offset) { _, roll in
                        StoryDie(roll: roll, size: 40)
                            .accessibilityElement(children: .ignore).accessibilityLabel(Text(StoryEndingCopy.rolled(roll).text(lang)))
                    }
                }
                .frame(maxWidth: .infinity).padding(.top, 6)
            }
            if let ending = trip.ending {
                StoryToolsHead(StoryToolsCopy.ending)
                Text(verbatim: ending).font(StorySkin.ui(18 * unit, .bold)).foregroundStyle(skin.ink).frame(minHeight: 25 * unit)
            }
            if let verdict = trip.verdict {
                StoryToolsHead(StoryToolsCopy.eyes)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: data.speaker ?? StoryToolsCopy.companion.text(lang)).font(StorySkin.ui(12.5 * unit, .bold)).foregroundStyle(skin.accent)
                    Text(StoryToolsCopy.verdict(verdict).text(lang)).font(StorySkin.ui(15 * unit, .medium)).foregroundStyle(skin.ink).lineSpacing(7 * unit).padding(.vertical, 3)
                }
                .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(StoryToolsFace.panel), in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 6, bottomTrailingRadius: 18, topTrailingRadius: 18))
                .accessibilityElement(children: .combine)
            }
            if !trip.chips.isEmpty {
                StoryToolsHead(StoryToolsCopy.medals)
                StoryToolsFlow(spacing: 8) {
                    ForEach(Array(trip.chips.enumerated()), id: \.offset) { _, chip in
                        Text(StoryToolsCopy.chip(chip).text(lang)).font(StorySkin.ui(13 * unit, .semibold)).foregroundStyle(skin.ink).frame(minHeight: 13 * unit)
                            .padding(.horizontal, 12).padding(.vertical, 6).background(Color(StoryToolsFace.tabs), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            StoryToolsHead(StoryToolsCopy.stamps(skin.look), tail: "\(stamps.count) / \(data.stops.count)")
            StoryStampRow(stamps: stamps)
        }
    }

    /// 网页的分数条一打开就是满的那么长，不从头长出来。
    private func score(_ score: StoryRecapView.Score) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(score.total)").font(StorySkin.ui(min(big, 92), .heavy).monospacedDigit()).tracking(-0.02 * min(big, 92)).foregroundStyle(skin.ink).frame(height: min(big, 92))
                Text(StoryToolsCopy.outOf(score.full).text(lang)).font(StorySkin.ui(15 * unit, .semibold)).foregroundStyle(Color(skin.base.mute))
            }
            Capsule().fill(Color(StoryToolsFace.gray(0.22))).frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { box in
                        // 网页的渐变铺在走过的那一段里，不是整条。
                        LinearGradient(colors: StoryPaint.score, startPoint: .leading, endPoint: .trailing).frame(width: box.size.width * score.part).clipShape(Capsule())
                    }
                }
        }
        .padding(.bottom, 14)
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

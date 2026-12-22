import CheinDesign
import SwiftUI

// ui-1 roam-tab · A2 season strip (design/ui1-1222 `ui1-roam/index.html`, `.sea` + `.med`): the season stamp book
// under the passport totals. Silver = earned, outline = still open. The whole strip is one button that opens the
// season's stamp page (`stamp-set`, as 我的 does). Data: the stamp book the app already reads
// (`L01LiveProfile.stampBook`); with no book there is no strip.

struct RoamSeasonStrip: View {
    let book: L01LiveStampBook
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    /// The design shows six earned stamps, then the next open one: seven medals in all.
    static func shown(_ seals: [L01LiveStampBook.Seal], limit: Int = 7) -> [L01LiveStampBook.Seal] {
        let earned = seals.filter(\.stamped)
        let open = seals.filter { !$0.stamped }
        let head = Array(earned.prefix(limit - 1))
        let tail = Array(open.prefix(max(1, limit - head.count)))
        return Array((head + tail).prefix(limit))
    }

    private var count: String { "\(book.stamped) / \(book.seals.count)" }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Text(book.title)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(RoamTabTokens.ink)
                    Spacer(minLength: CheinRadius.xs)
                    Text(verbatim: count + " ›")
                        .font(.chein(.footnote).monospacedDigit())
                        .foregroundStyle(RoamTabTokens.mute)
                }
                HStack(spacing: RoamTabTokens.medalOverlap) {
                    ForEach(Array(Self.shown(book.seals).enumerated()), id: \.offset) { _, seal in
                        RoamSeasonMedal(glyph: seal.glyph, stamped: seal.stamped)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.top, 13)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoamTabTokens.panel, in: RoundedRectangle(cornerRadius: RoamTabTokens.panelRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: RoamTabTokens.panelRadius, style: .continuous))
        }
        .buttonStyle(L01PressStyle(scale: 0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(
            CheinCopy(zh: "\(book.title)，已盖 \(book.stamped) 枚，共 \(book.seals.count) 枚",
                      en: "\(book.title), \(book.stamped) of \(book.seals.count) stamped").text(lang)
        ))
        .accessibilityHint(Text(CheinCopy(zh: "打开印章页", en: "Opens the stamp page").text(lang)))
        .accessibilityAddTraits(.isButton)
    }
}

/// `.med` metal stamp, 38 pt: radial silver with an inner ring when earned; an outline when still open.
struct RoamSeasonMedal: View {
    let glyph: String
    let stamped: Bool
    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = RoamTabTokens.medal

    var body: some View {
        ZStack {
            if stamped {
                Circle().fill(RadialGradient(
                    stops: RoamTabTokens.medalStops,
                    center: UnitPoint(x: 0.32, y: 0.26),
                    startRadius: 0,
                    endRadius: size
                ))
                // `inset 0 0 0 1.5px rgba(255,255,255,.55), inset 0 -3px 7px rgba(0,0,0,.35)`
                Circle().strokeBorder(RoamTabTokens.ink.opacity(0.55), lineWidth: 1.5)
                Circle().fill(LinearGradient(
                    colors: [RoamTabTokens.ground.opacity(0), RoamTabTokens.ground.opacity(0.35)],
                    startPoint: UnitPoint(x: 0.5, y: 0.7), endPoint: .bottom
                ))
                Circle().strokeBorder(RoamTabTokens.medalRing, lineWidth: 1.5).padding(size * 0.09)
            } else {
                Circle().fill(RoamTabTokens.panel)
                Circle().strokeBorder(RoamTabTokens.medalOutline, lineWidth: 1.5)
                Circle().strokeBorder(RoamTabTokens.medalOutlineRing, lineWidth: 1.5).padding(size * 0.09)
            }
            Text(verbatim: glyph)
                .font(.chein(.subhead, weight: .heavy))
                .fontDesign(.serif)
                .foregroundStyle(stamped ? RoamTabTokens.medalInk : RoamTabTokens.medalOutlineInk)
                .shadow(color: stamped ? RoamTabTokens.ink.opacity(0.75) : .clear, radius: 0, y: 1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
        // `0 0 0 2.5px #141416`: the panel ring that separates overlapping medals.
        .background(Circle().fill(RoamTabTokens.panel).padding(-2.5))
    }
}

#if DEBUG
enum RoamSeasonSample {
    /// 冬季 · 老城 (proto bets-passport `BP.set`): 12 stations, the first nine stamped. Previews / CheinHost only.
    static let book = L01LiveStampBook(
        id: "winter-old-town",
        title: "冬季 · 老城",
        seals: ["园", "庙", "门", "文", "渡", "铺", "浜", "南", "阁", "香", "乔", "书"].enumerated().map { index, glyph in
            L01LiveStampBook.Seal(glyph: glyph, stamped: index < 9)
        }
    )
}

#Preview("漫游护照 · 季节印章条") {
    RoamSeasonStrip(book: RoamSeasonSample.book) {}
        .padding(CheinSpace.side)
        .background(RoamTabTokens.ground)
        .preferredColorScheme(.dark)
}
#endif

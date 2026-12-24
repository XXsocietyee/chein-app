import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - 主页 Direction A pieces shared by the live page (L01MeLive) and the review host (MeRoot fixtures)
//
// Spec: proto/integrated-1218 core/zzz-a1-roots-1219f.js `me` + core/a1-skin-1219f.js, reference
// handoff/parity-ref-1220/all/me.jpg. `.a1-me-h` centred 96 pt avatar (3 pt ground gap + 1.5 pt coral ring at 70 %),
// 探 seal (30 pt, −8°) on its lower trailing corner, 28 pt bold name 14 pt below, 15 pt `Lv.N 城市探索者 · 城市`;
// `.a1-me-strip` eight 24 pt seals + 冬季 · 老城 / n / 12 + chevron on a 20 pt card; one cream 票夹 capsule.

/// `.a1-seal`: the 朱砂方印 drawn heavy like the reference (CSS 900 serif at 56 %). The kit seals render the glyph in
/// the bundled Noto Serif SC Bold (CheinPaperSeal, reads thin next to the 900 reference) or in Songti SC Black (CheinSeal, not
/// on iOS by default, falls back to the sans face). This lane-private seal fattens the bundled Bold by one hairline
/// stroke so the glyph weight matches. Kit request (U10): fold this into CheinSeal / CheinPaperSeal.
struct L01A1Seal: View {
    let glyph: String
    var size: CGFloat = 38
    var rotation: Double = 0
    var off = false
    /// Next to unlit neighbours: the lit / unlit roles of `CheinMarkTone`.
    var grid = false

    var body: some View {
        let corner = size * 0.12
        let ink = grid ? CheinMarkTone.glyph(off ? .unlit : .lit) : (off ? CheinSealTone.ink3 : CheinSealTone.onSeal)
        let weight = max(0.3, size / 90)
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(grid ? CheinMarkTone.tile(off ? .unlit : .lit) : (off ? Color.clear : CheinSealTone.seal))
            .overlay {
                if off {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(grid ? CheinMarkTone.unlitLine : CheinSealTone.ink3, lineWidth: 1.2)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(ink.opacity(off ? 0.35 : 0.55), style: StrokeStyle(lineWidth: 1, dash: off ? [3, 2] : []))
                    .padding(size * 0.08)
            }
            .overlay {
                Text(verbatim: glyph)
                    .font(.custom("NotoSerifSC-Bold", fixedSize: size * 0.56))
                    .foregroundStyle(ink)
                    // Faux 900: the same glyph a hairline either side.
                    .shadow(color: off ? .clear : ink, radius: 0, x: weight, y: 0)
                    .shadow(color: off ? .clear : ink, radius: 0, x: -weight, y: 0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(width: size, height: size)
            .shadow(color: off ? .clear : Color.black.opacity(0.08), radius: 0, y: 1)
            .rotationEffect(.degrees(rotation))
            .accessibilityHidden(true)
    }
}

enum L01MeA1 {
    /// Prototype `ROT` table, per slot.
    static let angles: [Double] = [-6, 4, -3, 7, -4, 3, -7, 5, -2, 6, -5, 2]
}

/// `.a1-me-h`: avatar button (with the 探 seal once a stamp exists), name + level line button.
struct L01MeA1Header: View {
    let name: String
    let subtitle: String
    let sealed: Bool
    var avatarLabel: String
    let onAvatar: () -> Void
    var onName: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onAvatar) {
                L01CurrentAvatar(size: 96)
                    // box-shadow: 0 0 0 3px var(--bg), 0 0 0 4.5px rgba(255,111,97,.7)
                    .padding(3)
                    .overlay(Circle().strokeBorder(CheinPaper.coral.opacity(0.7), lineWidth: 1.5).padding(-1.5))
                    .overlay(alignment: .bottomTrailing) {
                        if sealed {
                            // right:-6px; bottom:-2px from the 96 pt picture (3 pt ring gap already outside it).
                            L01A1Seal(glyph: "探", size: 30, rotation: -8)
                                .offset(x: 6 - 3, y: 2 - 3)
                        }
                    }
                    .padding(1.5)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(avatarLabel))
            .cheinMenuSource()
            nameBlock
                .padding(.top, 14 - 1.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinPaper.side)
        .padding(.bottom, 22)
    }

    @ViewBuilder private var nameBlock: some View {
        let block = VStack(spacing: 2) {
            Text(verbatim: name)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
            Text(verbatim: subtitle)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        if let onName {
            Button(action: onName) { block.contentShape(Rectangle()) }
                .buttonStyle(L01PressStyle(scale: 0.98))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
        } else {
            block.accessibilityElement(children: .combine)
        }
    }
}

/// `.a1-me-strip`: the first eight seals of the season book, title + `n / total`, chevron.
struct L01MeA1Strip: View {
    let title: String
    let seals: [L01LiveStampBook.Seal]
    let action: () -> Void

    private var stamped: Int { seals.filter { $0.stamped }.count }

    var body: some View {
        Button(action: action) {
            // Beside the seals when the title fits there, under them when it does not (long titles, large text).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    row.frame(maxWidth: .infinity, alignment: .leading)
                    words.fixedSize()
                    chevron
                }
                VStack(alignment: .leading, spacing: 10) {
                    row
                    HStack(spacing: 12) {
                        words.frame(maxWidth: .infinity, alignment: .leading)
                        chevron
                    }
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) \(stamped) / \(seals.count)"))
        .accessibilityAddTraits(.isButton)
        .padding(.horizontal, CheinPaper.side)
    }

    private var row: some View {
        HStack(spacing: 4) {
            ForEach(Array(seals.prefix(8).enumerated()), id: \.offset) { i, seal in
                L01A1Seal(glyph: seal.glyph, size: 24, rotation: seal.stamped ? L01MeA1.angles[i % 12] : 0, off: !seal.stamped, grid: true)
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
            Text(verbatim: "\(stamped) / \(seals.count)")
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
        }
        .multilineTextAlignment(.leading)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinPaper.ink3)
            .accessibilityHidden(true)
    }
}

/// `A1.cta('票夹', …, { icon: 'ticket' })`: the page's one primary capsule, 54 pt, cream on ink, medium haptic.
struct L01MeA1TicketButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Label(title, systemImage: "ticket.fill")
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity, minHeight: CheinSealMetric.cta)
        }
        .buttonStyle(CheinDockButtonStyle(.primary))
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityIdentifier("me.tickets")
        .padding(.horizontal, CheinPaper.side)
    }
}

/// `me@loading`: 96 pt circle, 140 × 26 and 180 × 15 bars, then three `.a1-row` skeletons.
struct L01MeA1Skeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            Circle().fill(CheinPaper.raised).frame(width: 96, height: 96)
            Capsule().fill(CheinPaper.raised).frame(width: 140, height: 26).padding(.top, 16)
            Capsule().fill(CheinPaper.raised).frame(width: 180, height: 15).padding(.top, 8)
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(CheinPaper.raised).frame(width: 56, height: 56)
                        VStack(alignment: .leading, spacing: 8) {
                            Capsule().fill(CheinPaper.raised).frame(width: 170, height: 15)
                            Capsule().fill(CheinPaper.raised).frame(width: 110, height: 12)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 72)
                    .overlay(alignment: .top) {
                        if i > 0 { CheinPaper.line.frame(height: 0.5).padding(.leading, 86) }
                    }
                }
            }
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

import SwiftUI
import CheinDesign

// G2 parity pieces of the 收集册 pages (p3.js `plainFill`, `artBtn`, badge pins). Lane L05P.

/// Live badge pictures (`L05JourneyBadgeLive.image`), index-aligned with `L05JourneyLiveCache.badges`.
/// `L05Badge` has no picture field, so the wall keeps them here for the sheet and the 3D page.
enum L05AlbBadgeArt {
    nonisolated(unsafe) static var pictures: [String] = []

    static func picture(_ index: Int) -> String? {
        guard !L05JourneyLiveCache.badges.isEmpty, pictures.indices.contains(index) else { return nil }
        let path = pictures[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }
}

/// `.bw-card img`: the badge's own enamel pin (`object-fit:contain`) when the live wall sent one, else the §mono disc.
struct L05AlbPin: View {
    let badge: L05Badge
    let index: Int
    var glyphScale: CGFloat = 1

    var body: some View {
        if let path = L05AlbBadgeArt.picture(index) {
            L05JourneyPicture(path: path, mode: .fit)
                .grayscale(badge.locked ? 1 : 0)
                .opacity(badge.locked ? 0.55 : 1)
                .aspectRatio(1, contentMode: .fit)
        } else {
            L05AlbMono(glyph: badge.glyph, tone: badge.tone, locked: badge.locked, glyphScale: glyphScale)
        }
    }
}

/// `.bw-fill`: vertically centred (min-height 62 % of the viewport) 17 pt semibold line and one white full-width button.
struct L05AlbFill: View {
    let title: CheinCopy
    var actionTitle: CheinCopy? = nil
    var busy: Bool = false
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L05Text(copy: title, style: .body, weight: .semibold, align: .center)
                .accessibilityAddTraits(.isHeader)
            if let actionTitle, let action {
                if busy {
                    L05BusyButton(title: actionTitle, action: action)
                } else {
                    L05AlbPillButton(title: actionTitle, action: action)
                }
            }
        }
        .padding(CheinSpace.titleToContent)
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical, alignment: .center) { height, _ in height * 0.62 }
    }
}

/// `.xcx-art` + button: the empty-state figure (168 × 150), a 15 pt semibold line, a centred white button.
/// The figure asset (empty_state_figure / empty_state_bg) is not in CheinAssets yet, so a symbol on the
/// figure's soft disc stands in (kit request in report-L05P).
struct L05AlbArt: View {
    let title: CheinCopy
    var symbol: String = "tray"
    var actionTitle: CheinCopy? = nil
    var busy: Bool = false
    var action: (() -> Void)? = nil

    private var figureWidth: CGFloat { CheinSpace.rowHeight * 2 + CheinSpace.cardGap * 2 + CheinRadius.xs / 2 * 3 - 2 }
    private var figureHeight: CGFloat { CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2 }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Ellipse()
                    .fill(CheinColor.surface)
                    .padding(.horizontal, CheinRadius.xs - 2)
                    .padding(.top, CheinRadius.xs)
                Image(systemName: symbol)
                    .font(.chein(.largeTitle, weight: .regular))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(width: figureWidth, height: figureHeight)
            .accessibilityHidden(true)
            L05Text(copy: title, style: .subhead, weight: .semibold, align: .center)
                .padding(.top, CheinSpace.side + 2)
                .accessibilityAddTraits(.isHeader)
            if let actionTitle, let action {
                Group {
                    // References p3-badge-wall@error / @signed-out, p3-stamp-album@error: one full-width white button.
                    if busy {
                        L05BusyButton(title: actionTitle, action: action)
                    } else {
                        L05AlbPillButton(title: actionTitle, action: action)
                    }
                }
                .padding(.top, CheinRadius.s + 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.cta - CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.xs)
    }
}

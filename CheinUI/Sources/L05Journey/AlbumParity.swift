import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// G2 parity pieces of the 收集册 pages (p3.js `plainFill`, `artBtn`, badge pins). Lane L05P.

/// Badge pictures (the badge's own enamel pin, or `L05JourneyBadgeLive.image`), index-aligned with
/// `L05JourneyLiveCache.badges`. `L05Badge` has no picture field, so the wall keeps them here for the sheet and the 3D page.
enum L05AlbBadgeArt {
    nonisolated(unsafe) static var pictures: [String] = []
    /// The enamel pin behind each picture, for a server picture that does not load.
    nonisolated(unsafe) static var pins: [String] = []

    static func show(_ badges: [L05JourneyBadgeLive]) {
        pins = badges.map { pin($0) ?? "" }
        pictures = zip(badges, pins).map { badge, pin in
            // An identity badge always shows its pin, as in the mini-program (`itemToBadge` ignores the server's picture).
            if badge.family == .identity, !pin.isEmpty { return pin }
            let image = badge.image.trimmingCharacters(in: .whitespacesAndNewlines)
            return image.isEmpty ? pin : image
        }
    }

    static func picture(_ index: Int) -> String? { entry(pictures, index) ?? sample(index) }
    static func pin(at index: Int) -> String? { entry(pins, index) }

    private static func entry(_ list: [String], _ index: Int) -> String? {
        guard !L05JourneyLiveCache.badges.isEmpty, list.indices.contains(index), !list[index].isEmpty else { return nil }
        return list[index]
    }

    /// The mini-program's `CODE_TO_GLYPH` (badge-wall/index.js): the server sends no picture for these badges, the page
    /// owns their pins. The files are drawn by the mini-program's enamel-pin.js, in the gold of the approved HTML.
    static let pinNames: [String: String] = [
        "FIRST_STEP": "arrival", "TOPIC_CLEAR": "route", "ID_CITY_PROPOSAL": "proposal", "ID_FOUNDING_CIRCLE": "founding",
        "ID_JOINED_CIRCLE": "joined", "ID_GATHERING": "gathering", "ID_FOLLOWED_PATH": "followed",
        "ID_NEW_COMPANION": "companion", "ID_CITY_ALLIANCE": "alliance", "ID_CITY_LIT": "citylit", "ID_ROAM_FIRST": "roam"
    ]

    /// City medals show their template's picture or the letter disc, as in the mini-program.
    static func pin(_ badge: L05JourneyBadgeLive) -> String? {
        guard badge.family != .city else { return nil }
        let place = badge.code.hasPrefix("ROAM_POI_") && !badge.code.dropFirst(9).isEmpty
            && badge.code.dropFirst(9).allSatisfy { ("0"..."9").contains($0) }
        guard let name = pinNames[badge.code] ?? (place ? "citylit" : nil) else { return nil }
        return file(name, locked: badge.locked)
    }

    private static let folder = "roam-journey/pins/"
    private static func file(_ name: String, locked: Bool) -> String { folder + name + (locked ? "-l" : "") + ".webp" }

    /// A locked pin is drawn as thin lines already; it is not dimmed again.
    static func isLineArt(_ path: String) -> Bool { path.hasPrefix(folder) && path.hasSuffix("-l.webp") }

    /// The prototype wall's art for the sample badges.
    private static func sample(_ index: Int) -> String? {
        guard L05JourneyLiveCache.badges.isEmpty, CheinData.samplesAllowed, L05Badges.all.indices.contains(index) else { return nil }
        let names = ["arrival", "route", "etch", "etch", "citylit", "roam", "followed", "companion"]
        guard names.indices.contains(index) else { return nil }
        return names[index] == "etch" ? folder + "etch.jpg" : file(names[index], locked: L05Badges.all[index].locked)
    }
}

/// `.bw-card img`: the badge's own enamel pin or picture (`object-fit:contain`); the §mono disc only when it has neither.
struct L05AlbPin: View {
    let badge: L05Badge
    let index: Int
    var glyphScale: CGFloat = 1

    var body: some View {
        if let path = L05AlbBadgeArt.picture(index) {
            art(path)
                .grayscale(badge.locked ? 1 : 0)
                .opacity(badge.locked && !L05AlbBadgeArt.isLineArt(path) ? 0.55 : 1)
                .aspectRatio(1, contentMode: .fit)
        } else {
            disc
        }
    }

    private var disc: some View {
        L05AlbMono(glyph: badge.glyph, tone: badge.tone, locked: badge.locked, glyphScale: glyphScale)
    }

    @ViewBuilder private func art(_ path: String) -> some View {
        if path.hasPrefix("https://"), let url = URL(string: path) {
            CheinRemotePicture(url: url, mode: .fit) { state in
                if state == .loading {
                    Color.clear
                } else if let pin = L05AlbBadgeArt.pin(at: index) {
                    CheinPicture(pin, mode: .fit)
                } else {
                    disc
                }
            }
        } else {
            CheinPicture(path, mode: .fit)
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
/// The figure is the kit's `CheinEmptyFigure` (empty_state_bg + empty_state_figure, as vectors) for every state, as
/// p3.js draws `xcxArt`; `symbol` is no longer drawn.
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
            CheinEmptyFigure(width: figureWidth, height: figureHeight)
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

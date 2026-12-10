import SwiftUI

// cloud-1209 gameplay pieces · the 圣诞 look (prototype `design/prototype-web`: `world/xmas.js`, `world/xmasgame.js`
// xmCard, `world/xmasgame.css:131-160`, data `src/data/xmas/*`). Only the 圣诞寻树 topics carry it
// (`look_json.palette == "XMAS"`, `CYThemeLook.isXmas`); creators never get it in the editor.
// The page is a knitted Christmas sweater: navy wool with one ivory / berry Fair Isle yoke (stripes, dots, snowflakes) at
// the top of the chapter, scrolling 1:1 with the text, a warm lamp from the top left and a calm reading wash.
// The prototype's falling snow is a particle layer; under the app's no-particle rule the snow stays knitted in (the
// snowflake band) and as a few still white flecks in the wool.

/// The knitted 圣诞 page behind the story text.
struct CYXmasKnitBackground: View {
    /// How far the story has scrolled (points); the wool moves 1:1 with the words and the yoke scrolls away.
    var scrollOffset: CGFloat = 0
    /// Show the Fair Isle yoke at the top of the chapter.
    var yoke = true

    /// `KNIT` stitch width / row height and `KNIT_COL` (navy n / dark navy N / ivory w / berry r / gold g).
    static let stitch: CGFloat = 9
    static let row: CGFloat = 8
    static let gap = CYRGB(hex: 0x0D1430)
    static let navy = CYRGB(hex: 0x1F2B5E)
    static let ivory = CYRGB(hex: 0xEFE7D6)
    static let berry = CYRGB(hex: 0xB8333A)
    static let gold = CYRGB(hex: 0xE2B65A)
    /// The reading wash `rgba(8,12,30,…)`.
    static let wash = CYRGB(hex: 0x080C1E)

    private static let flake = ["...w...", ".w.w.w.", "..www..", "wwwwwww", "..www..", ".w.w.w.", "...w..."]

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            Self.draw(in: &context, size: size, offset: scrollOffset, yoke: yoke)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// The colour letter of the stitch at (`row`, `column`) of the yoke chart (`knitChart`), or "n" for plain navy.
    static func yokeStitch(row: Int, column c: Int) -> Character {
        switch row {
        case 0, 2, 16, 18: return "r"
        case 1: return c % 4 == 1 ? "w" : "r"
        case 17: return c % 4 == 3 ? "w" : "r"
        case 4, 14: return (c % 6 == 0 || c % 6 == 3) ? "w" : "n"
        case 6...12:
            let k = c % 10
            guard k >= 1, k <= 7 else { return "n" }
            let line = Array(flake[row - 6])
            return line[k - 1] == "w" ? "w" : "n"
        default: return "n"
        }
    }

    private static func color(_ letter: Character) -> CYRGB {
        switch letter {
        case "w": return ivory
        case "r": return berry
        case "g": return gold
        default: return navy
        }
    }

    private static func shade(_ c: CYRGB, _ k: Double) -> Color {
        Color(.sRGB, red: min(1, c.r * k), green: min(1, c.g * k), blue: min(1, c.b * k), opacity: 1)
    }

    /// A small deterministic random sequence, so the wool looks the same on every frame and every device.
    private struct Seeded {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) & 0xFFFF) / 65535
        }
    }

    static func draw(in context: inout GraphicsContext, size: CGSize, offset: CGFloat, yoke: Bool) {
        let s = stitch, r = row
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(gap.swiftUIColor))
        let cols = Int((size.width / s).rounded(.up)) + 1
        let rows = Int((size.height / r).rounded(.up)) + 2
        // The wool scrolls with the text; the first visible row index keeps the chart anchored to the page.
        let shift = Int((offset / r).rounded(.down))
        let sub = offset - CGFloat(shift) * r
        for visible in 0..<rows {
            let chartRow = visible + shift
            let inYoke = yoke && chartRow >= 0 && chartRow < 19
            var random = Seeded(state: UInt64(bitPattern: Int64(chartRow &* 7919 &+ 77)))
            for q in 0..<cols {
                let letter: Character = inYoke ? yokeStitch(row: chartRow, column: q) : "n"
                let base = color(letter), plain = letter == "n"
                let hi = plain ? 1.14 : 1.28, lo = plain ? 0.8 : 0.62
                let jitter = 0.94 + random.next() * (plain ? 0.08 : 0.16)
                let cx = CGFloat(q) * s + s / 2 + (chartRow % 2 == 0 ? -0.4 : 0.4)
                let cy = CGFloat(visible) * r + r / 2 - sub
                for side in [-1.0, 1.0] {
                    var loop = context
                    loop.translateBy(x: cx + CGFloat(side) * s * 0.23, y: cy)
                    loop.rotate(by: .radians(side * -0.5))
                    let oval = Path(ellipseIn: CGRect(x: -s * 0.27, y: -r * 0.78, width: s * 0.54, height: r * 1.56))
                    loop.fill(oval, with: .linearGradient(
                        Gradient(stops: [
                            .init(color: shade(base, hi * jitter), location: 0),
                            .init(color: shade(base, jitter), location: 0.45),
                            .init(color: shade(base, lo * jitter), location: 1)
                        ]),
                        startPoint: CGPoint(x: 0, y: -r * 0.75), endPoint: CGPoint(x: 0, y: r * 0.75)))
                }
            }
        }
        // A few still white flecks in the wool (the prototype's fibre specks).
        var specks = Seeded(state: 78)
        let count = Int(size.width * size.height / 1600)
        for _ in 0..<count {
            let x = specks.next() * Double(size.width), y = specks.next() * Double(size.height)
            let alpha = specks.next() * 0.035, tall = 0.6 + specks.next() * 1.6
            context.fill(Path(CGRect(x: x, y: y, width: 0.6, height: tall)), with: .color(Color.white.opacity(alpha)))
        }
        // The yoke sits under the header: a dark wash from the top keeps the title and buttons legible.
        let yokeHeight = r * 20
        if yoke, offset < yokeHeight {
            let bottom = yokeHeight - offset
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: bottom)), with: .linearGradient(
                Gradient(stops: [
                    .init(color: wash.swiftUIColor.opacity(0.62), location: 0),
                    .init(color: wash.swiftUIColor.opacity(0.3), location: 0.7),
                    .init(color: wash.swiftUIColor.opacity(0), location: 1)
                ]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: bottom)))
        }
        // The warm lamp from the top left, the fabric falling into shadow at the bottom right.
        let lamp = CGPoint(x: size.width * 0.2, y: size.height * 0.1)
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(stops: [
                .init(color: CYRGB(hex: 0xFFECC8).swiftUIColor.opacity(0.08), location: 0),
                .init(color: Color.clear, location: 0.5),
                .init(color: CYRGB(hex: 0x040612).swiftUIColor.opacity(0.4), location: 1)
            ]),
            center: lamp, startRadius: 0, endRadius: size.height * 1.05))
        // The reading column: a calm dark wash so white text holds well over 4.5:1 on any stitch.
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
            Gradient(stops: [
                .init(color: wash.swiftUIColor.opacity(0.2), location: 0),
                .init(color: wash.swiftUIColor.opacity(0.46), location: 0.12),
                .init(color: wash.swiftUIColor.opacity(0.46), location: 0.88),
                .init(color: wash.swiftUIColor.opacity(0.2), location: 1)
            ]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
    }
}

/// The page ground of a look for the reading view: the knit for 圣诞, the plain look ground otherwise.
struct CYGameplayLookGround: View {
    var look: CYThemeLook?
    var scrollOffset: CGFloat = 0

    var body: some View {
        if look?.isXmas == true {
            CYXmasKnitBackground(scrollOffset: scrollOffset)
        } else {
            (look?.prototypeColors.bg ?? CYThemeLook.legacyColors.bg).swiftUIColor.ignoresSafeArea()
        }
    }
}

// MARK: - The Christmas finale card

/// The Christmas card at the end of a 圣诞寻树 walk (`xmCard`): the trees of the night as one card, the badges earned,
/// the prize it can be redeemed for, and save / send / keep.
struct CYXmasFinaleCard: View {
    struct Tile: Identifiable, Equatable {
        let id: String
        let name: String
        var imageURL: URL?
        /// The tile shows story art instead of a photo the team took (`故事插画`).
        var isStoryArt = false
    }

    struct Badge: Identifiable, Equatable {
        let id: Int
        let name: String
        var earned: Bool
    }

    /// `XM_PRIZE` (from the server for the topic): what the card is good for, where, until when, and the claim code.
    struct Prize: Equatable {
        let title: String
        let place: String
        let until: String
        let code: String
    }

    var city: String
    var route: String
    var date: Date
    /// `No.12345`, the card's serial.
    var serial: String
    var tiles: [Tile]
    var badges: [Badge] = []
    var prize: Prize?
    var onSave: () -> Void = {}
    var onShare: () -> Void = {}
    var onDone: () -> Void = {}

    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var tilesIn = 0
    @State private var whole = false
    @State private var prizeIn = false

    /// `xmasgame.css:131-160`.
    static let night = CYRGB(hex: 0x0B1026)
    static let cream = CYRGB(hex: 0xF7F1E3)
    static let tileGround = CYRGB(hex: 0xE9DFC8)
    static let brown = CYRGB(hex: 0x4A3B22)
    static let bronze = CYRGB(hex: 0x9A7A33)
    static let gold = CYRGB(hex: 0xE2B65A)
    static let goldText = CYRGB(hex: 0xF2CC6B)
    static let badgeGround = CYRGB(hex: 0x1A2550)
    static let ink = CYRGB(hex: 0xF4F1EA)

    var body: some View {
        ZStack {
            Self.night.swiftUIColor.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    card
                    if badges.contains(where: \.earned) { badgeRow }
                    if let prize { prizeBlock(prize) }
                    actions
                }
                .frame(maxWidth: 330)
                .padding(.horizontal, 24)
                .padding(.top, 72)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("gameplay.xmas.card.a11y"))
        .task { await play() }
    }

    private var card: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [CYThemeLook.xmasColors.pop.swiftUIColor, CYThemeLook.xmasColors.bg.swiftUIColor],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [Self.wash(0), Self.wash(0.72)], startPoint: .center, endPoint: .bottom)
                Text("gameplay.xmas.merry")
                    .cyText(.pageTitle)
                    .foregroundStyle(Color.white)
                    .padding(.leading, 12)
                    .padding(.bottom, 8)
            }
            .frame(height: 86)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.bottom, 10)
            grid
                .aspectRatio(1, contentMode: .fit)
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "\(city) · \(route)")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(Self.brown.swiftUIColor)
                Spacer(minLength: CYSpacing.sm)
                Text(verbatim: "\(LocaleDisplay.day(date, locale: locale)) · \(serial)")
                    .cyText(.meta, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(Self.bronze.swiftUIColor)
            }
            .padding(.top, 9)
        }
        .padding(EdgeInsets(top: 12, leading: 12, bottom: 10, trailing: 12))
        .background(Self.cream.swiftUIColor, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Self.gold.swiftUIColor, lineWidth: 3)
                .opacity(whole ? 1 : 0)
        )
        .scaleEffect(whole ? 1 : 0.96)
    }

    /// `xmCardImage` rows: five trees → 2 + 3, up to two → one row, up to four → 2 + rest, more → 3 + rest.
    static func rows(_ n: Int) -> [Int] {
        if n <= 0 { return [] }
        if n == 5 { return [2, 3] }
        if n <= 2 { return [n] }
        if n <= 4 { return [2, n - 2] }
        return [3, n - 3]
    }

    private var grid: some View {
        let spec = Self.rows(tiles.count)
        return VStack(spacing: 6) {
            ForEach(Array(spec.enumerated()), id: \.offset) { rowIndex, count in
                let start = spec.prefix(rowIndex).reduce(0, +)
                HStack(spacing: 6) {
                    ForEach(start..<min(start + count, tiles.count), id: \.self) { index in
                        tileView(tiles[index], index: index)
                    }
                }
            }
        }
    }

    private func tileView(_ tile: Tile, index: Int) -> some View {
        ZStack(alignment: .bottomLeading) {
            Self.tileGround.swiftUIColor
            if let url = tile.imageURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Self.tileGround.swiftUIColor
                    }
                }
            } else {
                Image(systemName: "tree")
                    .font(.title2)
                    .foregroundStyle(Self.bronze.swiftUIColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if tile.isStoryArt {
                Text("gameplay.xmas.storyArt")
                    .cyText(.caption)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Self.wash(0.55), in: Capsule())
                    .padding(6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .opacity(index < tilesIn ? 1 : 0)
        .offset(y: index < tilesIn || reduceMotion ? 0 : 18)
        .scaleEffect(index < tilesIn || reduceMotion ? 1 : 0.9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: tile.name))
        .accessibilityAddTraits(.isImage)
    }

    private var badgeRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(badges) { badge in
                VStack(spacing: 4) {
                    Text(verbatim: "✦")
                        .cyText(.label, weight: .bold)
                        .foregroundStyle((badge.earned ? Self.night : Self.goldText).swiftUIColor)
                        .frame(width: 34, height: 34)
                        .background((badge.earned ? Self.gold : Self.badgeGround).swiftUIColor, in: Circle())
                        .overlay(Circle().strokeBorder(Self.gold.swiftUIColor, lineWidth: badge.earned ? 0 : 2))
                        .accessibilityHidden(true)
                    Text(verbatim: badge.name)
                        .cyText(.micro)
                        .foregroundStyle(Self.ink.swiftUIColor.opacity(0.75))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .opacity(badge.earned ? 1 : 0.35)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func prizeBlock(_ prize: Prize) -> some View {
        VStack(spacing: 4) {
            Text("gameplay.xmas.prize.kicker")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(Self.goldText.swiftUIColor.opacity(0.8))
            Text(verbatim: prize.title)
                .cyText(.sheetTitle, weight: .bold)
                .foregroundStyle(Self.goldText.swiftUIColor)
                .multilineTextAlignment(.center)
            Text("gameplay.xmas.prize.where \(prize.place) \(prize.until) \(prize.code)")
                .cyText(.meta)
                .foregroundStyle(Self.goldText.swiftUIColor)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(Self.gold.swiftUIColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Self.gold.swiftUIColor.opacity(0.5), lineWidth: 1))
        .opacity(prizeIn ? 1 : 0)
        .offset(y: prizeIn || reduceMotion ? 0 : 8)
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: 6) {
            HStack(spacing: CYSpacing.sm) {
                CYButton("gameplay.xmas.save", variant: .primary, action: onSave)
                CYButton("gameplay.xmas.share", variant: .secondary, action: onShare)
            }
            CYButton("gameplay.xmas.keep", variant: .text, action: onDone)
        }
    }

    private static func wash(_ alpha: Double) -> Color { CYRGB(hex: 0x0A0C1C).swiftUIColor.opacity(alpha) }

    /// Tiles land one by one (200 + i·160 ms), then the card becomes whole and the prize appears.
    private func play() async {
        if reduceMotion {
            withAnimation(.easeInOut(duration: CYMotion.Duration.quick)) {
                tilesIn = tiles.count; whole = true; prizeIn = true
            }
            return
        }
        try? await Task.sleep(nanoseconds: 200_000_000)
        for index in tiles.indices {
            withAnimation(CYMotion.celebrate) { tilesIn = index + 1 }
            try? await Task.sleep(nanoseconds: 160_000_000)
        }
        withAnimation(CYMotion.celebrate) { whole = true }
        try? await Task.sleep(nanoseconds: 300_000_000)
        withAnimation(.easeOut(duration: 0.4)) { prizeIn = true }
    }
}

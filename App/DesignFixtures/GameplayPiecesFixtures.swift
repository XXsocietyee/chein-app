#if DEBUG
import SwiftUI

/// cloud-1209 gameplay pieces: one fixture per new state, so the lead can screenshot each without a run.
/// The fixtures draw the new pieces directly (they read `prototypeColors`), so they show the prototype look with the
/// `nativeR2.gameplayPieces` flag off too. Add `--uitesting-reduce-motion` for the Reduce Motion take.
///
///   gameplay-palettes                          4 looks × 5 palettes + 圣诞, prototype values and names
///   gameplay-boot-line                         the boot line (white line opens into warm light), replays
///   gameplay-cloud-descent-<style>             cloud descent onto the route map (stardust / paper / survival / cyber / xmas)
///   gameplay-cube-<style>                      the chapter cube, settled (stays on screen)
///   gameplay-opening-<style>                   the whole opening in order: boot line → descent → cube
///   gameplay-reading-<style>                   reading view: hero blend + per-look line entrance, replays
///   gameplay-xmas-knit                         the 圣诞 knitted page with the Fair Isle yoke
///   gameplay-xmas-finale                       the Christmas finale card (5 trees, 2 badges earned, prize)
enum GameplayPiecesFixtures {
    @MainActor static func make(_ name: String) -> AnyView {
        let parts = name.split(separator: "-").map(String.init)
        let styleName = parts.last ?? "stardust"
        let look = Self.look(styleName)
        switch name {
        case "gameplay-palettes": return AnyView(GameplayPaletteGridFixture())
        case "gameplay-boot-line": return AnyView(GameplayBootLineFixture())
        case "gameplay-xmas-knit": return AnyView(GameplayReadingFixture(look: CYThemeLook.xmas))
        case "gameplay-xmas-finale": return AnyView(GameplayXmasFinaleFixture())
        case let n where n.hasPrefix("gameplay-cloud-descent-"):
            return AnyView(GameplayCloudDescentFixture(look: look))
        case let n where n.hasPrefix("gameplay-cube-"):
            return AnyView(GameplayCubeFixture(look: look))
        case let n where n.hasPrefix("gameplay-opening-"):
            return AnyView(GameplayOpeningFixture(look: look))
        case let n where n.hasPrefix("gameplay-reading-"):
            return AnyView(GameplayReadingFixture(look: look))
        default:
            return AnyView(Text(verbatim: "Unknown fixture \(name)"))
        }
    }

    static func look(_ name: String) -> CYThemeLook {
        switch name {
        case "paper": return CYThemeLook(style: .paper, palette: .white)
        case "survival": return CYThemeLook(style: .survival)
        case "cyber": return CYThemeLook(style: .cyber)
        case "xmas": return CYThemeLook.xmas
        default: return CYThemeLook(style: .stardust)
        }
    }

    /// A synthetic walking route in unit space (start, five stops, finish).
    static let route: [CGPoint] = [
        CGPoint(x: 0.18, y: 0.78), CGPoint(x: 0.30, y: 0.64), CGPoint(x: 0.52, y: 0.66), CGPoint(x: 0.62, y: 0.50),
        CGPoint(x: 0.48, y: 0.38), CGPoint(x: 0.66, y: 0.26), CGPoint(x: 0.82, y: 0.20)
    ]
}

/// Every look and palette as a swatch card in its own colours and faces.
private struct GameplayPaletteGridFixture: View {
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: CYSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.xl) {
                ForEach(CYThemeLook.Style.allCases, id: \.self) { style in
                    VStack(alignment: .leading, spacing: CYSpacing.md) {
                        Text(CYThemeLook(style: style).styleTitleKey)
                            .cyText(.sectionTitle)
                        LazyVGrid(columns: columns, spacing: CYSpacing.md) {
                            ForEach(CYThemeLook.prototypePaletteOrder(style), id: \.self) { palette in
                                swatch(CYThemeLook(style: style, palette: palette))
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    Text("gameplay.look.xmas").cyText(.sectionTitle)
                    LazyVGrid(columns: columns, spacing: CYSpacing.md) { swatch(CYThemeLook.xmas) }
                }
            }
            .padding(CYSpacing.pageHorizontal)
        }
        .cyDomainPageBackground()
        .themeDomain(.player)
    }

    private func swatch(_ look: CYThemeLook) -> some View {
        let colors = look.prototypeColors, tokens = look.prototype
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(look.prototypePaletteTitleKey)
                .fontDesign(tokens.displayFace.design)
                .cyText(.cardTitle)
                .foregroundStyle(colors.ink.swiftUIColor)
            Text("gameplay.fixture.sample")
                .fontDesign(tokens.bodyFace.design)
                .cyText(.meta)
                .foregroundStyle(colors.mute.swiftUIColor)
            HStack(spacing: 4) {
                ForEach(Array([colors.a, colors.b, colors.card, colors.pop, colors.ctl, colors.dim].enumerated()), id: \.offset) { _, c in
                    Circle().fill(c.swiftUIColor).frame(width: 16, height: 16)
                }
            }
            Text("gameplay.fixture.option")
                .fontDesign(tokens.gameFace.design)
                .cyText(.label)
                .foregroundStyle(colors.ink.swiftUIColor)
                .padding(.horizontal, CYSpacing.md)
                .padding(.vertical, CYSpacing.sm)
                .background(colors.ctl.swiftUIColor, in: tokens.cardShape(tile: true))
        }
        .padding(CYSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.bg.swiftUIColor, in: tokens.cardShape())
        .overlay(tokens.cardShape().strokeBorder(tokens.line(colors), lineWidth: 1))
        .environment(\.colorScheme, tokens.colorScheme)
    }
}

private struct GameplayBootLineFixture: View {
    @State private var run = 0

    var body: some View {
        ZStack {
            GameplayReadingFixture(look: CYThemeLook(style: .stardust), replays: false)
            CYGameplayBootLine().id(run)
        }
        .overlay(alignment: .bottom) {
            CYButton("gameplay.fixture.replay", variant: .secondary) { run += 1 }
                .padding(CYSpacing.pageHorizontal)
        }
    }
}

private struct GameplayCloudDescentFixture: View {
    let look: CYThemeLook
    @State private var run = 0

    var body: some View {
        CYGameplayCloudDescent(look: look) {
            CYGameplayRouteSketch(look: look, points: GameplayPiecesFixtures.route)
        }
        .id(run)
        .overlay(alignment: .bottom) {
            CYButton("gameplay.fixture.replay", variant: .secondary) { run += 1 }
                .padding(CYSpacing.pageHorizontal)
        }
        .cyThemeLook(look)
    }
}

private struct GameplayCubeFixture: View {
    let look: CYThemeLook

    var body: some View {
        ZStack {
            CYGameplayLookGround(look: look)
            CYGameplayChapterCube(look: look, chapter: 2, title: String(localized: "gameplay.fixture.chapterTitle"), leaves: false)
        }
        .cyThemeLook(look)
    }
}

private struct GameplayOpeningFixture: View {
    let look: CYThemeLook
    @State private var run = 0
    @State private var done = false

    var body: some View {
        ZStack {
            GameplayReadingFixture(look: look, replays: false)
            if !done {
                CYGameplayOpeningSequence(look: look, chapter: 1, chapterTitle: String(localized: "gameplay.fixture.chapterTitle"),
                                          onFinished: { done = true }) {
                    CYGameplayRouteSketch(look: look, points: GameplayPiecesFixtures.route)
                }
                .id(run)
            }
        }
        .overlay(alignment: .bottom) {
            if done {
                CYButton("gameplay.fixture.replay", variant: .secondary) { done = false; run += 1 }
                    .padding(CYSpacing.pageHorizontal)
            }
        }
    }
}

/// The reading view: hero image melted into the page, the chapter title, and paragraphs that enter the look's way.
private struct GameplayReadingFixture: View {
    let look: CYThemeLook
    var replays = true
    @State private var revealed = false
    @State private var run = 0

    private let paragraphs: [LocalizedStringResource] = [
        "gameplay.fixture.para1", "gameplay.fixture.para2", "gameplay.fixture.para3"
    ]

    var body: some View {
        let colors = look.prototypeColors
        ZStack {
            CYGameplayLookGround(look: look)
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.xl) {
                    CYGameplayHeroBlend(look: look, height: 280) {
                        LinearGradient(colors: [colors.a.swiftUIColor, colors.b.swiftUIColor, colors.card.swiftUIColor],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                            .overlay {
                                Image(systemName: look.isXmas ? "tree" : "building.2")
                                    .font(.largeTitle)
                                    .foregroundStyle(colors.bg.swiftUIColor.opacity(0.6))
                            }
                    }
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        Text("gameplay.cube.kicker \(1)")
                            .cyText(.caption)
                            .foregroundStyle(colors.mute.swiftUIColor)
                        Text("gameplay.fixture.chapterTitle")
                            .fontDesign(look.prototype.displayFace.design)
                            .cyText(.pageTitle)
                            .foregroundStyle(colors.ink.swiftUIColor)
                    }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, key in
                        let text = String(localized: key)
                        CYGameplayParagraph(look: look, text: Text(verbatim: text), characters: text.count, revealed: revealed,
                                            speed: index == 0 ? 1 : CYGameplayLineEntrance.laterSpeed(look.style))
                            .padding(.horizontal, CYSpacing.pageHorizontal)
                    }
                    if replays {
                        CYButton("gameplay.fixture.replay", variant: .secondary) {
                            revealed = false
                            run += 1
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(100))
                                revealed = true
                            }
                        }
                        .padding(CYSpacing.pageHorizontal)
                    }
                }
                .id(run)
            }
        }
        .cyThemeLook(look)
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            revealed = true
        }
    }
}

private struct GameplayXmasFinaleFixture: View {
    var body: some View {
        CYXmasFinaleCard(
            city: String(localized: "gameplay.fixture.xmas.city"),
            route: String(localized: "gameplay.fixture.xmas.route"),
            date: Date(timeIntervalSince1970: 1_798_200_000),
            serial: "No.48213",
            tiles: [
                .init(id: "t1", name: String(localized: "gameplay.fixture.xmas.tree1")),
                .init(id: "t2", name: String(localized: "gameplay.fixture.xmas.tree2")),
                .init(id: "t3", name: String(localized: "gameplay.fixture.xmas.tree3"), isStoryArt: true),
                .init(id: "t4", name: String(localized: "gameplay.fixture.xmas.tree4")),
                .init(id: "t5", name: String(localized: "gameplay.fixture.xmas.tree5"), isStoryArt: true)
            ],
            badges: [
                .init(id: 1, name: String(localized: "gameplay.fixture.xmas.badge1"), earned: true),
                .init(id: 2, name: String(localized: "gameplay.fixture.xmas.badge2"), earned: true),
                .init(id: 3, name: String(localized: "gameplay.fixture.xmas.badge3"), earned: false)
            ],
            prize: .init(title: String(localized: "gameplay.fixture.xmas.prize"),
                         place: String(localized: "gameplay.fixture.xmas.place"),
                         until: String(localized: "gameplay.fixture.xmas.until"),
                         code: "K7QM-3XPA")
        )
    }
}
#endif

#if DEBUG
import SwiftUI

/// cloud-1209 gameplay pieces (kept from #235, painted with #151's `CYThemeLook`): one fixture per new state, so the
/// lead can screenshot each without a run. The fixtures draw the pieces directly, so they show with the
/// `nativeR2.gameplayPieces` flag off too. Add `--uitesting-reduce-motion` for the Reduce Motion take.
/// `<style>` is stardust / paper / survival / cyber / xmas (圣诞: #151's knitted page under the pieces).
///
///   gameplay-boot-line                         the boot line (white line opens into warm light), replays
///   gameplay-cloud-descent-<style>             cloud descent onto the route map
///   gameplay-cube-<style>                      the chapter cube, settled (stays on screen)
///   gameplay-opening-<style>                   the whole opening in order: boot line → descent → cube
///   gameplay-reading-<style>                   reading view: hero blend + per-look line entrance, replays
enum GameplayPiecesFixtures {
    @MainActor static func make(_ name: String) -> AnyView {
        let styleName = name.split(separator: "-").last.map(String.init) ?? "stardust"
        let look = Self.look(styleName)
        switch name {
        case "gameplay-boot-line": return AnyView(GameplayBootLineFixture())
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
        // 圣诞 (fixture only): in the app it comes from a 圣诞寻树 topic's server look.
        case "xmas": return CYThemeLook(style: .stardust, palette: .xmas)
        default: return CYThemeLook(style: .stardust)
        }
    }

    /// A synthetic walking route (start, five stops, finish), through the same fitting the reader uses.
    static let route: [CGPoint] = CYGameplayRouteSketch.unitPoints([
        (31.2397, 121.4998), (31.2420, 121.4960), (31.2445, 121.4935), (31.2470, 121.4902),
        (31.2442, 121.4870), (31.2410, 121.4846), (31.2386, 121.4870)
    ])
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
        let colors = look.colors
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
                        CYCJKText.text(String(localized: "gameplay.fixture.chapterTitle"), look: look, role: .reading,
                                       style: .pageTitle)
                            .fontDesign(look.titleDesign)
                            .cyText(.pageTitle)
                            .foregroundStyle(colors.ink.swiftUIColor)
                    }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, key in
                        let text = String(localized: key)
                        CYGameplayParagraph(look: look, string: text, revealed: revealed,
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
#endif

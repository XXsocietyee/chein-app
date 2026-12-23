#if DEBUG
import SRCore
import SRStory
import SwiftUI
import CheinDesign

// 样例只用虚构主题《最后一件失物》。颜色是预览里的近似值，产品里的颜色由 Skins/ 给。
private struct StoryStopGallery: View {
    let skin: StorySkin
    var full = true

    private func stop(_ state: StoryStop.State) -> StoryStop { StoryStop(id: 1, name: "没有签的那一件", state: state) }
    private var map: AnyView {
        AnyView(Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(skin.ink.opacity(0.12)))
            var road = Path()
            road.move(to: CGPoint(x: 0, y: size.height * 0.62)); road.addLine(to: CGPoint(x: size.width, y: size.height * 0.7))
            road.move(to: CGPoint(x: size.width * 0.65, y: 0)); road.addLine(to: CGPoint(x: size.width * 0.65, y: size.height))
            context.stroke(road, with: .color(skin.accent.opacity(0.6)), lineWidth: 10)
        })
    }
    private func card(_ state: StoryStop.State, _ detail: StoryStopDetail = .init(number: 1, walk: "步行约 2 分钟", address: "白塔渡口"),
                      cued: Bool = false, hasMap: Bool = true, distance: String? = "160 米") -> some View {
        StoryStopCard(stop: stop(state), distance: distance, map: hasMap ? map : nil, cued: cued, onOpen: {}, onMap: {}).storyStopDetail(detail)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                card(.open, cued: true)
                card(.arrived, cued: true)
                if full {
                    card(.open, .init(number: 1, address: "白塔渡口", isFar: true))
                    card(.locked("先把上一件送走"))
                    card(.checking)
                    card(.arrived, .init(number: 1, delivery: .waiting))
                    card(.arrived, .init(number: 1, delivery: .failed("")))
                    card(.open, .init(), hasMap: false, distance: nil)
                }
            }
            .padding(16)
        }
        .background(skin.ground)
        .environment(\.storySkin, skin)
    }
}

private extension StorySkin {
    static func sample(_ look: Look) -> StorySkin {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
        switch look {
        case .stardust: return StorySkin(look: look, pal: .standard, ground: c(5, 6, 15), ink: c(243, 239, 230), inkSoft: c(243, 239, 230).opacity(0.62), accent: c(255, 207, 122), isLight: false)
        case .paper: return StorySkin(look: look, pal: .white, ground: c(246, 240, 226), ink: c(43, 36, 28), inkSoft: c(43, 36, 28).opacity(0.7), accent: c(192, 73, 47), isLight: true)
        case .survival: return StorySkin(look: look, pal: .standard, ground: c(12, 19, 23), ink: c(230, 236, 231), inkSoft: c(230, 236, 231).opacity(0.7), accent: c(242, 166, 90), isLight: false)
        case .cyber: return StorySkin(look: look, pal: .standard, ground: c(5, 5, 10), ink: c(232, 248, 255), inkSoft: c(232, 248, 255).opacity(0.65), accent: c(255, 225, 77), isLight: false)
        }
    }
}

#Preview("星尘 · 每种状态") { StoryStopGallery(skin: .sample(.stardust)) }
#Preview("纸本 · 每种状态") { StoryStopGallery(skin: .sample(.paper)) }
#Preview("末世 · 每种状态") { StoryStopGallery(skin: .sample(.survival)) }
#Preview("城市 · 每种状态") { StoryStopGallery(skin: .sample(.cyber)) }
#Preview("最大字号") { StoryStopGallery(skin: .sample(.stardust), full: false).environment(\.dynamicTypeSize, .accessibility5) }

private struct StoryArrivalSample: View {
    @StateObject private var pacer = StoryArrivalPacer()
    @State private var told = false
    @State private var entered = 0
    private let lines = ["架子最下面那一格，有一件东西没有签。", "你把它拿起来，它比看上去要轻。"]
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if told { StoryStopTelling(stopID: 1, lines: lines, pacer: pacer) }
            StoryStopCard(stop: StoryStop(id: 1, name: "没有签的那一件", state: .arrived), distance: nil, map: nil, cued: !told,
                          onOpen: { told = true; pacer.begin(stop: 1, lines: lines) { _ in entered += 1 } }, onMap: {})
            Text(verbatim: "\(entered)").foregroundStyle(.white)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .storyArrivalSkips(pacer)
    }
}
#Preview("到了之后") { StoryArrivalSample() }
#endif

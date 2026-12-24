import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 故事里的图：滑到时从下往上揭开，揭开过不再盖回去；图在框里走得比页面慢一点，框不动。
/// 揭开以前那里什么都没有，露出的是页面自己的底，和网页一样。
/// `revealKey` 在同一局里不变。没下来时空着同样大小的地方，失败了点一下再试。
public struct StoryImageView: View {
    /// 图在页面里的边距（原型 6 / -30 / 34）：左右伸出正文的边距，铺满屏宽。
    public static let above = 6.0, below = 34.0, bleed = 30.0

    private let url: URL?
    private let alt: String
    private let revealKey: String
    /// 正文里的图按原图长宽放全：不裁，在框里也不错动，只揭开。
    private let isWhole: Bool

    @Environment(\.storySkin) private var skin
    @Environment(\.storyImageOpen) private var open
    @Environment(\.cheinLang) private var lang
    @State private var attempt = 0

    /// `aspect` 写 0 就按原图长宽放全；别的一律 4:3，看大图时才露出原图的长宽。
    public init(url: URL?, alt: String, aspect: Double, revealKey: String) {
        self.url = url
        self.alt = alt
        self.revealKey = revealKey
        isWhole = aspect == 0
    }

    public var body: some View {
        if let url {
            CheinAsyncImage(url: url) { phase in
                if let image = phase.image {
                    StoryImageReveals(revealKey: revealKey, label: spoken, isWhole: isWhole, onOpen: opener(url)) {
                        StoryToned(image: image, isWhole: isWhole)
                    }
                } else if phase.error != nil {
                    failed
                } else {
                    Color.clear
                        .aspectRatio(StoryImageReveal.frame, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isImage)
                        .accessibilityLabel(Text(verbatim: spoken))
                }
            }
            .id(attempt)
        } else {
            plate.accessibilityLabel(Text(verbatim: spoken))
        }
    }

    private func opener(_ url: URL) -> (@MainActor (CGRect) -> Void)? {
        guard let open else { return nil }
        let alt = self.alt
        return { frame in open(url, alt, frame) }
    }

    private var spoken: String { alt.isEmpty ? CheinCopy(zh: "图片", en: "Picture").text(lang) : alt }

    private var plate: some View {
        StoryPlate {
            Image(systemName: "photo").font(.title2).foregroundStyle(skin.inkSoft)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
    }

    private var failed: some View {
        Button { attempt += 1 } label: {  // 验收放行 S16：图没下来时的重试，不挡主线
            StoryPlate {
                Image(systemName: "arrow.clockwise").font(.title2.weight(.semibold)).foregroundStyle(skin.ink)
                    .frame(minWidth: 56, minHeight: 56)
                    .background(skin.ink.opacity(0.12), in: Circle())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.storyCard)
        .accessibilityLabel(Text(verbatim: CheinCopy(zh: "图片没有下来，再试一次", en: "Picture did not load. Try again").text(lang)))
        .accessibilityHint(Text(verbatim: alt))
    }
}

/// 没有图、图下不来时的底：和图一样大，图来了不跳。
private struct StoryPlate<Mark: View>: View {
    @ViewBuilder let mark: Mark
    @Environment(\.storySkin) private var skin

    var body: some View {
        StoryPlateFill(ink: skin.ink)
            .aspectRatio(StoryImageReveal.frame, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(StoryImageFrame.shape)
            .overlay { mark }
    }
}

private struct StoryPlateFill: View {
    let ink: Color
    var body: some View {
        LinearGradient(stops: [.init(color: ink.opacity(0.08), location: 0), .init(color: ink.opacity(0.08), location: StoryImageReveal.bottomFade),
                               .init(color: ink.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
    }
}

/// 纸本的图偏一点旧色（原型 sepia(.25) contrast(1.05)），其他三套原样。
private struct StoryToned: View {
    let image: Image
    var isWhole = false
    @Environment(\.storySkin) private var skin

    var body: some View {
        if isWhole {
            // 图自己定多高；纸本的旧色盖在同样大小的上面
            image.resizable().interpolation(.medium).scaledToFit().opacity(skin.look == .paper ? 0 : 1).overlay { if skin.look == .paper { StoryToned(image: image) } }
        } else if skin.look == .paper {
            Canvas { context, size in
                let picture = context.resolve(image), s = picture.size
                guard s.width > 0, s.height > 0 else { return }
                let k = max(size.width / s.width, size.height / s.height), w = s.width * k, h = s.height * k
                context.addFilter(.colorMatrix(Self.old))
                context.draw(picture, in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
            }
        } else {
            Color.clear.overlay { image.resizable().interpolation(.medium).scaledToFill() }.clipped()
        }
    }

    private static let old: ColorMatrix = {
        let a: Float = 0.25, c: Float = 1.05, lift: Float = (1 - 1.05) / 2
        func mix(_ sepia: Float, _ own: Float) -> Float { (sepia * a + own * (1 - a)) * c }
        var m = ColorMatrix()
        m.r1 = mix(0.393, 1); m.r2 = mix(0.769, 0); m.r3 = mix(0.189, 0); m.r5 = lift
        m.g1 = mix(0.349, 0); m.g2 = mix(0.686, 1); m.g3 = mix(0.168, 0); m.g5 = lift
        m.b1 = mix(0.272, 0); m.b2 = mix(0.534, 0); m.b3 = mix(0.131, 1); m.b5 = lift
        return m
    }()
}

/// 图的框：四角 18。
private enum StoryImageFrame {
    static let shape = RoundedRectangle(cornerRadius: StoryImageReveal.corner, style: .circular)
}

/// 揭开的边追着手走。每次滚动都从现在的位置接着追，几段叠起来和网页逐帧算的一样。
private struct StoryImageFollow: CustomAnimation {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let gone = StoryImageReveal.follow(time)
        return gone < 1 ? value.scaled(by: gone) : nil
    }
}

/// 框、揭开的边、慢半拍的图。
struct StoryImageReveals<Picture: View>: View {
    let revealKey: String, label: String
    var isWhole = false
    let onOpen: (@MainActor (CGRect) -> Void)?
    @ViewBuilder let picture: Picture

    @Environment(\.storySkin) private var skin
    @Environment(\.storyStill) private var storyStill
    @Environment(\.storyRevealScope) private var scope
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var live = 0.0
    @State private var spot = Spot()

    /// 框在屏幕哪里、图在框里挪了多少。
    private final class Spot {
        var frame = CGRect.zero, drift = 0.0
        var rest: Task<Void, Never>?
        func picture(_ isWhole: Bool) -> CGRect { isWhole ? frame : StoryPhotoGeometry.picture(in: frame, drift: drift) }
    }

    private var still: Bool { reduceMotion || storyStill || voiceOver }
    private var key: String { scope + "\u{1F}" + revealKey }
    private var progress: Double { still ? 1 : max(live, StoryRevealLedger.shared.images.progress(key)) }

    var body: some View {
        Group {
            if let onOpen {
                Button { onOpen(spot.picture(isWhole)) } label: { frame }.buttonStyle(.storyCard)
            } else {
                frame
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(onOpen == nil ? .isImage : [.isImage, .isButton])
        .accessibilityAction { onOpen?(spot.picture(isWhole)) }
    }

    /// 每动一下重新数；停住了还只翻开一半，就翻满。
    private func settle(_ sight: StoryImageSight, held: Double) {
        spot.rest?.cancel()
        spot.rest = nil
        guard !still, sight.finishes(held: held) else { return }
        let key = self.key
        spot.rest = Task { @MainActor in
            guard (try? await Task.sleep(for: .seconds(StoryImageReveal.rest))) != nil else { return }
            let full = StoryRevealLedger.shared.images.hold(key, 1)
            withAnimation(Animation(StoryImageFollow())) { live = full }
        }
    }

    private var frame: some View {
        let p = progress, still = self.still
        return sized(p, still)
            .clipShape(StoryImageFrame.shape)
            .contentShape(Rectangle())
            .onGeometryChange(for: StoryImageSight.self) { proxy in
                let bounds = proxy.bounds(of: .scrollView)
                return StoryImageSight(top: Double(-(bounds?.minY ?? 0)), height: Double(proxy.size.height), viewport: Double(bounds?.height ?? 0))
            } action: { sight in
                guard sight.height > 0 else { return }
                spot.drift = still || isWhole ? 0 : sight.drift
                let next = StoryRevealLedger.shared.images.hold(key, sight.progress, still: still)
                settle(sight, held: next)
                guard next != live else { return }
                if still { live = next } else { withAnimation(Animation(StoryImageFollow())) { live = next } }
            }
            .onDisappear { spot.rest?.cancel() }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { spot.frame = $0 }
    }

    @ViewBuilder private func sized(_ p: Double, _ still: Bool) -> some View {
        let mask = StoryRevealMask(edge: StoryRevealEdge(look: skin.look), progress: p, fades: !isWhole)
        if isWhole {
            picture.frame(maxWidth: .infinity).mask { mask }
        } else {
            Color.clear
            .aspectRatio(StoryImageReveal.frame, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { box in
                    picture
                        .frame(width: box.size.width, height: box.size.height * StoryImageReveal.pictureScale)
                        .visualEffect { content, proxy in
                            // 直接跟着滚动位置，不经过状态，和页面同一拍。
                            let bounds = still ? nil : proxy.bounds(of: .scrollView)
                            let height = Double(proxy.size.height) / StoryImageReveal.pictureScale
                            let top = -Double(bounds?.minY ?? 0) + (Double(proxy.size.height) - height) / 2
                            let drift = bounds.map { StoryImageSight(top: top, height: height, viewport: Double($0.height)).drift } ?? 0
                            return content.offset(y: drift * height)
                        }
                        .position(x: box.size.width / 2, y: box.size.height / 2)
                }
                .clipped()
                .mask { mask }
            }
        }
    }
}

/// 四种揭开的边，加上图下沿那段渐隐。这里的黑只当遮罩用，不会显示出来。
private struct StoryRevealMask: View, Animatable {
    let edge: StoryRevealEdge
    var progress: Double
    /// 下沿化进页面里。放全的图不化，底下可能有字。
    var fades = true

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, p = progress
            // 先画下沿渐隐，再用揭开的形状去裁。
            context.clip(to: opened(w, h, p))
            if edge == .soft, p < 1 {
                let g = StoryImageReveal.soft(p)
                context.clipToLayer { layer in
                    layer.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(
                        Gradient(colors: [.black, .black.opacity(0)]), startPoint: CGPoint(x: 0, y: h * (1 - g.solid)), endPoint: CGPoint(x: 0, y: h * (1 - g.clear))))  // 验收放行 S04：遮罩，黑色不会显示
                }
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(
                Gradient(colors: [.black, .black.opacity(fades ? 0 : 1)]), startPoint: CGPoint(x: 0, y: h * StoryImageReveal.bottomFade), endPoint: CGPoint(x: 0, y: h)))  // 验收放行 S04：遮罩，黑色不会显示
        }
    }

    private func opened(_ w: CGFloat, _ h: CGFloat, _ p: Double) -> Path {
        let all = Path(CGRect(x: 0, y: 0, width: w, height: h))
        guard p < 1 else { return all }
        switch edge {
        case .soft: return all
        case .flat:
            let up = h * StoryImageReveal.flat(p)
            return Path(CGRect(x: 0, y: h - up, width: w, height: up))
        case .melt:
            let line = StoryImageReveal.melt(p)
            var path = Path()
            path.move(to: CGPoint(x: 0, y: h))
            for (i, up) in line.enumerated() { path.addLine(to: CGPoint(x: w * CGFloat(i) / CGFloat(line.count - 1), y: h * (1 - up))) }
            path.addLine(to: CGPoint(x: w, y: h))
            path.closeSubpath()
            return path
        case .slat:
            var path = Path()
            for s in StoryImageReveal.slat(p) where s.upperBound > s.lowerBound {
                path.addRect(CGRect(x: 0, y: h * (1 - s.upperBound), width: w, height: h * (s.upperBound - s.lowerBound)))
            }
            return path
        }
    }
}

#if DEBUG
private struct StoryImageSampler: View {
    let look: Look
    var still = false

    var body: some View {
        let skin = StorySkin(look, look == .paper ? .white : .standard)
        ScrollView {
            VStack(spacing: StoryImageView.below) {
                Color.clear.frame(height: 640)
                StoryImageReveals(revealKey: "柜台", label: "失物柜台上的一只旧箱子", onOpen: nil) {
                    LinearGradient(colors: [.orange, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .overlay { Image(systemName: "suitcase.fill").font(.system(size: 90)) }
                }
                StoryImageView(url: nil, alt: "还没有图", aspect: 4.0 / 3, revealKey: "空")
                StoryImageView(url: URL(fileURLWithPath: "/没有这张图.jpg"), alt: "下不来的图", aspect: 1.6, revealKey: "坏")
                Color.clear.frame(height: 700)
            }
        }
        .background(skin.ground)
        .environment(\.storySkin, skin)
        .environment(\.storyStill, still)
        .environment(\.storyRevealScope, "图-\(look)")
    }
}

#Preview("揭开 星尘") { StoryImageSampler(look: .stardust) }
#Preview("揭开 纸本") { StoryImageSampler(look: .paper) }
#Preview("揭开 末世") { StoryImageSampler(look: .survival) }
#Preview("揭开 城市") { StoryImageSampler(look: .cyber) }
#Preview("揭开 减弱动态") { StoryImageSampler(look: .cyber, still: true) }
#Preview("揭开 最大字号") { StoryImageSampler(look: .paper).environment(\.dynamicTypeSize, .accessibility5) }
#endif

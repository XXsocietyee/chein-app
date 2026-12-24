import SRCore
import SRStory
import SwiftUI
import CheinAssets
import CheinDesign

/// 看大图。铺在整页最上面一层，一直挂着：`isPresented` 变 true 时从图片原来的位置长出来，关掉时收回去，收完才写回 false。
/// 原来的位置用 `.storyPhotoOrigin(rect)` 给（`.global` 坐标，正文里的图用 `.storyPhotoFrame { }` 量）；没给就淡入淡出。
public struct StoryLightbox: View {
    private let url: URL
    private let alt: String
    @Binding private var isPresented: Bool

    @Environment(\.storyPhotoOrigin) private var origin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var stage = StoryPhotoStage()
    /// 0 在原来的位置，1 停好。
    @State private var grow: CGFloat = 0
    /// 背景的浓淡。
    @State private var shade: Double = 0
    /// 说明和关闭按钮晚一点出来：说明的浓淡、说明从下面 8 走上来多少、按钮的浓淡。
    @State private var words: Double = 0
    @State private var rise: CGFloat = 0
    @State private var cross: Double = 0
    @ScaledMetric(relativeTo: .callout) private var captionSize: CGFloat = 16
    @State private var aspect: CGFloat?
    @State private var attempt = 0
    @State private var captionHeight: CGFloat = 0
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var pull: CGSize = .zero
    @State private var pinchBase: (zoom: CGFloat, pan: CGSize)?
    @State private var panBase: CGSize?

    public init(url: URL, alt: String, isPresented: Binding<Bool>) {
        self.url = url; self.alt = alt; _isPresented = isPresented
    }

    public var body: some View {
        // 外层量安全区，里层铺满整屏。
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            GeometryReader { geo in
                if stage.isVisible { layers(geo, insets: insets) }
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(stage.isLive)
        .onChange(of: isPresented, initial: true) { _, now in now ? open() : close() }
        .onChange(of: url) { _, _ in aspect = nil; attempt = 0; zoom = 1; pan = .zero }
    }

    // MARK: 层

    private func layers(_ geo: GeometryProxy, insets: EdgeInsets) -> some View {
        let frame = geo.frame(in: .global)
        let source = origin.map { $0.offsetBy(dx: -frame.minX, dy: -frame.minY) }
        var ratio: CGFloat = 1.5
        if let aspect { ratio = aspect } else if let source, source.height > 1 { ratio = source.width / source.height }
        let limit = geo.size.height * 0.28
        let rest = StoryPhotoGeometry.rest(aspect: ratio, caption: alt.isEmpty ? 0 : min(captionHeight, limit), in: geo.size,
                                           safeTop: insets.top, safeBottom: insets.bottom)
        let target = rest.picture
        let flight = reduceMotion ? nil : StoryPhotoGeometry.flight(from: source, to: target, in: geo.size)
        let fly = (flight ?? StoryPhotoGeometry.Flight(scale: 1, dx: 0, dy: 0)).at(grow)
        let dim = 1 - 0.6 * StoryPhotoGeometry.pullProgress(pull.height)
        let shrink = reduceMotion ? 1 : 1 - 0.25 * StoryPhotoGeometry.pullProgress(pull.height)
        return ZStack(alignment: .top) {
            StoryPaint.dark.opacity((reduceTransparency ? 1 : 0.86) * shade * dim)
            photo(target.size)
                .scaleEffect(fly.scale * zoom * shrink)
                .offset(x: fly.dx + pan.width + pull.width, y: fly.dy + pan.height + pull.height)
                .opacity(flight == nil ? shade : 1)
                .position(x: target.midX, y: target.midY)
            if !alt.isEmpty {
                caption(limit: limit)
                    .padding(.top, rest.captionTop)
                    .offset(y: reduceMotion ? 0 : 8 * (1 - rise))
                    .opacity(zoom > 1.01 ? 0 : words * dim)
                    .allowsHitTesting(captionHeight > limit && zoom <= 1.01)
            }
            HStack {
                Spacer()
                closeButton
            }
            .padding(.top, max(16, insets.top - 1))
            .padding(.trailing, 16)
            .opacity(cross * dim)
        }
        .contentShape(Rectangle())
        .onTapGesture { close() }  // 验收放行 S16：看图是附带的，没有要做的事
        .gesture(drag(target.size, in: geo.size).simultaneously(with: pinch(target, in: geo.size)))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
    }

    /// 按两倍大小取图再缩回来，放大时不糊。
    private func photo(_ size: CGSize) -> some View {
        CheinAsyncImage(url: url) { phase in
            ZStack {
                if let image = phase.image {
                    image.resizable().scaledToFit()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height > 0 ? $0.size.width / $0.size.height : 0 } action: { ratio in
                            if ratio > 0, abs((aspect ?? 0) - ratio) > 0.01 { aspect = ratio }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(alt.isEmpty ? StoryPhotoCopy.picture.text(lang) : alt))
                        .accessibilityAddTraits(.isImage)
                        .accessibilityZoomAction { action in
                            withAnimation(motion) {
                                zoom = StoryPhotoGeometry.settledZoom(action.direction == .zoomIn ? zoom * 1.5 : zoom / 1.5)
                                pan = .zero
                            }
                        }
                } else {
                    StoryPaint.light.opacity(0.08)
                    Group {
                        if phase.error != nil { retry } else { waiting }
                    }
                    .scaleEffect(2)
                }
            }
            .frame(width: size.width * 2, height: size.height * 2)
        }
        .id(attempt)
        .scaleEffect(0.5)
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: StoryPhotoGeometry.radius, style: .circular))
        .shadow(color: StoryPaint.dark.opacity(0.6), radius: 40, y: 30)
    }

    @ViewBuilder private var waiting: some View {
        if reduceMotion {
            Image(systemName: "hourglass").foregroundStyle(StoryPaint.light).accessibilityLabel(Text(StoryPhotoCopy.loading.text(lang)))
        } else {
            ProgressView().tint(StoryPaint.light).accessibilityLabel(Text(StoryPhotoCopy.loading.text(lang)))
        }
    }

    private var retry: some View {
        Button { attempt += 1 } label: {
            Label(StoryPhotoCopy.retry.text(lang), systemImage: "arrow.clockwise")
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(StoryPaint.dark)
                .padding(.horizontal, 18)
                .frame(minWidth: StoryStopLayout.minimumHit, minHeight: StoryStopLayout.minimumHit)
                .background(StoryPaint.light, in: Capsule())
        }
        .buttonStyle(.storyPress)
    }

    /// 说明很长、字号很大时可以自己滚，不挤掉图。
    private func caption(limit: CGFloat) -> some View {
        ScrollView {
            Text(alt)
                .font(.system(size: captionSize, weight: .medium))
                .lineSpacing(captionSize * 0.5)
                .padding(.vertical, captionSize * 0.25)
                .foregroundStyle(StoryPaint.caption)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 330)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 }
                .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(captionHeight, limit))
        .accessibilityHidden(true) // 图上已经念过
    }

    private var closeButton: some View {
        Button { close() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))  // 验收放行 S10：44 点圆里的叉号
                .foregroundStyle(StoryPaint.light)
                .frame(width: StoryStopLayout.minimumHit, height: StoryStopLayout.minimumHit)
                .background { Circle().fill(reduceTransparency ? StoryPaint.lampButton : StoryPaint.light.opacity(0.16)) }
        }
        .buttonStyle(.storyPress)
        .accessibilityLabel(Text(StoryPhotoCopy.close.text(lang)))
    }

    // MARK: 开关

    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.sheet }

    /// 网页不写曲线时的那一条。
    private static func ease(_ seconds: Double) -> Animation { .timingCurve(0.25, 0.1, 0.25, 1, duration: seconds) }

    private func open() {
        guard let turn = stage.open() else { return }
        zoom = 1; pan = .zero; pull = .zero; pinchBase = nil; panBase = nil
        if reduceMotion { grow = 1 }
        // 先在原来的位置画一帧，再长出来。
        Task { @MainActor in
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.2)) { shade = 1; words = 1; rise = 1; cross = 1 }
            } else {
                withAnimation(Self.ease(0.32)) { shade = 1 }
                withAnimation(Self.ease(0.3).delay(0.15)) { cross = 1 }
                withAnimation(Self.ease(0.35).delay(0.22)) { words = 1 }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45).delay(0.22)) { rise = 1 }
            }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .interpolatingSpring(stiffness: 230, damping: 20),
                          completionCriteria: .logicallyComplete) { grow = 1 } completion: { _ = stage.finish(turn) }
        }
    }

    private func close() {
        guard let turn = stage.close() else { return }
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            shade = 0; words = 0; cross = 0; zoom = 1; pan = .zero; pull = .zero
            if !reduceMotion { grow = 0 }
        } completion: {
            guard stage.finish(turn) else { return }
            grow = 0; rise = 0
            if isPresented { isPresented = false }
        }
    }

    // MARK: 手势

    private func pinch(_ target: CGRect, in container: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                guard stage.isLive else { return }
                let base = pinchBase ?? (zoom, pan)
                if pinchBase == nil { pinchBase = base; panBase = nil; pull = .zero }
                let next = StoryPhotoGeometry.liveZoom(base.zoom * value.magnification)
                let anchor = CGPoint(x: value.startLocation.x - target.midX, y: value.startLocation.y - target.midY)
                pan = StoryPhotoGeometry.pan(base.pan, zoomingFrom: base.zoom, to: next, about: anchor)
                zoom = next
            }
            .onEnded { _ in
                pinchBase = nil
                guard stage.isLive else { return }
                settle(target.size, in: container)
            }
    }

    private func drag(_ size: CGSize, in container: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard stage.isLive, pinchBase == nil else { return }
                if zoom > 1.01 {
                    let base = panBase ?? pan
                    if panBase == nil { panBase = base }
                    pan = CGSize(width: base.width + value.translation.width, height: base.height + value.translation.height)
                } else {
                    pull = StoryPhotoGeometry.pull(value.translation)
                }
            }
            .onEnded { value in
                let panned = panBase != nil
                panBase = nil
                guard stage.isLive, pinchBase == nil else { return }
                if !panned, zoom <= 1.01, pull != .zero,
                   StoryPhotoGeometry.dismisses(translation: value.translation, predicted: value.predictedEndTranslation) {
                    close()
                } else {
                    settle(size, in: container)
                }
            }
    }

    private func settle(_ size: CGSize, in container: CGSize) {
        withAnimation(motion) {
            zoom = StoryPhotoGeometry.settledZoom(zoom)
            pan = StoryPhotoGeometry.settledPan(pan, size: size, zoom: zoom, in: container)
            pull = .zero
        }
    }
}

private enum StoryPhotoCopy {
    static let picture = CheinCopy(zh: "图片", en: "Picture")
    static let loading = CheinCopy(zh: "图片正在加载", en: "Loading picture")
    static let retry = CheinCopy(zh: "再试一次", en: "Try again")
    static let close = CheinCopy(zh: "关闭", en: "Close")
}

// MARK: 原来的位置

private struct StoryPhotoOriginKey: EnvironmentKey { static let defaultValue: CGRect? = nil }

extension EnvironmentValues {
    var storyPhotoOrigin: CGRect? {
        get { self[StoryPhotoOriginKey.self] }
        set { self[StoryPhotoOriginKey.self] = newValue }
    }
}

public extension View {
    /// 加在 `StoryLightbox` 上：正文里那张图现在的位置，`.global` 坐标。
    func storyPhotoOrigin(_ rect: CGRect?) -> some View { environment(\.storyPhotoOrigin, rect) }

    /// 加在正文里的图上：位置变了就告诉页面。
    func storyPhotoFrame(_ report: @escaping (CGRect) -> Void) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { report($0) }
    }
}

#if DEBUG
private struct StoryLightboxSample: View {
    @State private var shown = false
    @State private var rect: CGRect?
    // 预览里没有真图：这个地址取不到，看到的是等待和重试。
    private let url = URL(string: "https://example.invalid/radio.jpg")!
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Button { shown = true } label: { Color.gray.frame(width: 300, height: 190) }
                .storyPhotoFrame { rect = $0 }
        }
        .overlay { StoryLightbox(url: url, alt: "柜台上的旧收音机", isPresented: $shown).storyPhotoOrigin(rect) }
    }
}
#Preview("看大图") { StoryLightboxSample() }
#endif

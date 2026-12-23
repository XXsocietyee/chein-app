import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 离开前问的那一句。默认的话和 L19Copy.leaveRunTitle / leaveMessage 一样；主机可以换。
public struct StoryLeaveCopy: Sendable {
    public var title: CheinCopy, message: CheinCopy, leave: CheinCopy, stay: CheinCopy
    public init(title: CheinCopy, message: CheinCopy, leave: CheinCopy, stay: CheinCopy) {
        self.title = title; self.message = message; self.leave = leave; self.stay = stay
    }

    public static let standard = StoryLeaveCopy(
        title: CheinCopy(zh: "离开这一局？", en: "Leave this run?"),
        message: CheinCopy(zh: "进度会保存在这一站，回来时从这里继续。", en: "Progress stays at this stop. You continue from here next time."),
        leave: CheinCopy(zh: "离开", en: "Leave"),
        stay: CheinCopy(zh: "取消", en: "Cancel"))
}

/// 故事页的顶栏：左边返回，中间标题（点开是游玩菜单），右边三个数。没有掷骰时右边什么都没有。
/// 页面用 `.safeAreaInset(edge: .top, spacing: 0) { StoryBarView(…) }` 放它：它在安全区里面，不进灵动岛。
public struct StoryBarView: View {
    private let title: String, snapshot: StoryRunSnapshot, dragging: Bool, copy: StoryLeaveCopy, onBack: (() -> Void)?, asked: Bool, bare: Bool
    private let onEvent: (StoryEvent) -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .subheadline) private var scale: CGFloat = 1
    @Environment(\.storyBagLanded) private var landed
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var asking = false
    @State private var left = false

    /// `asked`：题开着。标题和菜单入口收掉，那一行让给题的「提示」。`bare`：返回钮不要底。
    public init(title: String, snapshot: StoryRunSnapshot, dragging: Bool, leave: StoryLeaveCopy = .standard, onBack: (() -> Void)? = nil, asked: Bool = false, bare: Bool = false, onEvent: @escaping (StoryEvent) -> Void) {
        self.title = title; self.snapshot = snapshot; self.dragging = dragging; self.copy = leave; self.onBack = onBack; self.asked = asked; self.bare = bare; self.onEvent = onEvent
    }

    /// 震动表（SRCore 的 FeelCue）里的名字。
    private static let tap = "tap"

    private var layout: StoryBarLayout { StoryBarLayout(scale: scale) }

    public var body: some View {
        HStack(spacing: StoryBarLayout.gap) {
            back
            if asked {
                Spacer(minLength: 0)
            } else {
                menu.frame(maxWidth: .infinity, alignment: .leading).transition(.opacity)
            }
            if let vitals = snapshot.vitals {
                StoryVitalsView(vitals: vitals, layout: layout).layoutPriority(1)
            }
        }
        .padding(.horizontal, StoryBarLayout.side)
        .padding(.top, StoryBarLayout.above)
        .padding(.bottom, StoryBarLayout.below)
        .animation(still ? nil : .easeOut(duration: 0.25), value: asked)
        .alert(copy.title.text(lang), isPresented: $asking) {
            Button(copy.leave.text(lang), role: .destructive) { go() }
            Button(copy.stay.text(lang), role: .cancel) {}
        } message: {
            Text(copy.message.text(lang))
        }
        .onAppear { left = false }
        .modifier(StoryBarPage(edge: onBack != nil && !dragging ? .leave : StoryLeave.edge(snapshot, dragging: dragging), onSwipe: tryLeave))
    }

    private var back: some View {
        Button { tryLeave() } label: {
            StoryBackMark(face: StoryBackFace(look: skin.look, palette: skin.pal), ink: skin.ink, bare: bare)
                .frame(width: StoryBarLayout.hit, height: StoryBarLayout.hit)
                .contentShape(Rectangle())
        }
        .buttonStyle(StoryBarPress())
        .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer()
        #endif
        .accessibilityIdentifier("nav.back")
    }

    /// 标题就是菜单的入口。太窄时只留图标，入口不会没有。
    private var menu: some View {
        ViewThatFits(in: .horizontal) {
            if !title.isEmpty {
                menuButton(plain: true) {
                    HStack(spacing: 4) {
                        Text(title).font(.system(size: layout.titleSize, weight: .bold)).lineLimit(1).truncationMode(.tail)
                        Image(systemName: "chevron.down").font(.system(size: layout.titleSize * 0.7, weight: .bold)).foregroundStyle(skin.inkSoft)
                    }
                }
                .frame(minWidth: StoryBarLayout.titleLeast, idealWidth: StoryBarLayout.titleLeast, maxWidth: .infinity, alignment: .leading)
            }
            menuButton { Image(systemName: "ellipsis").font(.system(size: layout.fontSize, weight: .bold)) }
        }
    }

    /// `plain`：网页的标题就是一行字，后面不垫东西。
    private func menuButton<Label: View>(plain: Bool = false, @ViewBuilder _ label: () -> Label) -> some View {
        let face = label()
        return Button {
            onEvent(.feel(Self.tap))
            onEvent(.openMenu)
        } label: {
            face
                .foregroundStyle(skin.ink)
                .frame(minWidth: StoryBarLayout.hit, minHeight: StoryBarLayout.hit)
                .background { if !plain { Color.clear.modifier(StoryBarGlass(shape: Capsule(), touch: true)) } }
                .contentShape(Capsule())
        }
        .buttonStyle(StoryBarPress())
        .accessibilityLabel(Text(title.isEmpty ? menuName : title + (lang == .en ? ", " : "，") + menuName))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { SwiftUI.Label(title.isEmpty ? menuName : title, systemImage: "ellipsis") }
        #endif
        .accessibilityIdentifier("story.bar.menu")
        .background { GeometryReader { Color.clear.preference(key: StoryBagSpotKey.self, value: $0.frame(in: .global)) } }
        .storyBagBump(landed)
    }

    private var menuName: String { CheinCopy(zh: "菜单", en: "Menu").text(lang) }

    private func tryLeave() {
        guard !asking, !left else { return }
        if let onBack {
            onEvent(.feel(Self.tap))
            onBack()
        } else if StoryLeave.asks(snapshot) {
            onEvent(.feel(Self.tap))
            asking = true
        } else {
            onEvent(.feel(Self.tap))
            go()
        }
    }

    /// 只发一次，主机不会退两层。
    private func go() {
        guard !left else { return }
        left = true
        onEvent(.leave)
    }
}

/// 这一页自己管返回：系统的栏和系统的边缘返回都关掉，外壳的边缘滑动也让开（CheinInnerNavigation）。
private struct StoryBarPage: ViewModifier {
    let edge: StoryLeave.Edge
    let onSwipe: () -> Void

    func body(content: Content) -> some View {
        content
            .background { Color.clear.preference(key: CheinInnerNavigation.self, value: true) }
            .navigationBarBackButtonHidden(true)
            .cheinSystemSwipeBack(false)
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            .background(StoryEdgeSwipe(enabled: edge != .off, onSwipe: onSwipe).frame(width: 0, height: 0).accessibilityHidden(true))
            #endif
    }
}

/// 液态玻璃；iOS 26 以前用材质加一层主题底色；「降低透明度」时是实底。
struct StoryBarGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    var touch = false
    var edge: Color?
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        surface(content)
            .overlay { shape.strokeBorder(edge ?? skin.ink.opacity(0.10), lineWidth: edge == nil ? 0.5 : 1.5).allowsHitTesting(false) }
            .environment(\.colorScheme, skin.isLight ? .light : .dark)
    }

    @ViewBuilder private func surface(_ content: Content) -> some View {
        if solid {
            content.background(skin.ground, in: shape)
        } else if #available(iOS 26.0, macOS 26.0, *) {
            content.glassEffect(.regular.tint(skin.ground.opacity(0.4)).interactive(touch), in: shape)
        } else {
            content.background { shape.fill(.ultraThinMaterial).overlay(shape.fill(skin.ground.opacity(0.55))) }
        }
    }
}

private struct StoryBarPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !still ? 0.94 : 1)
            .animation(still ? nil : CheinMotion.press, value: configuration.isPressed)
    }
}

#if DEBUG
private struct StoryBarSample: View {
    @State var run: StoryRunSnapshot
    @GestureState private var held = false
    @StateObject private var edge = StoryEdgeGuard()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Button("生命 −1") { run.vitals?.hp = max(0, (run.vitals?.hp ?? 0) - 1) }
                Button("生命 +2") { run.vitals?.hp = min(5, (run.vitals?.hp ?? 0) + 2) }
                Button("体力 −1") { run.vitals?.sta = max(0, (run.vitals?.sta ?? 0) - 1) }
                Button("幸运 +1") { run.vitals?.luck = min(5, (run.vitals?.luck ?? 0) + 1) }
                Button("幸运烧光") { run.vitals?.luck = 0 }
                Circle().fill(held ? .orange : .gray).frame(width: 72, height: 72)
                    .gesture(DragGesture(minimumDistance: 0).updating($held) { _, now, _ in now = true })
                    .storyHoldsEdge(held)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 80)
        }
        .background(Color.black)
        .safeAreaInset(edge: .top, spacing: 0) {
            StoryBarView(title: "最后一件失物", snapshot: run, dragging: edge.isLocked) { print($0) }
        }
        .environment(\.storyEdgeGuard, edge)
        .onDisappear { edge.releaseAll() }
    }
}

private let storyBarRoll = DieResult(shown: 15, need: 11, ok: true, lucky: false)

#Preview("进行中") { StoryBarSample(run: StoryRunSnapshot(vitals: RunStats(hp: 3, sta: 8, luck: 2), start: storyBarRoll)) }
#Preview("只剩一颗心") { StoryBarSample(run: StoryRunSnapshot(vitals: RunStats(hp: 1, sta: 2, luck: 0), start: storyBarRoll)) }
#Preview("幸运满 5，最大字号") {
    StoryBarSample(run: StoryRunSnapshot(vitals: RunStats(hp: 5, sta: 10, luck: 5), start: storyBarRoll))
        .environment(\.dynamicTypeSize, .accessibility5)
}
#Preview("没有掷骰") { StoryBarSample(run: StoryRunSnapshot(vitals: nil)) }
#endif

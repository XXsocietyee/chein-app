import CheinDesign
import SRCore
import SRSkins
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

/// 故事页的顶栏：上面一行返回和标题，下面一排罗盘、进度、背包、宠物、「…」。菜单由「…」打开。
/// 生命、体力、幸运不在这里：网页的故事页平时不画，变的那一刻由主机那层 `SRFeelOverlay` 画一排再收走。
/// 页面用 `.safeAreaInset(edge: .top, spacing: 0) { StoryBarView(…) }` 放它：它在安全区里面，不进灵动岛。
public struct StoryBarView: View {
    private let title: String, snapshot: StoryRunSnapshot, dragging: Bool, copy: StoryLeaveCopy, onBack: (() -> Void)?, asked: Bool, bare: Bool, hud: StoryHud
    private let onEvent: (StoryEvent) -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .subheadline) private var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var asking = false
    @State private var left = false
    /// 玩家把罗盘点开了；换章、换站、题开着都不关。没有坐标时先画成罗盘。
    @State private var isRadarOpen = false
    @State private var isRadarShown = false
    @Environment(\.scenePhase) private var scene

    /// `asked`：题开着、宠物那一面开着、整屏盖着。标题和下面一排收掉，也不接手指，只剩返回。`bare`：返回钮不要底。
    /// `hud`：下面一排画什么；不给就只有「…」。
    public init(title: String, snapshot: StoryRunSnapshot, dragging: Bool, leave: StoryLeaveCopy = .standard, onBack: (() -> Void)? = nil, asked: Bool = false, bare: Bool = false, hud: StoryHud = StoryHud(), onEvent: @escaping (StoryEvent) -> Void) {
        self.title = title; self.snapshot = snapshot; self.dragging = dragging; self.copy = leave; self.onBack = onBack; self.asked = asked; self.bare = bare; self.hud = hud; self.onEvent = onEvent
    }

    /// 震动表（SRCore 的 FeelCue）里的名字。
    private static let tap = "tap"

    private var layout: StoryBarLayout { StoryBarLayout(scale: scale) }

    public var body: some View {
        VStack(alignment: .leading, spacing: StoryHudLayout.below - StoryBarLayout.hit + 1) {
            HStack(spacing: 0) {
                back
                name
                    .modifier(StoryBarStepAside(isAside: isRadarShown))
                    .modifier(StoryBarAway(isAway: asked))
            }
            // 看得见的返回钮是 42，点得到的是 44，两边各多 1
            .padding(.leading, StoryBackFace.left - 1)
            .padding(.trailing, StoryBarLayout.side)
            StoryHudRow(hud: hud, layout: StoryHudLayout(scale: scale), isPaused: asked || scene != .active, isRadarOpen: $isRadarOpen, isRadarShown: $isRadarShown, onEvent: onEvent)
                .modifier(StoryBarAway(isAway: asked))
        }
        .padding(.top, StoryBackFace.top - 1)
        .background(alignment: .top) { if !bare, let shade = StoryBarShade(skin) { shade } }
        .animation(still ? nil : .easeOut(duration: 0.22), value: asked)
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

    /// 「主题 · 章名」，只是一行字。
    private var name: some View {
        Text(title)
            .font(.system(size: layout.titleSize, weight: .bold))
            .foregroundStyle(skin.ink)
            .modifier(StoryBarTitleShadow(isOn: StoryBarShade.shows(skin)))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.leading, StoryBarLayout.titleGap)
            .frame(maxWidth: .infinity, minHeight: StoryBarLayout.hit, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHidden(title.isEmpty)
            #if os(iOS)
            .accessibilityShowsLargeContentViewer()
            #endif
    }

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

/// 收起来：看不见、点不到、旁白也不念。
private struct StoryBarAway: ViewModifier {
    let isAway: Bool
    func body(content: Content) -> some View {
        content.opacity(isAway ? 0 : 1).allowsHitTesting(!isAway).accessibilityHidden(isAway)
    }
}

/// 雷达开着：标题往上让 8，淡掉。
private struct StoryBarStepAside: ViewModifier {
    let isAside: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .opacity(isAside ? 0 : 1)
            .animation(still ? nil : .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.25), value: isAside)
            .offset(y: isAside ? -8 : 0)
            .animation(still ? nil : .timingCurve(0.3, 0.7, 0.3, 1, duration: 0.35), value: isAside)
            .accessibilityHidden(isAside)
    }
}

/// 末世的天亮，网页在顶上压一条：屏幕顶到返回钮下面 15，深色 .55 淡到没有。白的那种配色不压。
private struct StoryBarShade: View {
    init?(_ skin: StorySkin) { guard Self.shows(skin) else { return nil } }
    static func shows(_ skin: StorySkin) -> Bool { skin.look == .survival && skin.pal != .white }
    var body: some View {
        LinearGradient(colors: [Color(RGBA(0x080E18, 0.55)), Color(RGBA(0x080E18, 0))], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .top)
            .frame(height: StoryBackFace.top + StoryBackFace.size + 15)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct StoryBarTitleShadow: ViewModifier {
    let isOn: Bool
    func body(content: Content) -> some View {
        content
            .shadow(color: Color(RGBA(0x060C16, isOn ? 0.85 : 0)), radius: 1, y: 1)
            .shadow(color: Color(RGBA(0x060C16, isOn ? 0.75 : 0)), radius: 5)
            .shadow(color: Color(RGBA(0x060C16, isOn ? 0.5 : 0)), radius: 12)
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

struct StoryBarPress: ButtonStyle {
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
    var asked = false
    @GestureState private var held = false
    @StateObject private var edge = StoryEdgeGuard()

    var body: some View {
        ScrollView {
            Circle().fill(held ? .orange : .gray).frame(width: 72, height: 72)
                .gesture(DragGesture(minimumDistance: 0).updating($held) { _, now, _ in now = true })
                .storyHoldsEdge(held)
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
        }
        .background(Color.black)
        .safeAreaInset(edge: .top, spacing: 0) {
            StoryBarView(title: "最后一件失物 · 失物柜台", snapshot: StoryRunSnapshot(vitals: RunStats(hp: 3, sta: 8, luck: 2)), dragging: edge.isLocked, asked: asked) { print($0) }
        }
        .environment(\.storyEdgeGuard, edge)
        .onDisappear { edge.releaseAll() }
    }
}

#Preview("只有菜单") { StoryBarSample() }
#Preview("题开着") { StoryBarSample(asked: true) }
#Preview("最大字号") { StoryBarSample().environment(\.dynamicTypeSize, .accessibility5) }
#endif

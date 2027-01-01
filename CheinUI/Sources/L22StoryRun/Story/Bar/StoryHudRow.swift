import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 顶栏下面那一排要的东西。没有的就不画。
public struct StoryHud {
    struct Nav {
        var label: StoryHudLabel?
        /// 下一站在手机正前方的哪边。只在罗盘里问，朝向变了只重画罗盘。
        var bearing: () -> Double?
        var onMap: () -> Void
        /// 下一站是全程的第几站，写在雷达的针上。
        var number: Int?
        /// 小雷达要的坐标。只在罗盘里问，和朝向一样。
        var radar: () -> StoryRadarSpot? = { nil }
        /// 点雷达出导航卡，带上雷达那个圆在屏幕哪里。没有这张卡是 nil，走 `onMap`。
        var onSheet: ((CGRect) -> Void)?
        /// 卡关掉一次加一，旁白的焦点回到雷达。
        var returns = 0
    }
    var nav: Nav?
    var progress: StoryHudProgress?
    var showChapters: (() -> Void)?
    /// 背包里几件；nil 是没有背包。
    var bag: Int?
    var onBag: () -> Void = {}
    var pet: Pet?
    var onPet: () -> Void = {}
    /// 一行放不下，进度挪到按钮下面。
    var isStacked = false
    /// 雷达开着时放不放得下。
    var isStackedByRadar = false

    public init() {}
}

/// 左边罗盘和距离，右边进度、背包、宠物、「…」。
struct StoryHudRow: View {
    let hud: StoryHud, layout: StoryHudLayout
    /// 这一排收着、不在前台。
    let isPaused: Bool
    @Binding var isRadarOpen: Bool
    @Binding var isRadarShown: Bool
    let onEvent: (StoryEvent) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.storyBagLanded) private var landed
    @Environment(\.storyBagRead) private var read

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if let nav = hud.nav { StoryHudCompass(nav: nav, layout: layout, isPaused: isPaused, isOpen: $isRadarOpen, isShown: $isRadarShown, onEvent: onEvent) }
            if let read, !read.roster.isEmpty {
                StoryBagFaces(read: read).id(read.journalScope).frame(height: 44).padding(.leading, StoryHudLayout.gap)
            }
            Spacer(minLength: StoryHudLayout.gap)
            VStack(alignment: .trailing, spacing: StoryHudLayout.gap - 1) {
                HStack(spacing: 0) {
                    if !isStacked { pill.padding(.trailing, StoryHudLayout.gap - 1) }
                    // 看得见的 42，点得到的 44，所以相隔少 2
                    HStack(spacing: StoryHudLayout.gap - 2) { buttons }
                }
                if isStacked { pill.padding(.trailing, 1) }
            }
            .padding(.top, -1)
        }
        .padding(.leading, StoryBarLayout.side)
        .padding(.trailing, StoryBarLayout.side - 1)
    }

    private var isStacked: Bool { isRadarShown ? hud.isStackedByRadar : hud.isStacked }

    @ViewBuilder private var pill: some View {
        if let progress = hud.progress {
            let badge = Text(progress.text)
                .font(.system(size: layout.labelSize, weight: .heavy).monospacedDigit())
                .foregroundStyle(skin.ground)
                .fixedSize()
                .padding(.horizontal, StoryHudLayout.pillPad)
                .frame(height: layout.pillHeight)
                .background(skin.ink)
                .overlay(alignment: .bottom) {
                    skin.accent.frame(height: StoryHudLayout.pillLine).scaleEffect(x: progress.share, anchor: .leading)
                }
                .clipShape(Capsule())
            if let show = hud.showChapters {
                Button(action: show) {
                    badge.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.cheinRow)
                .accessibilityLabel(Text(lang == .en ? "Chapters, \(progress.done) of \(progress.total)" : "章节，第 \(progress.done) 章，共 \(progress.total) 章"))
                .accessibilityIdentifier("story.bar.progress")
            } else {
                badge.accessibilityLabel(Text(progress.spoken(english: lang == .en)))
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if let count = hud.bag {
            let unread = read.flatMap { $0.roster.isEmpty ? nil : StoryBagInbox.open($0).journal.badge } ?? 0
            button(CheinCopy(zh: count > 0 ? "背包，\(count) 件" : "背包", en: count > 0 ? "Backpack, \(count) inside" : "Backpack"), "story.bar.bag", hud.onBag) {
                disc { StoryHudBagMark().stroke(skin.ink, style: StrokeStyle(lineWidth: 1.9 * StoryHudLayout.icon / 24, lineJoin: .round)) }
                    .overlay(alignment: .topTrailing) {
                        if unread > 0 { StoryBagDot() }
                        else if count > 0 { badge(count).offset(x: 3, y: -3) }
                    }
            }
            .accessibilityValue(Text(verbatim: unread == 0 ? "" : lang == .en ? "\(unread) unread" : "\(unread) 条未读"))
            .modifier(StoryHudLanding(landed: landed))
        }
        if let pet = hud.pet {
            button(CheinCopy(zh: "和\(pet.name)玩", en: "Play with \(pet.name)"), "story.bar.pet", hud.onPet) { StoryHudPet(pet: pet, shape: face.shape, isCut: skin.look == .cyber) }
        }
        let more = button(CheinCopy(zh: "菜单", en: "Menu"), "story.bar.menu", { onEvent(.openMenu) }) { disc { StoryHudMoreMark().fill(skin.ink) } }
        if hud.bag == nil { more.modifier(StoryHudLanding(landed: landed)) } else { more }
    }

    private var face: StoryBackFace { StoryBackFace(look: skin.look, palette: skin.pal) }

    private func disc<Mark: View>(@ViewBuilder _ mark: () -> Mark) -> some View {
        mark()
            .frame(width: StoryHudLayout.icon, height: StoryHudLayout.icon)
            .frame(width: StoryHudLayout.disc, height: StoryHudLayout.disc)
            .background { StoryFaceGround(shape: face.shape, fill: face.fill, solid: skin.ground) }
    }

    private func badge(_ count: Int) -> some View {
        Text("\(count)")
            .font(.system(size: 10, weight: .heavy))  // 验收放行 S10：角标照网页固定大小，件数旁白念得出
            .foregroundStyle(skin.ground)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: 17)
            .frame(height: 17)
            .background(skin.accent, in: Capsule())
    }

    private func button<Face: View>(_ name: CheinCopy, _ id: String, _ act: @escaping () -> Void, @ViewBuilder _ label: () -> Face) -> some View {
        let shown = label()
        return Button {
            onEvent(.feel("tap"))
            act()
        } label: {
            shown.frame(width: StoryBarLayout.hit, height: StoryBarLayout.hit).contentShape(Rectangle())
        }
        .buttonStyle(StoryBarPress())
        .accessibilityLabel(Text(name.text(lang)))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { Text(name.text(lang)) }
        #endif
        .accessibilityIdentifier(id)
    }
}

/// 盖好的章飞到这个按钮里，落进去时它弹一下。
private struct StoryHudLanding: ViewModifier {
    let landed: Int
    func body(content: Content) -> some View {
        content
            .background { GeometryReader { Color.clear.preference(key: StoryBagSpotKey.self, value: $0.frame(in: .global)) } }
            .storyBagBump(landed)
    }
}

/// 罗盘：N、中间一点、指着下一站的小三角；下面一行是还有多远。点一下原地长成小雷达，再点开地图；没有坐标就直接开地图。
private struct StoryHudCompass: View {
    let nav: StoryHud.Nav, layout: StoryHudLayout, isPaused: Bool
    @Binding var isOpen: Bool
    @Binding var isShown: Bool
    let onEvent: (StoryEvent) -> Void
    @State private var angle = StoryCompass.rest
    @State private var isAimed = false
    /// 罗盘或雷达那个圆，整个屏幕的坐标。
    @State private var circle = CGRect.zero
    @AccessibilityFocusState private var isFocused: Bool
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let bearing = nav.bearing(), spot = nav.radar()
        let scene = isOpen ? spot.flatMap { StoryRadarScene($0) } : nil, isRadar = scene != nil
        let side = isRadar ? StoryRadarLayout.size : StoryHudLayout.compass
        let hint = StoryRadarRule.tap(isOpen: isOpen, spot: spot) == .grow ? CheinCopy(zh: "展开小地图", en: "Show the small map").text(lang) : map
        Button {
            onEvent(.feel("tap"))
            switch StoryRadarRule.tap(isOpen: isOpen, spot: nav.radar(), hasSheet: nav.onSheet != nil) {
            case .grow: isOpen = true
            case .sheet: nav.onSheet?(circle)
            case .map: nav.onMap()
            }
        } label: {
            VStack(spacing: StoryHudLayout.labelGap) {
                ZStack(alignment: .topLeading) {
                    if let scene {
                        StoryRadarView(scene: scene, number: nav.number, isPaused: isPaused)
                            .transition(.scale(scale: StoryRadarLayout.from, anchor: .topLeading).combined(with: .opacity))
                    } else {
                        dial.transition(.opacity)
                    }
                }
                .frame(width: side, height: side, alignment: .topLeading)
                if let label = nav.label {
                    Text(label.text(english: lang == .en))
                        .font(.system(size: layout.labelSize, weight: .bold).monospacedDigit())
                        .tracking(layout.labelSize * 0.04)
                        .foregroundStyle(skin.ink)
                        .shadow(color: StoryPaint.dark.opacity(skin.look == .paper ? 0 : 0.5), radius: 3, y: 1)
                        .fixedSize()
                        .frame(height: layout.labelSize)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(StoryBarPress())
        .accessibilityLabel(Text(isRadar ? StoryRadarRule.spoken(nav.label, english: lang == .en) : nav.label?.spoken(english: lang == .en) ?? hint))
        .accessibilityHint(Text(nav.label == nil && !isRadar ? "" : hint))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { Text(nav.label?.text(english: lang == .en) ?? hint) }
        #endif
        .accessibilityIdentifier(isRadar ? "story.bar.radar" : "story.bar.compass")
        .accessibilityFocused($isFocused)
        // 在按钮外面量：按下去缩的那一点不算进去
        .background(alignment: .topLeading) {
            Color.clear.frame(width: side, height: side)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { circle = $0 }
        }
        .task(id: nav.returns) {
            // 等这一排重新让旁白念得到
            guard nav.returns > 0, (try? await Task.sleep(for: .milliseconds(120))) != nil else { return }
            isFocused = true
        }
        .overlay(alignment: .topLeading) {
            if isRadar {
                StoryRadarFold {
                    onEvent(.feel("tap"))
                    isOpen = false
                }
                .transition(.opacity)
            }
        }
        .animation(still ? nil : grow, value: isRadar)
        .onChange(of: bearing, initial: true) { _, now in aim(now) }
        .onChange(of: isRadar, initial: true) { _, now in isShown = now }
    }

    private var map: String { CheinCopy(zh: "打开地图", en: "Open the map").text(lang) }
    private var grow: Animation {
        let c = StoryRadarLayout.curve
        return .timingCurve(c.0, c.1, c.2, c.3, duration: StoryRadarLayout.seconds)
    }

    private var dial: some View {
        ZStack(alignment: .top) {
            Text(verbatim: "N").font(.system(size: 10, weight: .heavy))  // 验收放行 S10：表盘上的刻字，照网页固定大小
                .foregroundStyle(skin.ink).fixedSize().frame(height: 10).padding(.top, 3)
            StoryHudTip().fill(skin.accent).rotationEffect(.degrees(angle))
            Circle().fill(skin.ink).frame(width: 6, height: 6).padding(.top, 20)
        }
        .frame(width: StoryHudLayout.compass, height: StoryHudLayout.compass)
        .background { StoryFaceGround(shape: AnyShape(Circle()), fill: Color(skin.base.glass), solid: skin.ground) }
        .overlay { Circle().strokeBorder(StoryPaint.light.opacity(0.08), lineWidth: 1) }
    }

    /// 第一次直接到位，以后才转。
    private func aim(_ bearing: Double?) {
        let to = StoryCompass.turn(from: angle, to: bearing ?? StoryCompass.rest), c = StoryCompass.curve
        withAnimation(still || !isAimed ? nil : .timingCurve(c.0, c.1, c.2, c.3, duration: StoryCompass.seconds)) { angle = to }
        isAimed = true
    }
}

/// 46 的表盘里那个小三角：尖在 9，底在 16，宽 8。
private struct StoryHudTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.addLines([CGPoint(x: rect.midX, y: rect.minY + 9), CGPoint(x: rect.midX + 4, y: rect.minY + 16), CGPoint(x: rect.midX - 4, y: rect.minY + 16)])
            p.closeSubpath()
        }
    }
}

/// 网页的背包，24 的格子。
private struct StoryHudBagMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines([(6, 9), (18, 9), (17, 20), (7, 20)].map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        p.move(to: CGPoint(x: 9, y: 9))
        p.addLine(to: CGPoint(x: 9, y: 7))
        p.addArc(center: CGPoint(x: 12, y: 7), radius: 3, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.addLine(to: CGPoint(x: 15, y: 9))
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 24, y: rect.height / 24))
    }
}

/// 网页的三个点，24 的格子。
private struct StoryHudMoreMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for x in [6.0, 12, 18] { p.addEllipse(in: CGRect(x: x - 1.8, y: 12 - 1.8, width: 3.6, height: 3.6)) }
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 24, y: rect.height / 24))
    }
}

/// 这一局那只的脸，从静止的那张上裁出来。没下到以前是一块底色。
private struct StoryHudPet: View {
    let pet: Pet, shape: AnyShape
    /// 城市：先圆角 8，再切两个角。
    let isCut: Bool
    @State private var stills = PetStills.shared

    var body: some View {
        let url = PetSheet.still(pet, .stage), crop = StoryHudFace.of(pet)
        let width = StoryHudLayout.disc / crop.width, height = width * StoryHudFace.cell
        ZStack(alignment: .topLeading) {
            Color(RGBA(0xE9D9B8))
            if let image = stills.images[url] {
                Image(decorative: image, scale: 1).resizable()
                    .frame(width: width, height: height)
                    .offset(x: -crop.x * width, y: -crop.y * height)
            }
        }
        .frame(width: StoryHudLayout.disc, height: StoryHudLayout.disc, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: isCut ? 8 : StoryHudLayout.disc / 2))
        .clipShape(shape)
        .accessibilityHidden(true)
        .task(id: url) {
            var wait = 2.0
            while !Task.isCancelled, stills.images[url] == nil {
                await stills.load(url)
                guard stills.images[url] == nil, (try? await Task.sleep(for: .seconds(wait))) != nil else { return }
                wait = min(30, wait * 2)
            }
        }
    }
}

#if DEBUG
private struct StoryHudSample: View {
    var look = Look.stardust, pal = Palette.standard, pet = Pet.peng, bag: Int? = 2
    @State private var bearing = 350.0

    var body: some View {
        StoryBarView(title: StoryHudTitle.text(theme: "最后一件失物", chapter: "失物柜台"), snapshot: StoryRunSnapshot(vitals: nil), dragging: false,
                     hud: hud) { _ in }
            .padding(.bottom, 24)
            .background(StorySkin(look, pal).ground)
            .environment(\.storySkin, StorySkin(look, pal))
    }
    private var hud: StoryHud {
        var hud = StoryHud()
        hud.nav = StoryHud.Nav(label: .metres(140), bearing: { bearing }, onMap: { bearing = bearing == 350 ? 10 : 350 }, number: 3, radar: { .sample(heading: bearing) })
        hud.progress = StoryHudProgress(done: 3, total: 8); hud.bag = bag; hud.pet = pet
        return hud
    }
}

#Preview("四个主题，点罗盘出雷达，再点转 20 度") { VStack(spacing: 0) { ForEach(Look.allCases, id: \.self) { StoryHudSample(look: $0) } } }
#Preview("浅色") { VStack(spacing: 0) { ForEach(Look.allCases, id: \.self) { StoryHudSample(look: $0, pal: .white) } } }
#Preview("五只宠物，没有背包") { VStack(spacing: 0) { ForEach(Pet.allCases, id: \.self) { StoryHudSample(pet: $0, bag: nil) } } }
#Preview("最大字号") { StoryHudSample().environment(\.dynamicTypeSize, .accessibility5) }
#endif

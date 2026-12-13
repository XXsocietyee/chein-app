import SwiftUI
import CheinDesign

/// 地图模式 (proto publish-topic.js `publish-map`, styles in dnd.js `tt5-map`).
/// Full-bleed dark map, numbered pins joined by a dotted orange route, a glass card for the selected
/// stop, a white ＋ FAB and a hint under the nav. Pins follow the finger from the first point of
/// contact (lift 1.3×), the route redraws live, and a drop saves with "已移动节点位置"; a tap without
/// movement selects the pin (1.15×, orange) and the card springs in again.
/// A fresh publish draft has no nodes, so `normal` shows the route the editor holds after a template
/// is loaded; `empty` hides it. ＋ always lands in the last chapter and switches back to `normal`.
struct PublishMapScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var toastSeq = 0
    @State private var nodes: [MapStop]
    @State private var chapters: [CheinCopy]
    @State private var selected: Int = 0
    @State private var opened: String?
    @State private var dragging: String?
    @State private var dragMoved = false
    @State private var liftTick = 0
    @State private var dropTick = 0
    @State private var pickTick = 0
    @State private var addTick = 0
    @State private var warnTick = 0

    struct MapStop: Identifiable, Equatable {
        var id: String
        var name: CheinCopy
        var chapter: CheinCopy
        var place: CheinCopy
        var game: CheinCopy
        var x: CGFloat
        var y: CGFloat
    }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        _nodes = State(initialValue: PublishMapScreen.sample)
        _chapters = State(initialValue: PublishMapScreen.sampleChapters)
    }

    /// `empty` renders no pins even though the draft still holds its chapters (proto: `state === 'empty' ? [] : mapNodes(S)`).
    private var shown: [MapStop] { live == "empty" ? [] : nodes }

    private var current: Int { min(selected, max(0, shown.count - 1)) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                L18MapBackdrop()
                    .ignoresSafeArea()
                route(in: geo.size)
                    .allowsHitTesting(false)
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, stop in
                    pin(index: index, stop: stop, size: geo.size)
                }
                hint
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.cta + CheinSpace.titleToContent)
                    .allowsHitTesting(false)
                VStack(spacing: CheinSpace.cardGap) {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer(minLength: 0)
                        addButton
                    }
                    .padding(.trailing, CheinSpace.side)
                    card
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.bottom, CheinSpace.sectionTop - CheinRadius.xs / 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                nav
            }
            .coordinateSpace(name: "l18map")
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.pop, value: toastSeq)
        .l18SwipeBack(enabled: dragging == nil) { goBack() }
        .cheinHaptic(.medium, trigger: liftTick)
        .cheinHaptic(.light, trigger: dropTick)
        .cheinHaptic(.selection, trigger: pickTick)
        .cheinHaptic(.medium, trigger: addTick)
        .cheinHaptic(.warning, trigger: warnTick)
        .onChange(of: state) { _, next in
            live = next
            nodes = PublishMapScreen.sample
            chapters = PublishMapScreen.sampleChapters
            selected = 0
            dragging = nil
        }
        .task(id: toastSeq) {
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.glass) { toast = nil }
        }
        .accessibilityIdentifier(opened ?? "publish-map")
    }

    // MARK: nav (clear glass, title, search)

    private var nav: some View {
        HStack(spacing: CheinSpace.cardGap) {
            L18MapGlassButton(system: "chevron.left", label: L18Copy.back, haptic: .selection) { goBack() }
            Spacer(minLength: 0)
            L18Label(copy: CheinCopy(zh: "地图模式", en: "Map mode"), style: .body, weight: .semibold, align: .center)
            Spacer(minLength: 0)
            L18MapGlassButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索地点", en: "Search places"), haptic: .selection) {
                report(CheinCopy(zh: "搜索地点（原型）", en: "Search places (prototype)"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity)
    }

    // MARK: route + pins

    private func route(in size: CGSize) -> some View {
        Path { path in
            guard shown.count > 1, let first = shown.first else { return }
            path.move(to: CGPoint(x: size.width * first.x, y: size.height * first.y))
            for stop in shown.dropFirst() {
                path.addLine(to: CGPoint(x: size.width * stop.x, y: size.height * stop.y))
            }
        }
        .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [1, 9]))
    }

    private func pin(index: Int, stop: MapStop, size: CGSize) -> some View {
        let on = index == current
        let lifted = dragging == stop.id && dragMoved
        return Text("\(index + 1)")
            .font(.chein(.footnote, weight: .heavy))
            .monospacedDigit()
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(width: CheinSpace.hit - CheinRadius.xs, height: CheinSpace.hit - CheinRadius.xs)
            .background(on ? CheinColor.warning : CheinColor.surface, in: Circle())
            .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 2.5))
            .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.xs, y: CheinRadius.xs * 0.75)
            .scaleEffect(lifted ? 1.3 : (on ? 1.15 : 1))
            .animation(lifted ? nil : CheinMotion.pop, value: lifted)
            .animation(CheinMotion.pop, value: on)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Circle())
            .gesture(drag(stopID: stop.id, index: index, in: size))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(lang == .en
                ? "Stop \(index + 1) \(stop.name.en), drag to move"
                : "第 \(index + 1) 个节点 \(stop.name.zh)，拖动可移动"))
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select(index) }
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            .position(x: size.width * stop.x, y: size.height * stop.y)
            .zIndex(lifted ? 2 : (on ? 1 : 0))
    }

    /// pointerdown captures the pin; any movement moves it (no threshold), pointerup saves or selects.
    private func drag(stopID: String, index: Int, in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("l18map"))
            .onChanged { value in
                if dragging != stopID {
                    dragging = stopID
                    dragMoved = false
                }
                let distance = hypot(value.translation.width, value.translation.height)
                guard distance > 2 || dragMoved else { return }
                if !dragMoved {
                    dragMoved = true
                    liftTick += 1
                }
                guard let at = nodes.firstIndex(where: { $0.id == stopID }), size.width > 0, size.height > 0 else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    nodes[at].x = min(max(value.location.x / size.width, 0.04), 0.96)
                    nodes[at].y = min(max(value.location.y / size.height, 0.10), 0.78)
                }
            }
            .onEnded { _ in
                let moved = dragMoved
                dragging = nil
                dragMoved = false
                if moved {
                    dropTick += 1
                    report(CheinCopy(zh: "已移动节点位置", en: "Stop moved"))
                } else {
                    select(index)
                }
            }
    }

    private func select(_ index: Int) {
        guard index != selected || live != "normal" else { return }
        pickTick += 1
        withAnimation(CheinMotion.pop) {
            selected = index
            live = "normal"
        }
    }

    // MARK: card

    @ViewBuilder
    private var card: some View {
        Group {
            if shown.isEmpty {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18Label(copy: CheinCopy(zh: "还没有节点", en: "No nodes yet"), style: .body, weight: .semibold)
                    L18Label(
                        copy: CheinCopy(zh: "点右下角 ＋ 在地图上放第一个节点", en: "Tap + at the lower right to place the first stop"),
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .id("empty")
            } else {
                let stop = shown[current]
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    Text("\(current + 1)")
                        .font(.chein(.subhead, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.hit - CheinRadius.xs, height: CheinSpace.hit - CheinRadius.xs)
                        .background(CheinColor.warning, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        L18Label(copy: stop.name.zh.isEmpty ? CheinCopy(zh: "未命名节点", en: "Untitled stop") : stop.name, style: .body, weight: .semibold)
                        L18Label(
                            copy: CheinCopy(zh: "\(stop.chapter.zh) · \(stop.place.zh)", en: "\(stop.chapter.en) · \(stop.place.en)"),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                        L18Label(copy: stop.game, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    L18MapSmallButton(title: CheinCopy(zh: "编辑", en: "Edit")) { goBack() }
                }
                .id(stop.id)
            }
        }
        .padding(CheinSpace.side - CheinRadius.xs / 4)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .background(CheinColor.surface.opacity(0.62), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
        .transition(.scale(scale: 0.94).combined(with: .opacity))
        .id(shown.isEmpty ? "card-empty" : "card-\(shown[current].id)")
        .animation(CheinMotion.pop, value: current)
    }

    // MARK: FAB

    private var addButton: some View {
        Button {
            guard let chapter = chapters.last else {
                warnTick += 1
                report(CheinCopy(zh: "先创建一个章节", en: "Create a chapter first"))
                return
            }
            let id = "new-\(nodes.count + 1)-\(addTick)"
            addTick += 1
            withAnimation(CheinMotion.pop) {
                nodes.append(MapStop(
                    id: id,
                    name: CheinCopy(zh: "新节点", en: "New stop"),
                    chapter: chapter,
                    place: CheinCopy(zh: "还没选地点", en: "No place picked yet"),
                    game: CheinCopy(zh: "细节观察", en: "Detail Watch"),
                    x: 0.5,
                    y: 0.42
                ))
                live = "normal"
                selected = nodes.count - 1
            }
            report(CheinCopy(zh: "已添加节点，拖动放到合适的位置", en: "Stop added. Drag it into place"))
        } label: {
            Image(systemName: "plus")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.cta + CheinRadius.xs / 2, height: CheinSpace.cta + CheinRadius.xs / 2)
                .background(CheinColor.primaryFill, in: Circle())
                .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.s, y: CheinRadius.s * 0.8)
                .contentShape(Circle())
        }
        .buttonStyle(L18PressStyle(scale: 0.9))
        .accessibilityLabel(CheinCopy(zh: "添加节点", en: "Add stop").text(lang))
    }

    private var hint: some View {
        L18Label(
            copy: CheinCopy(zh: "拖动编号可移动节点位置", en: "Drag a number to move its stop"),
            style: .caption,
            color: CheinColor.textPrimary.opacity(0.75),
            align: .center
        )
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            L18Toast(copy: toast)
                .padding(.bottom, CheinSpace.rowHeight * 2 + CheinSpace.sectionTop)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toastSeq)
                .allowsHitTesting(false)
        }
    }

    /// `data-back`: pops to the editor, which shows the moved and added stops. Leaving never toasts.
    private func goBack() {
        opened = CheinLink.to("publish-topic")
        dismiss()
    }

    private func report(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    // MARK: sample draft (D.chapters → chapterFrom, positions from mapNodes())

    static let sampleChapters: [CheinCopy] = [
        CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the doorplate"),
        CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"),
        CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the rings")
    ]

    static let sample: [MapStop] = {
        let c = sampleChapters
        let raw: [(String, CheinCopy, CheinCopy, CheinCopy, CheinCopy)] = [
            ("n1", CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), c[0], CheinCopy(zh: "复兴中路 505 号", en: "505 Fuxing Middle Road"), CheinCopy(zh: "细节观察", en: "Detail Watch")),
            ("n2", CheinCopy(zh: "周公馆", en: "Zhou Residence"), c[0], CheinCopy(zh: "思南路 73 号", en: "73 Sinan Road"), CheinCopy(zh: "秘密问答", en: "Secret Question")),
            ("n3", CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), c[1], CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road"), CheinCopy(zh: "细节观察", en: "Detail Watch")),
            ("n4", CheinCopy(zh: "大世界", en: "Great World"), c[1], CheinCopy(zh: "西藏南路 1 号", en: "1 Xizang South Road"), CheinCopy(zh: "街头拼图", en: "Street Puzzle")),
            ("n5", CheinCopy(zh: "和平饭店", en: "Peace Hotel"), c[2], CheinCopy(zh: "南京东路 20 号", en: "20 East Nanjing Road"), CheinCopy(zh: "暗号接头", en: "Code Drop")),
            ("n6", CheinCopy(zh: "外滩信号塔", en: "The Bund Signal Tower"), c[2], CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"), CheinCopy(zh: "拍照时刻", en: "Photo Moment"))
        ]
        let span = CGFloat(max(1, raw.count - 1))
        return raw.enumerated().map { i, item in
            // mapNodes(): h = (firstChar * 37 + i * 53) % 9; mx = (odd ? 68 : 30) + h - 4; my = 22 + i / N * 50
            let code = Int(item.1.zh.unicodeScalars.first?.value ?? 0)
            let h = (code * 37 + i * 53) % 9
            let mx = CGFloat((i % 2 == 1 ? 68 : 30) + h - 4) / 100
            let my = (22 + CGFloat(i) / span * 50) / 100
            return MapStop(id: item.0, name: item.1, chapter: item.2, place: item.3, game: item.4, x: mx, y: my)
        }
    }()
}

/// Dark street map drawn in place of `assets/gameplay/map-9914601-dark.jpg`, brightened, with the
/// prototype's top and bottom scrims so the nav and card stay readable.
private struct L18MapBackdrop: View {
    var body: some View {
        ZStack {
            CheinColor.surface
            Canvas { context, size in
                let w = size.width
                let h = size.height
                var river = Path()
                river.move(to: CGPoint(x: -20, y: h * 0.62))
                river.addCurve(to: CGPoint(x: w + 20, y: h * 0.40), control1: CGPoint(x: w * 0.30, y: h * 0.50), control2: CGPoint(x: w * 0.62, y: h * 0.70))
                context.stroke(river, with: .color(CheinColor.accent.opacity(0.22)), style: StrokeStyle(lineWidth: CheinSpace.sectionTop, lineCap: .round))
                var minor = Path()
                var y: CGFloat = 0
                var row = 0
                while y < h {
                    minor.move(to: CGPoint(x: 0, y: y))
                    minor.addLine(to: CGPoint(x: w, y: y + CGFloat(row % 3) * CheinRadius.s - CheinRadius.s))
                    y += CheinSpace.rowHeight * 0.9
                    row += 1
                }
                var x: CGFloat = 0
                var col = 0
                while x < w {
                    minor.move(to: CGPoint(x: x, y: 0))
                    minor.addLine(to: CGPoint(x: x + CGFloat(col % 2) * CheinSpace.side - CheinRadius.xs, y: h))
                    x += CheinSpace.rowHeight * 1.1
                    col += 1
                }
                context.stroke(minor, with: .color(CheinColor.textPrimary.opacity(0.07)), lineWidth: 1)
                var major = Path()
                major.move(to: CGPoint(x: 0, y: h * 0.28))
                major.addLine(to: CGPoint(x: w, y: h * 0.20))
                major.move(to: CGPoint(x: w * 0.18, y: 0))
                major.addLine(to: CGPoint(x: w * 0.42, y: h))
                major.move(to: CGPoint(x: w * 0.82, y: 0))
                major.addLine(to: CGPoint(x: w * 0.70, y: h))
                major.move(to: CGPoint(x: 0, y: h * 0.84))
                major.addLine(to: CGPoint(x: w, y: h * 0.78))
                context.stroke(major, with: .color(CheinColor.textPrimary.opacity(0.14)), style: StrokeStyle(lineWidth: CheinRadius.xs / 2, lineCap: .round))
            }
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.55), location: 0),
                    .init(color: .clear, location: 0.22),
                    .init(color: .clear, location: 0.70),
                    .init(color: CheinColor.ground.opacity(0.6), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }
}

/// The prototype's clear nav glass buttons (`nav: { clear: true }`).
private struct L18MapGlassButton: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var haptic: CheinHaptic
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L18PressStyle(scale: 0.88))
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.btn.secondary.small`: 36 pt glass pill, 44 pt hit area.
private struct L18MapSmallButton: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.hit - CheinRadius.xs)
                .background(CheinColor.secondaryFill, in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
        .cheinHaptic(.selection, trigger: taps)
    }
}

#Preview("publish-map") {
    PublishMapScreen(state: "normal")
}

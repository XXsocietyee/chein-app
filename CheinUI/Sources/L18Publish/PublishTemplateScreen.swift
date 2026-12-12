import SwiftUI
import CheinDesign

struct PublishTemplateScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var info = false
    @State private var morph = false
    @State private var opened: String?
    @State private var spin: Double = 0
    @State private var drag: Double = 0
    @State private var moved = false
    @State private var nudge = 0

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var showsOrbit: Bool { live == "normal" || live == "failed" }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            Group {
                if showsOrbit {
                    orbit
                        .allowsHitTesting(!morph)
                    rim
                }
                copy
                    .padding(.leading, CheinSpace.side)
                    .padding(.trailing, CheinSpace.rowHeight * 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .allowsHitTesting(false)
                VStack(spacing: 0) {
                    nav
                    stage
                    Spacer(minLength: 0)
                    cta
                }
            }
            .scaleEffect(morph ? 1.08 : 1)
            .blur(radius: morph ? 22 : 0)
            if morph {
                CheinColor.accent.opacity(0.45).ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            if info { infoDialog }
        }
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.push, value: morph)
        .animation(CheinMotion.pop, value: toast?.zh)
        .animation(CheinMotion.sheet, value: info)
        .onChange(of: state) { _, new in live = new }
        .accessibilityIdentifier(opened ?? "publish-template")
    }

    private var nav: some View {
        HStack {
            CheinBackButton {
                report(CheinCopy(zh: "已返回", en: "Went back"), route: nil)
            }
            Spacer(minLength: CheinSpace.side)
            L18IconButton(system: "info.circle", label: CheinCopy(zh: "说明", en: "Description")) {
                info = true
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var stage: some View {
        if live == "loading" {
            L18Skeleton(rows: 3)
                .padding(.top, CheinSpace.sectionTop)
        } else if live == "error" {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: CheinCopy(zh: "精选示例暂未加载", en: "Featured examples haven’t loaded yet"), style: .body, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "精选示例加载失败，请重试", en: "Couldn’t load featured examples. Please try again"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                CheinButton(L18Copy.retry.text(lang), kind: .secondary) {
                    live = "normal"
                    report(CheinCopy(zh: "正在重新加载精选示例", en: "Featured examples are loading again"), route: nil)
                }
            }
            .l18Card()
            .padding(.top, CheinSpace.sectionTop)
        }
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 4) {
            L18Label(
                copy: CheinCopy(zh: "把你玩过的一段路", en: "Turn a stretch you've played"),
                style: .title2,
                weight: .bold
            )
            L18Label(
                copy: CheinCopy(zh: "做成别人也能走的玩法", en: "Turn it into a game others can play too"),
                style: .title2,
                color: CheinColor.textSecondary
            )
        }
    }

    private var cta: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if live == "failed" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.destructive)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        VStack(alignment: .leading, spacing: 2) {
                            L18Label(copy: CheinCopy(zh: "创建页面没有打开", en: "Create page didn't open"), style: .body, weight: .semibold)
                            L18Label(copy: CheinCopy(zh: "创建页面没有打开，请重试", en: "Couldn't open the create page. Try again."), style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    CheinButton(L18Copy.retry.text(lang), kind: .secondary, action: startCreating)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
            }
            CheinButton(CheinCopy(zh: "开始创建", en: "Start creating").text(lang), action: startCreating)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var orbit: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? nil : 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let auto = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate * 0.035
            CoverOrbit(phase: spin + drag + auto)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: CheinRadius.xs)
                .onChanged { value in
                    moved = true
                    drag = -Double(value.translation.height) / Double(CheinSpace.rowHeight * 2)
                }
                .onEnded { _ in
                    spin += drag
                    drag = 0
                    moved = false
                }
        )
        .onTapGesture {
            if !moved {
                nudge += 1
                report(CheinCopy(zh: "上下拖动可以推着转", en: "Drag up or down to spin it"), route: nil)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "精选玩法封面", en: "Featured gameplay covers").text(lang)))
        .accessibilityAddTraits(.allowsDirectInteraction)
        .cheinHaptic(.selection, trigger: nudge)
    }

    private var rim: some View {
        HStack {
            LinearGradient(colors: [CheinColor.accent.opacity(0.22), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: CheinHit.minimum)
            Spacer(minLength: 0)
            LinearGradient(colors: [CheinColor.accent.opacity(0.22), .clear], startPoint: .trailing, endPoint: .leading)
                .frame(width: CheinHit.minimum)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var infoDialog: some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(
                title: CheinCopy(zh: "创建节点玩法", en: "Create node game"),
                message: CheinCopy(
                    zh: "把你玩过的一段路，做成别人也能走的玩法。开始创建后直接进入编辑器，名字在编辑器顶部填写。",
                    en: "Turn a stretch you've played into a game others can walk too. After you start creating, you go straight into the editor, where you enter the name at the top."
                ),
                confirm: L18Copy.gotIt,
                cancel: nil,
                danger: false,
                onConfirm: { info = false },
                onCancel: { info = false }
            )
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            L18Toast(copy: toast)
                .padding(.bottom, CheinSpace.cta)
        }
    }

    private func startCreating() {
        guard !morph else { return }
        let go = {
            opened = CheinLink.to("template-editor")
            report(CheinCopy(zh: "已进入编辑器", en: "Opened the editor"), route: opened)
        }
        if reduceMotion {
            go()
            return
        }
        morph = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            morph = false
            go()
        }
    }

    private func report(_ copy: CheinCopy, route: String?) {
        toast = copy
        if let route { opened = route }
    }
}

private struct CoverOrbit: View {
    var phase: Double

    private let count = 12
    private let inks: [Color] = [
        CheinColor.secondaryFill,
        CheinColor.surface,
        CheinColor.accent.opacity(0.55),
        CheinColor.success.opacity(0.5),
        CheinColor.warning.opacity(0.5),
        CheinColor.sealInk.opacity(0.45)
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                ForEach(0..<count, id: \.self) { index in
                    let slot = (Double(index) / Double(count) + phase).truncatingRemainder(dividingBy: 1)
                    let u = slot < 0 ? slot + 1 : slot
                    let angle = -0.35 + u * 2.4
                    let reach = min(w, h) * 0.92
                    let x = w * 1.05 + CGFloat(cos(angle)) * reach * 0.55
                    let y = h * 0.48 + CGFloat(sin(angle)) * reach * 0.42
                    let depth = 0.55 + 0.45 * (1 - abs(u - 0.35))
                    Circle()
                        .fill(inks[index % inks.count])
                        .frame(width: CheinSpace.rowHeight * depth, height: CheinSpace.rowHeight * depth)
                        .position(x: x, y: y)
                }
            }
        }
        .ignoresSafeArea()
    }
}

#Preview("publish-template") {
    PublishTemplateScreen(state: "normal")
}

#Preview("publish-template failed") {
    PublishTemplateScreen(state: "failed")
}

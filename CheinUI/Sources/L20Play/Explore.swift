import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct FEPlayPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @EnvironmentObject private var session: L20Session
    @ScaledMetric(relativeTo: .title2) private var claimSize: CGFloat = 24
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var dealIn = false
    @State private var sealTotal = 12
    @State private var chipCount: Int?
    @State private var pendingChip = false

    // The cover begins at the same navigation edge before and after the pack opens.
    private var rowInset: CGFloat { CheinHit.minimum - CheinRadius.xs / 2 }
    /// Under the system bar (a pushed page) there is no drawn row to leave room for.
    private var coverInset: CGFloat { systemBar ? 0 : rowInset }
    @Environment(\.l20SystemBar) private var systemBar

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            switch session.state {
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "登录后拆开主题卡包", action: "登录") { session.open(CheinLink.to("login")) }
                    .padding(.top, CheinSpace.rowHeight + CheinRadius.s)
            case "loading":
                // `skeleton('cards')`: four 180 pt cards where the cover and pass sit.
                StateSkeleton(kind: .cards(4))
                    .padding(.top, StateMeasure.outerRing + CheinRadius.xs + 2)
            case "empty":
                StateBox(system: "gift", title: "这个主题还没有上架的店", detail: "商家确认后会出现在卡包里", action: "返回") { session.back() }
                    .padding(.top, StateMeasure.card + CheinRadius.s / 3)
            case "pack", "dealt", "station", "station-done", "all-done", "expired", "offline":
                board
            default:
                board
            }
            if session.state == "pack" {
                CheinColor.ground.opacity(0.35).ignoresSafeArea().allowsHitTesting(false)
                FoilPack {
                    guard session.pageID == "fe-play", session.state == "pack" else { return }
                    dealIn = !reduce
                    session.setState("dealt")
                }
                // .fe-packwrap is centered in a 560pt region, 40pt below the cover's top.
                .frame(maxHeight: 560)
                .padding(.top, coverInset + rowInset)
            }
            PlayNav(title: nil, trailing: session.state == "pack" ? nil : .tools, glass: true)
            if let chipCount {
                FidEPassportChip(count: chipCount)
                    .padding(.leading, CheinSpace.side)
                    .padding(.top, CheinSpace.cta)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)).combined(with: .offset(y: 6)))
                    .allowsHitTesting(false)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay {
            LaneLayer(owned: [.feTools, .feRules, .feCode, .poster, .share], active: session.heroID == nil)
        }
        .onChange(of: session.doneNodes.count) { old, new in
            if new > old, session.heroID != nil { pendingChip = true }
        }
        .onChange(of: session.heroID) { _, new in
            guard new == nil, pendingChip else { return }
            pendingChip = false
            sealTotal += 1
            let shown = sealTotal
            withAnimation(CheinMotion.pop) { chipCount = shown }
            Task {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard chipCount == shown else { return }
                withAnimation(CheinMotion.glass) { chipCount = nil }
            }
        }
    }

    private var board: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                cover
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if session.state == "offline" {
                        offlineNotice
                    }
                    if session.state == "expired" {
                        Banner(zh: "这包权益已过期 · 只能翻看集章记录", role: .warning)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    pass
                        .padding(.top, session.state == "offline" || session.state == "expired" ? 6 : 10)
                    nodeHeader
                        .padding(.bottom, -CheinRadius.s / 2)
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: typeSize.isAccessibilitySize ? 1 : 2),
                        spacing: 11
                    ) {
                        ForEach(Array(ExplorePack.nodes.enumerated()), id: \.element.id) { index, node in
                            ExploreTile(node: node, done: session.doneNodes.contains(node.id), index: index, animate: dealIn) {
                                session.heroID = node.id
                            }
                        }
                    }
                    .coordinateSpace(name: "fe-grid")
                    .padding(.horizontal, CheinSpace.side)
                    .opacity(session.state == "pack" ? 0 : 1)
                    if session.state == "all-done" {
                        PButton("集满了 · 领主题奖励", haptic: .light) {
                            let total = ExplorePack.nodes.count
                            // `P.play.finish`: the run lands at the top of the history; 本局回顾 opens on it.
                            session.playFinish(
                                "explore",
                                title: ExplorePack.title,
                                km: "2.6",
                                line: "\(total) 家全部体验 · 集满 \(total) 枚印章",
                                stats: [("\(total)", "枚印章"), ("\(total)/\(total)", "家已体验"), ("2.6", "公里")],
                                stamps: ExplorePack.nodes.map { String($0.name.prefix(4)) },
                                seals: total
                            )
                            session.open(CheinLink.to("play-recap"), state: "explore")
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                // .fe-cover has 110pt of overlap with the pass.
                .padding(.top, -(CheinSpace.rowHeight + CheinSpace.cta - CheinRadius.xs / 2))
                .opacity(session.state == "pack" ? 0 : 1)
                .allowsHitTesting(session.state != "pack")
            }
            .padding(.bottom, 40)
        }
        .scrollDisabled(session.state == "pack")
        .background(alignment: .top) { FEPlayBlurBackdrop(path: "gameplay/ch-9914611.jpg", pack: session.state == "pack") }
        .clipped()
        .padding(.top, coverInset)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    // zz-platform.js wraps ui.offline() in another 16 pt inset above .fe-pass.
    private var offlineNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead, weight: .semibold))
                .accessibilityHidden(true)
            Text(L20Copy.s("网络未连接，核销要联网，卡包照常可看").text(lang))
                .font(.chein(.footnote))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.ground.opacity(0.88))
                .overlay { CheinRadius.continuous(CheinRadius.s).fill(CheinColor.textPrimary.opacity(0.05)) }
        }
        .padding(.horizontal, CheinSpace.side * 2)
    }

    private var cover: some View {
        ZStack {
            CheinPicture("gameplay/ch-9914611.jpg")
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.25), location: 0),
                    .init(color: CheinColor.ground.opacity(0), location: 0.3),
                    .init(color: CheinColor.ground.opacity(0.55), location: 0.7),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }

    private var pass: some View {
        let done = session.doneNodes.count
        let total = ExplorePack.nodes.count
        return VStack(alignment: .leading, spacing: 8) {
            Text(L20Copy.s(ExplorePack.title).text(lang))
                .font(.system(size: claimSize, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: claimSize * 1.3)
            Text(L20Copy.s(ExplorePack.sub).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(Color.white.opacity(0.72))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .padding(.bottom, 8)
            let progress = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.cardGap))
                : AnyLayout(HStackLayout(spacing: CheinSpace.cardGap))
            progress {
                SegmentRing(done: done, total: total)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                    (Text(L20Copy.s("今晚身份 · ").text(lang))
                        .foregroundStyle(CheinColor.textSecondary)
                    + Text(L20Copy.s("城市拾荒者").text(lang))
                        .fontWeight(.semibold)
                        .foregroundStyle(CheinColor.textPrimary))
                        .font(.chein(.footnote))
                    Txt("\(total) 章 · \(total) 家商家", en: "\(total) chapters · \(total) shops", style: .footnote, role: .secondary)
                    Txt("有效期至 1 月 10 日", style: .footnote, role: .secondary)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var nodeHeader: some View {
        HStack {
            Txt("探索节点", style: .subhead, weight: .bold)
            Spacer(minLength: CheinSpace.side)
            Button {
                session.sheet = .feTools
            } label: {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            .buttonStyle(LanePressStyle())
            .cheinHaptic(.selection, trigger: session.sheet == .feTools)
            .accessibilityLabel(Text(L20Copy.s("游玩工具").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @Environment(\.cheinLang) private var lang
}

private struct SegmentRing: View {
    @ScaledMetric(relativeTo: .caption) private var diameter: CGFloat = 78
    @Environment(\.cheinLang) private var lang
    let done: Int
    let total: Int

    @ViewBuilder var body: some View {
        ZStack {
            Canvas { context, size in
                let count = max(total, 1)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) / 2 - 6
                let gap = 4 / radius
                let sweep = (2 * Double.pi) / Double(count) - gap
                var start = -Double.pi / 2
                for index in 0..<count {
                    var path = Path()
                    path.addArc(center: center, radius: radius, startAngle: .radians(start), endAngle: .radians(start + sweep), clockwise: false)
                    let ink = index < done ? CheinColor.textPrimary : Color.white.opacity(0.14)
                    context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    start += sweep + gap
                }
            }
            VStack(spacing: 0) {
                Txt("\(done)/\(total)", en: "\(done)/\(total)", style: .title3, weight: .heavy, align: .center)
                    .fontWidth(.compressed)
                Txt("已完成", style: .caption, role: .secondary, align: .center)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L20Copy.both("\(done)/\(total) 已完成", "\(done)/\(total) completed").text(lang)))
    }
}

private struct ExploreTile: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let node: ExploreNode
    let done: Bool
    let index: Int
    let animate: Bool
    let action: () -> Void
    @State private var shown: Bool
    @State private var presses = 0
    @State private var shownDone: Bool
    @State private var flip: Double = 0
    @State private var fresh = false

    init(node: ExploreNode, done: Bool, index: Int, animate: Bool, action: @escaping () -> Void) {
        self.node = node
        self.done = done
        self.index = index
        self.animate = animate
        self.action = action
        _shown = State(initialValue: !animate)
        _shownDone = State(initialValue: done)
    }

    @ViewBuilder var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            ZStack(alignment: .topLeading) {
                CheinColor.surface
                CheinPicture(node.photo)
                    .saturation(shownDone ? 0.15 : 1)
                    .overlay(CheinColor.ground.opacity(shownDone ? 0.45 : 0))
                    .animation(CheinMotion.glass, value: shownDone)
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0.08), location: 0.3),
                        .init(color: CheinColor.ground.opacity(0.78), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                // Keep the queue label in flow so long translations cannot cover the shop name.
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 4) {
                        mark(node.chapter, bold: true)
                        Spacer(minLength: 0)
                        if shownDone { FidETileStamp(fresh: fresh) }
                    }
                    if !shownDone {
                        HStack(spacing: 3) {
                            Circle().fill(dot).frame(width: 6, height: 6)
                            Txt(node.open, style: .caption, weight: .semibold)
                        }
                        .padding(.leading, 9)
                        .padding(.trailing, 15)
                        .frame(minHeight: 26)
                        .background(Color.black.opacity(0.42), in: Capsule())
                        .padding(.top, 4)
                    }
                    if let crowd = node.crowd, !shownDone {
                        Txt(crowd, style: .caption, weight: .semibold, role: .inverse)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.xs))
                            .padding(.top, 4)
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .leading, spacing: 3) {
                        Txt(node.name, style: .subhead, weight: .bold, role: shownDone ? .secondary : .primary)
                        Txt(node.play, style: .caption, role: .secondary)
                    }
                    .padding([.horizontal, .bottom], 2)
                }
                .padding(10)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: PlayMeasure.tile)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(LanePressStyle())
        .cheinHaptic(.light, trigger: presses)
        .rotation3DEffect(.degrees(flip), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .scaleEffect(shown ? 1 : 0.6)
        .rotationEffect(.degrees(shown ? 0 : Double(index % 2 == 1 ? 1 : -1) * Double(6 + index * 2)))
        // zz-platform.js measures each tile against the grid before dealing from its center.
        .visualEffect { [shown, index, stacked = typeSize.isAccessibilitySize] effect, proxy in
            let center = proxy.frame(in: .named("fe-grid")).midY
            let shift = (proxy.size.width + 11) / 2
            return effect.offset(
                x: shown || stacked ? 0 : (index.isMultiple(of: 2) ? shift : -shift),
                y: shown ? 0 : 120 - center
            )
        }
        .opacity(shown ? 1 : 0)
        .onAppear {
            if !animate || reduce {
                shown = true
                return
            }
            withAnimation(CheinMotion.pop.delay(0.09 + Double(index) * 0.085)) { shown = true }
        }
        .onChange(of: done) { _, now in
            guard now != shownDone else { return }
            if reduce {
                shownDone = now
                return
            }
            withAnimation(CheinMotion.push) { flip = 90 }
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                shownDone = now
                fresh = now
                withAnimation(CheinMotion.push) { flip = 0 }
            }
        }
        .accessibilityLabel(Text(L20Copy.both(
            "\(node.chapter)，\(node.name)\(shownDone ? "，已体验" : "")",
            "\(L20Copy.s(node.chapter).en), \(L20Copy.s(node.name).en)\(shownDone ? ", tried" : "")"
        ).text(lang)))
        .accessibilityValue(Text(status))
    }

    private var status: String {
        guard !shownDone else { return "" }
        let open = L20Copy.s(node.open).text(lang)
        guard let crowd = node.crowd else { return open }
        return open + ", " + L20Copy.s(crowd).text(lang)
    }

    private var dot: Color {
        switch node.openKind {
        case .open: CheinColor.success
        case .soon: CheinColor.warning
        case .closed: CheinColor.textTertiary
        }
    }

    private func mark(_ title: String, bold: Bool) -> some View {
        Txt(title, style: .caption, weight: bold ? .bold : .semibold)
            .padding(.horizontal, 15)
            .frame(minHeight: 26)
            .background(Color.black.opacity(0.5), in: Capsule())
    }
}

private struct FoilPack: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    var open: () -> Void
    @State private var phase = 0
    @State private var wobble = false
    @State private var sheen = false
    @State private var presses = 0

    @ViewBuilder var body: some View {
        ZStack {
            Button {
                presses += 1
                tear()
            } label: {
                card
                    .frame(width: 216, height: 378)
                    .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.sectionTop, y: CheinSpace.sectionTop)
                    .rotationEffect(.degrees(-4 + (phase == 1 && wobble ? 7 : 0)))
                    .offset(x: phase == 1 && wobble ? 4 : 0)
                    .scaleEffect(phase >= 3 ? 1.25 : 1)
                    .brightness(phase >= 3 ? 0.6 : 0)
                    .opacity(phase >= 3 ? 0 : 1)
                    .animation(CheinMotion.push, value: phase)
            }
            .buttonStyle(LanePressStyle())
            .cheinHaptic(.rigid, trigger: presses)
            .disabled(phase > 0)
            if phase >= 3 {
                FidEPackRays()
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(L20Copy.s("打开卡包").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private var card: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [
                    CheinColor.accent.opacity(0.16), CheinColor.primaryFill, CheinColor.accent.opacity(0.24),
                    CheinColor.destructive.opacity(0.17), CheinColor.success.opacity(0.15),
                    CheinColor.primaryFill, CheinColor.accent.opacity(0.26)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(CheinColor.primaryFill)
            GeometryReader { geo in
                LinearGradient(colors: [.clear, CheinColor.primaryFill.opacity(0.8), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.45)
                    .offset(x: sheen ? geo.size.width : -geo.size.width * 0.5)
            }
            .allowsHitTesting(false)
            seal(top: true)
                .offset(x: phase >= 2 ? 160 : 0)
                .rotationEffect(.degrees(phase >= 2 ? 8 : 0))
                .animation(CheinMotion.push, value: phase)
            VStack {
                Spacer()
                seal(top: false)
            }
            Txt(ExplorePack.title, style: .title1, weight: .black, role: .inverse)
                .padding(.horizontal, CheinSpace.side + 6)
                .padding(.top, 110)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.push.repeatForever(autoreverses: false)) { sheen = true }
        }
    }

    private func seal(top: Bool) -> some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: CheinSpace.sectionTop)
            .overlay(alignment: top ? .bottom : .top) {
                Rectangle().fill(CheinColor.textTertiary).frame(height: 1)
            }
    }

    private func tear() {
        guard phase == 0 else { return }
        if reduce {
            open()
            return
        }
        phase = 1
        withAnimation(CheinMotion.press.repeatCount(4, autoreverses: true)) { wobble = true }
        Task {
            try? await Task.sleep(nanoseconds: 380_000_000)
            phase = 2
            try? await Task.sleep(nanoseconds: 440_000_000)
            phase = 3
            try? await Task.sleep(nanoseconds: 430_000_000)
            open()
        }
    }
}

struct FEHero: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @EnvironmentObject private var session: L20Session
    @State private var yaw: Double = 0
    @State private var drag: Double = 0
    @State private var flipTicks = 0
    @State private var flipping = false
    @State private var lastFace: Double = 0
    @State private var closeTask: Task<Void, Never>?
    @State private var closeToken = 0
    @State private var floatUp = false
    @State private var scrollY: CGFloat = 0
    @State private var busy = false
    @State private var busyAction: String?
    @State private var landed = false
    @State private var showSeal = false
    @State private var closing = false
    @State private var isVisible = false
    @State private var thump: CGFloat = 0
    @State private var opened = 0
    @State private var sealGlyph = ""
    @State private var sealTitle = ""
    @State private var sealTitleEn = ""
    @State private var sealSub = ""
    @State private var sealSubEn = ""

    private var node: ExploreNode { ExplorePack.node(session.heroID ?? "n1") }
    private var done: Bool { session.doneNodes.contains(node.id) }
    private var spin: Double { yaw + drag }
    private var showBack: Bool {
        var angle = spin.truncatingRemainder(dividingBy: 360)
        if angle < 0 { angle += 360 }
        return angle > 90 && angle < 270
    }

    @ViewBuilder var body: some View {
        GeometryReader { geo in
            let cardW = geo.size.width * 0.62
            let cardH = cardW * 1.18
            // zz-fe-hero.js measures from the phone top. Leave the back button clear.
            let cardTop = max(CheinHit.minimum, CheinStation.cardTop - geo.frame(in: .global).minY)
            let lift = max(0, -scrollY)
            let fade = 1 - min(1, lift / (cardH * 0.8))
            let collapse = min(1, lift / max(cardH, 1))
            ZStack(alignment: .top) {
              ZStack(alignment: .top) {
                backdrop.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Group {
                            // The HTML spacer and chapter margin include both stack gaps.
                            Color.clear.frame(height: cardTop + cardH + CheinStation.chapterGap - 2 * CheinSpace.cardGap)
                            if let crowd = node.crowd, !done {
                                Text(L20Copy.s(crowd).text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.exploreQueue)
                                    .padding(.horizontal, CheinStation.queueSide)
                                    .padding(.vertical, CheinStation.queueInset)
                                    .background(CheinColor.warning.opacity(0.18), in: CheinRadius.continuous(CheinRadius.s))
                                    .modifier(FidERise(index: 0, on: landed))
                            }
                            VStack(alignment: .leading, spacing: CheinStation.titleGap) {
                                Txt("\(node.chapter) · \(node.distance)", en: "\(L20Copy.s(node.chapter).en) · \(node.distance)", style: .footnote, weight: .semibold, role: .secondary)
                                Txt(node.name, style: .title1, weight: .bold)
                            }
                            .modifier(FidERise(index: 1, on: landed))
                            hook.padding(.top, CheinStation.noteTop - CheinSpace.cardGap)
                                .modifier(FidERise(index: 2, on: landed))
                            Txt("店铺", style: .footnote, weight: .semibold, role: .secondary)
                                .modifier(FidERise(index: 3, on: landed))
                            shop.modifier(FidERise(index: 3, on: landed))
                            Txt("本店权益", style: .footnote, weight: .semibold, role: .secondary)
                                .modifier(FidERise(index: 4, on: landed))
                            briefPerk.modifier(FidERise(index: 4, on: landed))
                        }
                        if done {
                            HStack {
                                Txt("这一家你已体验", weight: .semibold, role: .success)
                                Spacer(minLength: CheinSpace.side)
                                Txt("+1 枚章", weight: .semibold, role: .success)
                            }
                            .padding(CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(CheinColor.success.opacity(0.16), in: CheinRadius.continuous(CheinRadius.m))
                            .modifier(FidERise(index: 5, on: landed))
                            PButton("看看别的店", kind: .secondary) { close() }
                                .modifier(FidERise(index: 5, on: landed))
                        } else {
                            Txt("店里的小任务", style: .footnote, weight: .semibold, role: .secondary)
                                .modifier(FidERise(index: 5, on: landed))
                            task.modifier(FidERise(index: 5, on: landed))
                            Txt("到店后出示核销码给商家扫 · 也可以直接完成上面的小任务", style: .footnote, role: .tertiary, align: .center)
                                .frame(maxWidth: .infinity)
                                .modifier(FidERise(index: 6, on: landed))
                            codeRow.modifier(FidERise(index: 6, on: landed))
                        }
                        hours.modifier(FidERise(index: 7, on: landed))
                        queue.modifier(FidERise(index: 7, on: landed))
                        stationPerks.modifier(FidERise(index: 7, on: landed))
                    }
                    .padding(.horizontal, CheinStation.side)
                    .padding(.top, CheinSpace.cardGap)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.frame(in: .scrollView).minY
                    } action: { scrollY = $0 }
                }
                card(width: cardW, height: cardH)
                    .rotationEffect(floatUp ? CheinStation.floatTilt : .zero)
                    .padding(.top, cardTop)
                    .scaleEffect(landed ? max(0.75, 1 - collapse * 0.25) : 0.42)
                    .offset(y: (landed ? 0 : CheinSpace.rowHeight) + (-lift * 0.35) + (floatUp ? CheinStation.floatY : 0))
                    .opacity(landed ? fade : 0)
                    .allowsHitTesting(fade > 0.4 && !showSeal)
                    .accessibilityHidden(fade <= 0.4 || showSeal)
                if lift > cardH * 0.6 {
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinPicture(node.photo)
                            .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        Txt(node.name, style: .subhead, weight: .semibold)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(.regularMaterial)
                    .allowsHitTesting(false)
                }
                HStack {
                    CheinBackButton { close() }
                        .accessibilityLabel(Text(L20Copy.s("收起，回到商家格").text(lang)))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                .opacity(landed ? 1 : 0)
              }
              .offset(y: thump)
              .opacity(closing ? 0 : 1)
                if showSeal {
                    FidESealLayer(
                        glyph: sealGlyph,
                        title: sealTitle,
                        titleEn: sealTitleEn,
                        sub: sealSub,
                        subEn: sealSubEn,
                        label: "自由探索",
                        onImpact: impact,
                        onDone: {
                            guard isVisible else { return }
                            showSeal = false
                            session.heroID = nil
                        }
                    )
                }
            }
        }
        .cheinHaptic(.light, trigger: opened)
        .overlay {
            LaneLayer(owned: [.feTools, .feRules, .feCode, .poster, .share])
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear {
            isVisible = true
            opened += 1
            if reduce {
                landed = true
                return
            }
            withAnimation(CheinMotion.push) { landed = true }
            withAnimation(CheinMotion.push) { yaw = 360 }
        }
        .task(id: reduce) {
            floatUp = false
            guard !reduce else { return }
            try? await Task.sleep(for: CheinStation.floatDelay)
            guard !Task.isCancelled, !closing else { return }
            if yaw == 360 { yaw = 0 }
            withAnimation(CheinStation.floatMotion) { floatUp = true }
        }
        .onDisappear { isVisible = false }
    }

    /// `.feh-bg`: the node's own photo, blurred 34 / saturate 1.25 / scale 1.2, under a dark wash.
    private var backdrop: some View {
        ZStack {
            CheinColor.ground
            CheinPicture(node.photo)
                .scaleEffect(1.2)
                .blur(radius: 34)
                .saturation(1.25)
                .padding(-40)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.35), location: 0),
                    .init(color: CheinColor.ground.opacity(0.82), location: 0.55),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .clipped()
    }

    private func card(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            CheinPicture(node.photo)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(showBack ? 0 : 1)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt(node.chapter, style: .footnote, weight: .semibold, role: .accent)
                Txt(node.hook)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .topLeading, endPoint: .bottomTrailing))
            .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            .opacity(showBack ? 1 : 0)
        }
        .frame(width: width, height: height)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinSpace.side, y: CheinSpace.side)
        .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
        .frame(maxWidth: .infinity)
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    if flipping == false {
                        flipping = true
                        retakeHero()
                        lastFace = (yaw / 180).rounded()
                    }
                    drag = value.translation.width * 0.8
                    let live = ((yaw + drag) / 180).rounded()
                    if live != lastFace {
                        lastFace = live
                        flipTicks += 1
                    }
                }
                .onEnded { value in
                    flipping = false
                    let raw = yaw + value.predictedEndTranslation.width * 0.8
                    let settled = (raw / 180).rounded() * 180
                    let settledFace = (settled / 180).rounded()
                    if settledFace != lastFace { flipTicks += 1 }
                    lastFace = settledFace
                    let velocity = value.velocity.width * 0.8
                    let motion: Animation? = reduce ? nil : (velocity == 0 ? CheinMotion.push : L20Feel.spring(response: 0.36, dampingFraction: 0.86, velocity: velocity))
                    withAnimation(motion) {
                        yaw = settled
                        drag = 0
                    }
                }
        )
        .cheinHaptic(.medium, trigger: flipTicks)
        .accessibilityLabel(Text(L20Copy.s("左右拖可以转动卡片").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private var hook: some View {
        VStack(alignment: .leading, spacing: CheinStation.noteGap) {
            Text(L20Copy.s("小瘾说").text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.exploreNoteTitle)
            Txt(node.hook, style: .subhead)
                .lineSpacing(CheinStation.noteLeading)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinStation.noteInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.exploreNote.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
    }

    private var shop: some View {
        let open = done ? "已核销 · 今日 10:00–21:00" : "\(node.open) · 今日 10:00–21:00"
        let openEn = done ? "Redeemed · today 10:00–21:00" : "\(L20Copy.s(node.open).en) · today 10:00–21:00"
        return VStack(spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                CheinPicture(node.photo)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                    Txt(node.name, weight: .semibold)
                    HStack(spacing: 6) {
                        Circle().fill(dot).frame(width: 7, height: 7)
                        Txt(open, en: openEn, style: .footnote, role: .secondary)
                    }
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            Rectangle().fill(CheinColor.textTertiary.opacity(0.45)).frame(height: 0.5)
            Tap(action: {
                session.report(L20Copy.both(
                    "打开地图导航去 \(node.name)",
                    "Open Maps to navigate to \(L20Copy.s(node.name).en)"
                ))
            }, haptic: .light) {
                HStack(spacing: CheinSpace.cardGap) {
                    CheinPin(style: .footnote).foregroundStyle(CheinColor.textSecondary)
                    Txt("\(node.distance) · 步行可达", en: "\(node.distance) · walkable", style: .footnote, role: .secondary)
                    Spacer(minLength: CheinSpace.side)
                    Txt("导航去这里", en: "Directions to here", weight: .semibold)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var dot: Color {
        switch node.openKind {
        case .open: CheinColor.success
        case .soon: CheinColor.warning
        case .closed: CheinColor.textTertiary
        }
    }

    private var briefPerk: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            Txt(node.play, weight: .semibold)
            Txt("持主题卡到店可享 · 每人一次", style: .footnote, role: .secondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var task: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt(node.gameTitle, weight: .semibold)
            Txt(node.gameBody, style: .footnote, role: .secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(node.actions, id: \.self) { action in
                    Tap(action: { finish(action) }, haptic: .medium) {
                        VStack(spacing: CheinSpace.cardGap / 2) {
                            if busyAction == action {
                                ProgressView()
                                    .tint(CheinColor.textPrimary)
                                    .frame(minHeight: CheinSpace.side + CheinRadius.xs)
                            } else {
                                Image(systemName: icon(action))
                                    .font(.chein(.title3, weight: .semibold))
                            }
                            Txt(action, style: .caption, weight: .semibold, align: .center)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, CheinSpace.cardGap)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .disabled(busy)
                    .accessibilityLabel(Text(L20Copy.s(action).text(lang)))
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var hours: some View {
        let days = [("一", "Mon"), ("二", "Tue"), ("三", "Wed"), ("四", "Thu"), ("五", "Fri"), ("六", "Sat"), ("日", "Sun")]
        let today = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "clock").foregroundStyle(CheinColor.textSecondary)
                Txt("营业时间 · 今天 10:00–21:00", style: .footnote, weight: .semibold, role: .secondary)
            }
            HStack(spacing: CheinRadius.xs / 2) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let closed = index == 0
                    VStack(spacing: CheinRadius.xs / 4) {
                        Text(L20Copy.both(day.0, day.1).text(lang))
                            .font(.chein(.caption, weight: index == today ? .bold : .regular))
                            .foregroundStyle(index == today ? CheinColor.success : CheinColor.textSecondary)
                            .strikethrough(closed)
                        Text(L20Copy.both(closed ? "休" : "10–21", closed ? "Off" : "10–21").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .strikethrough(closed)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(index == today ? CheinColor.success.opacity(0.16) : CheinColor.ground, in: CheinRadius.continuous(CheinRadius.xs))
                    .accessibilityLabel(Text(L20Copy.both(
                        "周\(day.0)\(closed ? "休息" : " 10:00 到 21:00")\(index == today ? "，今天" : "")",
                        "\(day.1)\(closed ? " closed" : " 10:00 to 21:00")\(index == today ? ", today" : "")"
                    ).text(lang)))
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var queue: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "person.2").foregroundStyle(CheinColor.textSecondary)
                Txt("现在排队", style: .footnote, weight: .semibold, role: .secondary)
            }
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Txt("6", en: "6", style: .title2, weight: .bold)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    GeometryReader { bar in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CheinColor.secondaryFill)
                            Capsule().fill(CheinColor.warning).frame(width: bar.size.width * 0.4)
                        }
                    }
                    .frame(height: CheinRadius.xs)
                    Txt("约等 12 分钟 · 较忙（不是很挤）", en: "About 12 minutes · fairly busy, not packed", style: .caption, role: .secondary)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L20Copy.both("排队人数 6，较忙", "6 people waiting, fairly busy").text(lang)))
    }

    private var stationPerks: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "gift").foregroundStyle(CheinColor.textSecondary)
                Txt("本站权益", style: .footnote, weight: .semibold, role: .secondary)
            }
            perk("杯", "手冲一杯", "A pour-over", "主题卡包持有人限 1 杯 · 不与店内其他优惠同享", "Card holders get 1 cup · not combined with other offers")
            perk("猫", "店猫陪坐", "Sit with the shop cat", "坐满 20 分钟，店猫芋圆会过来", "Stay 20 minutes and the shop cat Yuyuan comes over")
            perk("印", "集章 +1", "Stamp +1", "体验后卡面盖一枚章", "The card is stamped after the visit")
            Txt("有效期至 1 月 10 日 · 每家店限用一次", en: "Valid through January 10 · once per shop", style: .caption, role: .secondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func perk(_ mark: String, _ title: String, _ titleEn: String, _ detail: String, _ detailEn: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            Text(mark)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.xs))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Txt(title, en: titleEn, weight: .semibold)
                Txt(detail, en: detailEn, style: .caption, role: .secondary)
            }
        }
    }

    private var codeRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            if L20CodeEntry.shows(poiID: node.id) {
                PButton("出示核销码") { session.open(CheinLink.to("citynode-code"), params: ["poiId": node.id]) }
            }
            Button {
                session.sheet = .poster
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
            .accessibilityLabel(Text(L20Copy.s("生成分享海报").text(lang)))
            .accessibilityHint(Text(L20Copy.both("海报生成中…", "Making the poster…").text(lang)))
        }
    }

    private func finish(_ how: String) {
        guard !busy, !done else { return }
        busy = true
        busyAction = how
        let outcome: String
        if how.contains("扫") { outcome = "已扫码 · 确认到店" }
        else if how.contains("拍") || how.contains("相册") { outcome = "照片已上传 · 店家确认中" }
        else { outcome = "答案已提交" }
        session.report(outcome)
        let id = node.id
        let name = node.name
        let startedAt = session.playRun?.startedAt
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled, isVisible, !closing,
                  session.pageID == "fe-play", session.heroID == id,
                  session.playRun?.startedAt == startedAt, session.doneNodes.insert(id).inserted else { return }
            let count = session.doneNodes.count
            let total = ExplorePack.nodes.count
            sealGlyph = String(name.prefix(2))
            sealTitle = "\(name) · 已体验"
            sealTitleEn = "\(L20Copy.s(name).en) · Tried"
            sealSub = "\(count)/\(total) 枚印章"
            sealSubEn = "\(count)/\(total) stamps"
            showSeal = true
            if count == total {
                Task {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    guard !Task.isCancelled, isVisible, session.pageID == "fe-play", session.heroID == id,
                          session.playRun?.startedAt == startedAt, session.doneNodes.count == total else { return }
                    session.setState("all-done")
                }
            }
            // the card flies home 50 ms after the seal starts; the seal layer stays on top until it lands
            try? await Task.sleep(nanoseconds: 50_000_000)
            close()
        }
    }

    /// Back / 看看别的店: the card shrinks back toward its tile and the layer fades (0.38 s). While a seal is
    /// still landing the layer stays mounted; the seal removes it when it reaches the passport.
    private func close() {
        closeToken += 1
        let token = closeToken
        withAnimation(CheinMotion.push) {
            closing = true
            landed = false
            floatUp = false
        }
        closeTask?.cancel()
        closeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 380_000_000)
            guard Task.isCancelled == false, token == closeToken, isVisible, !showSeal else { return }
            session.heroID = nil
        }
    }

    private func retakeHero() {
        closeTask?.cancel()
        closeToken += 1
        guard closing else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { closing = false }
    }

    /// `.gp-thump` — the screen dips 3 pt at seal contact and springs back.
    private func impact() {
        withAnimation(CheinMotion.press) { thump = 3 }
        Task {
            try? await Task.sleep(nanoseconds: 80_000_000)
            withAnimation(CheinMotion.pop) { thump = 0 }
        }
    }

    private func icon(_ action: String) -> String {
        if action.contains("相册") { return "photo" }
        if action.contains("拍") { return "camera" }
        if action.contains("扫") { return "qrcode" }
        if action.contains("写") || action.contains("编号") { return "pencil" }
        return "checkmark"
    }
}

struct LaneNav {
    var dismiss: () -> Void
    var present: (L20Sheet) -> Void
    var contains: (L20Sheet) -> Bool
}

private struct LaneNavKey: EnvironmentKey {
    static let defaultValue: LaneNav? = nil
}

extension EnvironmentValues {
    var laneNav: LaneNav? {
        get { self[LaneNavKey.self] }
        set { self[LaneNavKey.self] = newValue }
    }
}

@MainActor
final class LaneBoard: ObservableObject {
    static let shared = LaneBoard()
    @Published var lane: [L20Sheet] = []
}

func laneClose(_ session: L20Session, _ nav: LaneNav?) {
    nav?.dismiss()
    session.sheet = nil
}

func laneOpen(_ session: L20Session, _ nav: LaneNav?, _ sheet: L20Sheet) {
    if let nav {
        nav.present(sheet)
    } else {
        session.sheet = sheet
    }
}

struct LanePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct LaneSheetCard<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    let title: String
    var complete: Bool?
    var missing: String = ""
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L20SheetHeader(title: title, complete: complete, missing: missing, onConfirm: onConfirm, onClose: shut)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) { OutcomeToast() }
    }

    private func shut() {
        laneClose(session, laneNav)
    }
}

/// Kit sheet header: large title on the left, the form ✓ when there is one, round × top-right.
struct L20SheetHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: String
    var complete: Bool?
    var missing: String = ""
    var onConfirm: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: CheinSpace.cardGap) {
            Text(L20Copy.s(title).text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let onConfirm, let complete {
                CheinFormConfirm(isComplete: complete, missing: L20Copy.s(missing).text(lang), action: onConfirm)
            }
            CheinRoundButton(systemName: "xmark", label: L20Copy.both("关闭", "Close").text(lang), action: onClose)
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.top, CheinSpace.side)
    }
}

struct LaneMenu: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    let title: String
    let items: [(String, Bool, () -> Void)]

    @ViewBuilder var body: some View {
        CheinActionsHost(
            L20Copy.s(title).text(lang),
            actions: items.filter { $0.0 != "取消" }.map { item in
                CheinPopupAction(L20Copy.s(item.0).text(lang), role: item.1 ? .destructive : .standard, action: item.2)
            },
            cancel: L20Copy.s("取消").text(lang),
            onClose: { laneClose(session, laneNav) }
        )
    }
}

struct LaneLayer: View {
    @ObservedObject private var board = LaneBoard.shared
    @EnvironmentObject private var session: L20Session
    let owned: [L20Sheet]
    var active = true

    @ViewBuilder var body: some View {
        Group {
            if active {
                LaneLevel(layers: board.lane.filter { owned.contains($0) }, depth: 0)
            }
        }
        .environment(\.laneNav, LaneNav(
            dismiss: {
                guard !board.lane.isEmpty else { return }
                board.lane.removeLast()
            },
            present: { board.lane.append($0) },
            contains: { board.lane.contains($0) }
        ))
        .onChange(of: session.sheet) { _, next in
            guard active, let next, owned.contains(next) else { return }
            if !board.lane.contains(next) { board.lane.append(next) }
            session.sheet = nil
        }
        .onDisappear {
            board.lane.removeAll { owned.contains($0) }
        }
    }
}

/// One lane sheet as a native pop-up (the reserve menu → B, others → D), presenting the next from inside it.
private struct LaneLevel: View {
    @ObservedObject private var board = LaneBoard.shared
    @EnvironmentObject private var session: L20Session
    @Environment(\.laneNav) private var laneNav
    let layers: [L20Sheet]
    let depth: Int

    @ViewBuilder var body: some View {
        if depth < layers.count {
            let sheet = layers[depth]
            let next = LaneLevel(layers: layers, depth: depth + 1)
            if sheet == .reserveActions {
                ReserveActionsSheet()
                    .id("\(depth)-\(sheet.id)")
                    .overlay { next }
            } else {
                CheinSheetHost(kind: .tall, onClose: { if depth == layers.count - 1 { laneNav?.dismiss() } }) {
                    LaneFace(sheet: sheet)
                        .environmentObject(session)
                        .environment(\.laneNav, laneNav)
                        .overlay { next.environmentObject(session).environment(\.laneNav, laneNav) }
                }
                .id("\(depth)-\(sheet.id)")
            }
        }
    }
}

private struct LaneFace: View {
    let sheet: L20Sheet

    @ViewBuilder var body: some View {
        switch sheet {
        case .feTools: FEToolsSheet()
        case .feRules: FERulesSheet()
        case .feCode: FECodeSheet()
        case .poster: LanePosterSheet()
        case .share: LaneShareSheet()
        case .exploreDate: ExploreDateSheet()
        case .exploreSwap: ExploreSwapSheet()
        case .exploreReview: ExploreReviewSheet()
        case .exploreRefund: ExploreRefundSheet()
        case .reserveActions: ReserveActionsSheet()
        case .merchantGame: MerchantGameSheet()
        case .merchantTask: MerchantTaskSheet()
        case .merchantMore: MerchantMoreSheet()
        case .merchantCode: MerchantCodeSheet()
        case .merchantRate: MerchantRateSheet()
        case .broadcast: BroadcastSheet()
        case .releaseStops: ReleaseSheet()
        default: EmptyView()
        }
    }
}

struct LanePosterSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    private let styles = ["纸本", "夜色", "印章"]

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "分享海报") {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt("自由探索", style: .caption, weight: .semibold, role: session.posterStyle == 1 ? .primary : .inverse)
                Txt("自由探索 · 城市附近发现", style: .title3, weight: .bold, role: session.posterStyle == 1 ? .primary : .inverse)
                Txt("一只猫咖啡 · 第一章", role: session.posterStyle == 1 ? .secondary : .inverse)
                HStack {
                    FixtureCode()
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Txt("CY-FE01", style: .title3, weight: .bold, role: session.posterStyle == 1 ? .primary : .inverse)
                        Txt("扫码查看主题，一起走一趟", role: session.posterStyle == 1 ? .secondary : .inverse)
                    }
                    Spacer(minLength: 0)
                    Text("印")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(session.posterStyle == 1 ? CheinColor.textPrimary : CheinColor.primaryText)
                        .accessibilityLabel(Text("印"))
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(session.posterStyle == 1 ? CheinColor.ground : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            .overlay {
                if session.posterStyle == 2 {
                    CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.primaryText, lineWidth: CheinRadius.xs)
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(styles.enumerated()), id: \.offset) { index, name in
                    CheinChip(L20Copy.s(name).text(lang), isOn: session.posterStyle == index) { session.posterStyle = index }
                }
            }
            PButton("保存到相册", kind: .secondary, haptic: .light) { L20ShareSave.card(session, lang: lang) }
            PButton("分享到…", kind: .secondary) { laneOpen(session, laneNav, .share) }
            PButton("发到帖文", kind: .primary) {
                laneClose(session, laneNav)
                session.open(CheinLink.to("post-compose"))
            }
        }
    }
}

struct LaneShareSheet: View {
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "分享") {
            L20ShareActions()
        }
    }
}

struct FEToolsSheet: View {
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "游玩工具") {
            FidCBusyRow(zh: "我的权益", system: "gift", busy: false) { laneClose(session, laneNav); session.open(CheinLink.to("free-explore")) }
            // 入场码 only where a code can come (L20CodeEntry); with live data it brings the play's node id.
            if L20CodeEntry.shows(poiID: session.params["poiId"]) {
                FidCBusyRow(zh: "入场码", system: "qrcode", busy: false) { laneClose(session, laneNav); session.open(CheinLink.to("citynode-code"), params: session.params["poiId"].map { ["poiId": $0] } ?? [:]) }
            }
            // ui-1 live-report: 本局战报 of this play's scope; hidden in live mode when the page has no id.
            if let report = L20JourneyReportLink.params(session.params, live: CheinData.isLive) {
                FidCBusyRow(zh: "旅程手记", system: "pencil", busy: false) { laneClose(session, laneNav); session.open(CheinLink.to("journey-report"), params: report) }
            }
            FidCBusyRow(zh: "漫游记录", system: "point.topleft.down.to.point.bottomright.curvepath", busy: false) { laneClose(session, laneNav); session.open(CheinLink.to("roam-history")) }
            FidCBusyRow(zh: "玩法说明", system: "info.circle", busy: false) { laneOpen(session, laneNav, .feRules) }
        }
    }
}

/// 旅程手记 → `journey-report` with the play's own `activityId` or `topicId` (the ids this page was opened with).
/// Live without an id → nil (no row): the report would only show 链接已失效. Samples keep the plain link.
/// journey-ways-in-1224: a `registrationId` the caller knows (plain digits only) comes along for the report's
/// 同行席位 row (journey-seats); the report never picks a run by it (`JourneyReportAsk.from`).
enum L20JourneyReportLink {
    static func params(_ params: [String: String], live: Bool) -> [String: String]? {
        for key in ["activityId", "topicId"] {
            if let raw = params[key]?.trimmingCharacters(in: .whitespacesAndNewlines), let id = Int(raw), id > 0 {
                var link = [key: String(id)]
                if let registration = params["registrationId"], plain(registration) { link["registrationId"] = registration }
                return link
            }
        }
        return live ? nil : [:]
    }

    /// Canonical positive digits (no sign, no space, no leading zero), as the lobby's `L05SeatsAsk` reads them.
    static func plain(_ raw: String) -> Bool {
        guard raw.utf8.count <= 18, !raw.isEmpty, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(raw), value > 0, String(value) == raw else { return false }
        return true
    }
}

struct FERulesSheet: View {
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "自由探索 · 怎么玩") {
            ForEach(HubGames.rules["explore"] ?? [], id: \.0) { row in
                KV(key: row.0, value: row.1)
            }
        }
    }
}

struct FECodeSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @EnvironmentObject private var session: L20Session
    @State private var drain = false

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "出示给店员扫") {
            VStack(spacing: CheinSpace.cardGap) {
                FixtureCode().accessibilityLabel(Text(L20Copy.s("核销二维码，每 30 秒刷新").text(lang)))
                Text("482 917")
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
                    .kerning(4)
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(L20Copy.both("核销码 4 8 2 9 1 7", "Redemption code 4 8 2 9 1 7").text(lang)))
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CheinColor.secondaryFill)
                        Capsule()
                            .fill(CheinColor.success)
                            .frame(width: geo.size.width * (reduce ? 0.6 : (drain ? 0.02 : 1)))
                    }
                }
                .frame(width: PlayMeasure.code, height: CheinRadius.xs)
                .accessibilityHidden(true)
                Txt("每 30 秒刷新 · 已自动调亮屏幕", style: .caption, role: .secondary, align: .center)
                PButton("添加到 Apple 钱包", kind: .secondary, haptic: .light) { session.report("已添加到 Apple 钱包", haptic: .success) }
            }
            .frame(maxWidth: .infinity)
            .onAppear {
                guard !reduce else { return }
                withAnimation(CheinMotion.push) { drain = true }
            }
        }
    }
}

struct FreeExplorePage: View {
    @State private var storeTaps = 0
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        // `skeleton('list')` replaces the whole page, large title included.
        PlayScreen(largeTitle: session.state == "loading" ? nil : "自由探索权益") {
            switch session.state {
            case "loading":
                StateSkeleton(kind: .rows(5))
                    .padding(.top, -CheinRadius.s)
            case "missing-param":
                StateBox(system: "exclamationmark.triangle", title: "链接已失效", action: "返回") { session.back() }
                    .padding(.top, CheinRadius.xs)
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "请登录后查看", action: "登录") { session.open(CheinLink.to("login")) }
                    .padding(.top, CheinRadius.xs)
            case "error":
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Banner(zh: "权益加载失败，请重试", role: .destructive, system: "exclamationmark.triangle")
                    FidEBusyButton("刷新", kind: .secondary) { session.setState("normal") }
                }
                .padding(.horizontal, CheinSpace.side)
            case "empty":
                StateBox(system: "ticket", title: "这笔订单没有套票权益", detail: "订单号 CY20261211001", action: "查看订单") {
                    session.open(CheinLink.to("order-detail"))
                }
                .padding(.top, CheinRadius.xs)
            case "catalog", "unsold":
                catalog
            case "normal", "reserve", "pending", "swap-pending", "review-pending":
                ledger
            default:
                ledger
            }
        } bottom: {
            // Owner decision #2: tickets are bought in the mini-program; the app has no buy button.
            EmptyView()
        }
        .overlay {
            LaneLayer(owned: [.exploreDate, .exploreSwap, .exploreReview, .exploreRefund, .reserveActions])
        }
    }

    private var catalog: some View {
        VStack(alignment: .leading, spacing: 0) {
            Txt("一猫三主 · 自由探索", style: .title2, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            // free-explore.js `unsold`: the same catalog under a 暂未开售 banner (no buy button in the app either way).
            if session.state == "unsold" {
                Banner(zh: "暂未开售", role: .warning, system: "clock")
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
            }
            ForEach(Array(["红砖街角", "嘉澜庭", "步高里"].enumerated()), id: \.offset) { index, chapter in
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Txt("\(chapter) · 每人1次", en: "\(L20Copy.s(chapter).en) · 1 per person", style: .subhead, weight: .semibold, role: .secondary)
                        .padding(.leading, 4)
                    L20PlayGroup {
                        ForEach(Array(BenefitUnits.stores.enumerated()), id: \.offset) { store, name in
                            if store > 0 { L20PlayHairline() }
                            HStack(alignment: .firstTextBaseline) {
                                Txt(name)
                                Spacer(minLength: CheinSpace.side)
                                Txt((index + store) % 3 == 0 ? "暂不可用" : "可用", role: .secondary)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight + 4)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
            }
        }
    }

    private var ledger: some View {
        VStack(alignment: .leading, spacing: 0) {
            if session.state == "reserve" {
                reserveCard
                    .padding(.bottom, 14)
            }
            if session.state == "pending" {
                pendingCard
                    .padding(.bottom, 14)
            }
            if session.state == "swap-pending" {
                confirmCard("换店结果确认中", detail: "还没查到结果，不代表没提交成功，先别重复操作", toast: "已更换商家")
                    .padding(.bottom, 14)
            }
            if session.state == "review-pending" {
                confirmCard("评价结果确认中", detail: nil, toast: "评价已提交，审核通过后公开")
                    .padding(.bottom, 14)
            }
            L20PlaySection(title: "订单") {
                L20PlayGroup {
                    CheinRow(L20Copy.s("订单号 CY20261211001").text(lang), subtitle: L20Copy.s("支付：已支付 · 报名：报名成功").text(lang)) {
                        session.open(CheinLink.to("order-detail"))
                    }
                }
            }
            L20PlaySection(title: "权益") {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    ForEach(Array(BenefitUnits.rows.enumerated()), id: \.offset) { _, row in
                        unit(row.0, row.1, row.2)
                    }
                }
            }
            L20PlaySection(title: "预约记录") {
                L20PlayGroup {
                    CheinRow(L20Copy.s("嘉澜庭花店 · 待使用").text(lang), subtitle: L20Copy.s("12月14日 14:00").text(lang)) {
                        session.sheet = .reserveActions
                    }
                    .cheinMenuSource()
                    L20PlayHairline()
                    CheinRow(L20Copy.s("步高里书店 · 已使用").text(lang), subtitle: L20Copy.s("12月8日 16:00").text(lang)) {
                        session.sheet = .exploreReview
                    }
                }
            }
            L20PlaySection(title: "售后") {
                L20PlayGroup {
                    CheinRow(L20Copy.s("已使用的商家").text(lang), value: L20Copy.s("1 家").text(lang)) {
                        session.sheet = .exploreReview
                    }
                    L20PlayHairline()
                    CheinRow(L20Copy.s("查看可退金额").text(lang)) { session.sheet = .exploreRefund }
                }
            }
            FidEBusyButton("刷新", kind: .secondary) { session.report("已是最新") }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
        .animation(CheinMotion.push, value: session.state)
    }

    private var reserveCard: some View {
        PlayCard {
            Txt("预约 第一章 · 红砖街角", style: .title3, weight: .bold)
            Flow(spacing: CheinRadius.xs) {
                ForEach(Array(BenefitUnits.stores.enumerated()), id: \.offset) { index, name in
                    let selected = session.reserveStore == index
                    Button {
                        storeTaps += 1
                        withAnimation(CheinMotion.pop) { session.reserveStore = index }
                    } label: {
                        Text(L20Copy.s(name).text(lang))
                            .font(.chein(lang == .zh ? .subhead : .footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .foregroundStyle(selected ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: 36)
                            .background(selected ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FidCPressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    // The 44pt target uses half the flow gap on each side vertically.
                    .padding(.vertical, -CheinRadius.xs / 2)
                }
            }
            .cheinHaptic(.selection, trigger: storeTaps)
            VStack(spacing: 0) {
                CheinRow(L20Copy.both("日期：\(session.reserveDate)", "Date: \(L20Copy.s(session.reserveDate).en)").text(lang)) {
                    session.sheet = .exploreDate
                }
                L20PlayHairline()
                CheinRow(L20Copy.both("时间：\(session.reserveTime)", "Time: \(session.reserveTime)").text(lang)) {
                    session.sheet = .exploreDate
                }
            }
            .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.m))
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                PButton("取消", kind: .secondary) { session.setState("normal") }
                FidEBusyButton("确认预约") {
                    session.report("预约状态：待使用")
                    session.setState("normal")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .modifier(FidERiseOnAppear())
    }

    private var pendingCard: some View {
        PlayCard {
            Txt("取消结果确认中", weight: .bold)
            Txt("还没查到结果，不代表没提交成功，先别重复操作", role: .secondary)
            FidEBusyButton("重新确认", kind: .secondary, small: true) {
                session.report("已取消预约")
                session.setState("normal")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.warning, lineWidth: 1)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    /// free-explore.js `swap-pending` / `review-pending`: the same amber 结果确认中 card as `pending`; the review one is a
    /// single row (title + 重新确认), as in the prototype.
    private func confirmCard(_ title: String, detail: String?, toast: String) -> some View {
        PlayCard {
            if let detail {
                Txt(title, weight: .bold)
                Txt(detail, role: .secondary)
                FidEBusyButton("重新确认", kind: .secondary, small: true) {
                    session.report(toast)
                    session.setState("normal")
                }
            } else {
                HStack(spacing: CheinRadius.xs) {
                    Txt(title, weight: .bold)
                    FidEBusyButton("重新确认", kind: .secondary, small: true) {
                        session.report(toast)
                        session.setState("normal")
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.warning, lineWidth: 1)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    /// Prototype `tn-open`: play-nav belongs to L19; a build that cannot open it reports instead.
    private func navigate() {
        if CheinRoute.canOpen("play-nav") {
            session.open("play-nav", state: "navigating", params: ["tn": "shop"])
        } else {
            session.report("已在地图打开步行导航")
        }
    }

    private func unit(_ name: String, _ status: String, _ perk: String) -> some View {
        PlayCard {
            // `.gameplay-sub` margin 4 pt above and 10 pt below, not the card's 16 pt stack gap.
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    Txt(name, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    // GP.pill: a rounded-rect tag, 12 pt side padding, 12 pt radius, 44 pt tall (zzz-fix min-height).
                    Txt(status, style: .footnote, weight: .semibold, role: status == "可用" ? .success : status == "已预约" ? .warning : .primary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(
                            (status == "可用" ? CheinColor.success : status == "已预约" ? CheinColor.warning : CheinColor.textSecondary).opacity(0.22),
                            in: CheinRadius.continuous(CheinRadius.s)
                        )
                }
                Txt("\(perk) · 有效期至 2026-12-31", en: "\(L20Copy.s(perk).en) · valid through 2026-12-31", style: .footnote, role: .secondary)
                    .padding(.top, 4)
                    .padding(.bottom, status == "已使用" ? 0 : 10)
                // free-explore.js `.row` of `.btn.small`: auto-width chips, primary 预约 then secondary 开始导航 / 更换商家.
                if status == "已预约" {
                    Flow(spacing: CheinRadius.xs) {
                        FEUnitChip(zh: "改期") { session.setState("reserve") }
                        FEUnitChip(zh: "取消预约") { session.dialog = .cancelBooking }
                    }
                } else if status != "已使用" {
                    Flow(spacing: CheinRadius.xs) {
                        FEUnitChip(zh: "预约", primary: true) { session.setState("reserve") }
                        FEUnitChip(zh: "开始导航") { navigate() }
                        FEUnitChip(zh: "更换商家") { session.sheet = .exploreSwap }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct ExploreDateSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "选择日期和时间", complete: true, missing: "", onConfirm: {
            laneClose(session, laneNav)
            session.setState("reserve")
        }) {
            Flow {
                ForEach(["12月13日 周五", "12月14日 周六", "12月15日 周日", "12月16日 周一"], id: \.self) { day in
                    CheinChip(L20Copy.s(day).text(lang), isOn: session.reserveDate == day) { session.reserveDate = day }
                }
            }
            Flow {
                ForEach(BenefitUnits.times, id: \.self) { time in
                    CheinChip(time, isOn: session.reserveTime == time) { session.reserveTime = time }
                }
            }
            PButton("完成", haptic: .light) {
                laneClose(session, laneNav)
                session.setState("reserve")
            }
        }
    }
}

struct ExploreSwapSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    private let names = ["老洋房茶室", "永嘉路照相馆"]

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "更换商家") {
            ForEach(names, id: \.self) { name in
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    Txt(name, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    Tap(action: { laneClose(session, laneNav); session.dialog = .swapShop(name) }, haptic: .medium) {
                        Text(L20Copy.both("改选 \(name)", "Switch to \(L20Copy.s(name).en)").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .accessibilityHint(Text(L20Copy.both(
                        "更换商家？改选\(name)，有效期不变。确定更换",
                        "Switch shops? Switch to \(L20Copy.s(name).en). The expiry stays the same. Confirm the switch"
                    ).text(lang)))
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
        }
    }
}

struct ExploreReviewSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @State private var score = 5.0
    @State private var text = ""

    private var ready: Bool {
        let count = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        return count >= 2 && count <= 1000
    }

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "商家评价", complete: ready, missing: "体验说明至少 2 个字", onConfirm: {
            laneClose(session, laneNav)
            session.report("评价已提交，审核通过后公开")
        }) {
            PlayCard {
                Txt("5星 · 猫真的会来陪坐", weight: .bold)
                Txt("商家回复：谢谢，领导今天心情好。", role: .secondary)
            }
            HStack {
                Txt("评分")
                Spacer(minLength: CheinSpace.side)
                Slider(value: $score, in: 1...5, step: 1).tint(CheinColor.textPrimary)
            }
            .frame(minHeight: CheinHit.minimum)
            .accessibilityLabel(Text(L20Copy.s("评分").text(lang)))
            NoteField(prompt: "填写本次体验（2～1000字）", text: $text, minHeight: CheinSpace.fieldHeight * 2)
            FidEBusyButton("提交评价", enabled: ready, reason: "体验说明至少 2 个字") {
                laneClose(session, laneNav)
                session.report("评价已提交，审核通过后公开")
            }
            Tap(action: { session.report("没有更多评价了") }, haptic: .light) {
                Txt("加载更多评价", role: .secondary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
        }
        .accessibilityAction(named: Text(L20Copy.both("提交评价", "Submit review").text(lang))) {
            guard ready else { session.report("体验说明至少 2 个字"); return }
            laneClose(session, laneNav)
            session.report("评价已提交，审核通过后公开")
        }
    }
}

struct ExploreRefundSheet: View {
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "查看可退金额") {
            Txt("¥ 26.00", en: "¥ 26.00", style: .largeTitle, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            Txt("未使用的 1 项权益可原路退回 · 尚未提交退款", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            PButton("申请退款") { laneClose(session, laneNav); session.open(CheinLink.to("refund")) }
        }
    }
}

struct ReserveActionsSheet: View {
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        LaneMenu(title: "嘉澜庭花店 · 待使用", items: [
            ("取消预约", true, { laneClose(session, laneNav); session.dialog = .cancelBooking }),
            ("使用每月免费取消", false, { laneClose(session, laneNav); session.dialog = .waiveCancel }),
            ("商家评价", false, { laneClose(session, laneNav); laneOpen(session, laneNav, .exploreReview) }),
            ("取消", false, { laneClose(session, laneNav) })
        ])
    }
}

/// `.group-title` + content: the small grey header sits 8 pt above its group, sections 30 pt apart.
fileprivate struct L20PlaySection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        // `.group-title`: 15 pt semibold ink2 at the 20 pt title margin; sections 24 pt apart.
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Txt(title, style: .subhead, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side + 4)
            content()
        }
        .padding(.top, CheinSpace.titleToContent)
    }
}

/// `ui.group`: inset-grouped rows on one rounded surface.
fileprivate struct L20PlayGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// Row separator inside a group, inset from the leading edge like the native list.
fileprivate struct L20PlayHairline: View {
    @ViewBuilder var body: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
    }
}

/// `.fe-bg`: the pack cover blurred 36 / saturate 1.2 behind the board, 900 pt tall; the wash lightens while the pack is shut.
fileprivate struct FEPlayBlurBackdrop: View {
    let path: String
    let pack: Bool

    @ViewBuilder var body: some View {
        ZStack {
            CheinPicture(path)
                .scaleEffect(1.2)
                .blur(radius: 36)
                .saturation(1.2)
                .padding(-40)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.35), location: 0),
                    .init(color: CheinColor.ground.opacity(0.7), location: 0.6),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .opacity(pack ? 0.45 : 1)
            .animation(CheinMotion.glass, value: pack)
        }
        .frame(height: 900)
        .frame(maxWidth: .infinity)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.btn.small` in a free-explore unit card: auto-width capsule, 34 pt tall, 13 pt semibold; 44 pt hit target.
fileprivate struct FEUnitChip: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    var primary = false
    let action: () -> Void

    @ViewBuilder var body: some View {
        Button(action: action) {
            Text(L20Copy.s(zh).text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.m)
                .frame(minHeight: 34)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.pill))
        .padding(.vertical, -CheinRadius.xs / 2)
    }
}

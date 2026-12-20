import SwiftUI
import CheinRoute
import CheinDesign

// p3-badge-wall + the badge sheet, p3-badge-3d. Prototype: proto/pages/roam-journey/p3.js.

struct BadgeWallPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var badge: BadgePick?
    /// Live wall (nil = prototype samples).
    @State private var live: [L05Badge]?

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "medal") { EmptyView() }
                ZStack(alignment: .top) {
                    stateBody
                        .id(state)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(reduce ? nil : CheinMotion.glass, value: state)
            }
        }
        .overlay {
            if let pick = badge {
                L05SheetHost(full: false, token: "badge-\(pick.id)", onDismiss: { badge = nil }) {
                    ScrollView {
                        BadgeSheet(index: pick.id) { badge = nil }
                    }
                }
            }
        }
        .task { await load() }
    }

    /// Live read: signed out → `signed-out`; identities without medals → `partial`; nothing → `empty`.
    private func load() async {
        guard let data = L05JourneyLive.data else { return }
        guard data.l05IsSignedIn else {
            state = "signed-out"
            return
        }
        state = "loading"
        switch await data.l05Badges() {
        case .loaded(let wall):
            let badges = wall.badges.map { L05JourneyLive.badge($0) }
            L05JourneyLiveCache.badges = badges
            live = badges
            state = wall.partial ? "partial" : (badges.isEmpty ? "empty" : "normal")
        case .empty:
            L05JourneyLiveCache.badges = []
            live = []
            state = "empty"
        case .failed(let message):
            // p3-badge-wall has no `no-permission` state: show the error box instead of the sample wall.
            let failed: String = L05JourneyLive.failedState(message)
            state = failed == "no-permission" ? "error" : failed
        case .loading:
            state = "loading"
        }
    }

    private func retry() {
        if L05JourneyLive.data != nil {
            Task { await load() }
        } else {
            state = "normal"
        }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch state {
        case "loading":
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L05Text(copy: CheinCopy(zh: "正在加载勋章", en: "Loading badges"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L05AlbSkeletonList()
                }
            }
            .scrollDisabled(true)
        case "signed-out":
            ScrollView {
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "登录后查看我的勋章", en: "Log in to view my badges"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), boxed: true) {
                    l05.open(CheinLink.to("login"))
                }
            }
        case "unavailable":
            CheinUnavailable()
        case "error":
            ScrollView {
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "勋章数据没有到达", en: "Badge data didn't arrive"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), boxed: true, busy: true) {
                    retry()
                }
            }
        case "partial":
            ScrollView {
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "部分勋章数据未到达，当前结果不完整", en: "Some badge data didn't arrive, so the result is incomplete"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), boxed: true, busy: true) {
                    retry()
                }
            }
        case "empty":
            ScrollView {
                L05Status(symbol: "star", title: CheinCopy(zh: "还没有点亮勋章", en: "No badges lit up yet"), actionTitle: CheinCopy(zh: "去探索", en: "Explore"), boxed: true) {
                    l05.open(CheinLink.to("roam-start"))
                }
            }
        default:
            ScrollView {
                L05AlbBadgeWall(badges: live ?? (L05JourneyLive.data != nil ? [] : L05Badges.all)) { badge = BadgePick(id: $0) }
            }
        }
    }
}

/// The lit wall: ring of 24 dots (lit with a 40 ms stagger, 200 ms after landing), grouped 3-column grid of tilted
/// cards rising in with a 40 ms stagger.
private struct L05AlbBadgeWall: View {
    let badges: [L05Badge]
    var pick: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var landed = false
    @State private var ringOn = false

    private let dots = 24
    private var ringSize: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent + 1 }
    private var gap: CGFloat { CheinRadius.s - CheinRadius.xs / 4 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ring
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                L05Text(copy: group, style: .subhead, weight: .bold, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
                    .padding(.bottom, gap)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top), count: 3), alignment: .leading, spacing: gap) {
                    ForEach(Array(badges.enumerated()), id: \.offset) { index, item in
                        if item.group.zh == group.zh {
                            cell(item, index: index)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            Color.clear.frame(height: CheinSpace.sectionTop * 2)
        }
        .onAppear(perform: land)
    }

    private var lit: Int { badges.filter { !$0.locked }.count }
    private var total: Int { badges.count }
    private var groups: [CheinCopy] {
        var seen: [String] = []
        var result: [CheinCopy] = []
        for item in badges where !seen.contains(item.group.zh) {
            seen.append(item.group.zh)
            result.append(item.group)
        }
        return result
    }

    private var ring: some View {
        let on = Int((Double(lit) / Double(max(total, 1)) * Double(dots)).rounded())
        let dot = CheinRadius.xs * 0.625
        return ZStack {
            ForEach(0..<dots, id: \.self) { index in
                let litDot = ringOn && index < on
                Circle()
                    .fill(litDot ? CheinColor.sealInk : CheinColor.textPrimary.opacity(0.22))
                    .frame(width: dot, height: dot)
                    .scaleEffect(litDot ? 1.3 : 1)
                    .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.04), value: ringOn)
                    .offset(y: -ringSize * 0.46)
                    .rotationEffect(.degrees(Double(index) / Double(dots) * 360))
            }
            VStack(spacing: 0) {
                Text("\(lit)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                Text(lang == .en ? "of \(total)" : "共 \(total)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize()
            }
        }
        .frame(width: ringSize, height: ringSize)
        .padding(.leading, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.top, CheinRadius.xs * 0.75)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "\(lit) of \(total) badges lit" : "已点亮 \(lit) 枚，共 \(total) 枚"))
    }

    private func cell(_ item: L05Badge, index: Int) -> some View {
        let shown = reduce || landed
        return VStack(alignment: .leading, spacing: 0) {
            L05AlbTap(scale: 0.94) { pick(index) } label: {
                ZStack {
                    L05AlbTone(tone: item.tone).opacity(34.0 / 255.0)
                    GeometryReader { geo in
                        L05AlbMono(glyph: item.glyph, tone: item.tone)
                            .frame(width: geo.size.width * 0.76, height: geo.size.width * 0.76)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .grayscale(item.locked ? 1 : 0)
                .overlay {
                    if item.locked {
                        CheinRadius.continuous(CheinRadius.m).fill(CheinColor.primaryText.opacity(0.45))
                    }
                }
                .contentShape(CheinRadius.continuous(CheinRadius.m))
            }
            .rotationEffect(.degrees(index % 2 == 0 ? -1.5 : 1.5))
            .accessibilityLabel(Text(item.name.text(lang)))
            .accessibilityHint(Text((item.locked ? item.condition : item.meta).text(lang)))
            L05Text(copy: item.name, style: .footnote, weight: .bold)
                .padding(.top, CheinRadius.xs * 0.75)
                .accessibilityHidden(true)
            L05Text(copy: item.locked ? item.condition : item.meta, style: .caption, color: CheinColor.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.04), value: landed)
    }

    private func land() {
        landed = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            ringOn = true
        }
    }
}

struct BadgePick: Identifiable {
    let id: Int
}

struct BadgeSheet: View {
    let index: Int
    var close: () -> Void
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.l05DismissSheet) private var dismissSheet

    private var badge: L05Badge { L05Badges.current[min(max(index, 0), L05Badges.current.count - 1)] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                L05Text(copy: badge.name, style: .title3, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CheinRadius.xs)
                CheinGlassClose { dismissSheet() }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs + CheinRadius.xs / 4)
            VStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                L05AlbMono(glyph: badge.glyph, tone: badge.tone, locked: badge.locked)
                    .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2, height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                Text(badge.rarity.text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(L05AlbRarity.color(badge))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinRadius.xs + 1)
                    .padding(.vertical, CheinRadius.xs * 0.375)
                    .overlay { Capsule().stroke(L05AlbRarity.color(badge), lineWidth: 1) }
                    .hueRotation(L05AlbRarity.hue(badge))
                if !badge.detail.zh.isEmpty {
                    L05Text(copy: badge.detail, style: .footnote, color: CheinColor.textSecondary, align: .center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.titleToContent)
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "获得时间", en: "Earned on"),
                    value: badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit") : badge.meta
                )
                Divider().overlay(CheinColor.textTertiary.opacity(0.3)).padding(.leading, CheinSpace.side)
                L05Cell(
                    title: badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up") : CheinCopy(zh: "获得条件", en: "How to earn"),
                    subtitle: badge.condition
                )
            }
            .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
            Group {
                if badge.locked {
                    CheinButton(CheinCopy(zh: "去点亮", en: "Light up").text(lang)) {
                        close()
                        l05.open(CheinLink.to("roam-start"))
                    }
                } else {
                    L05HitButton(haptic: .medium) {
                        l05.chooseBadge(index)
                        close()
                        l05.open(CheinLink.to("p3-badge-3d"))
                    } label: {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Text(CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang))
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

struct Badge3DPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @State private var share = false
    @State private var toast: CheinCopy?

    private var badge: L05Badge { L05Badges.current[min(max(l05.badgeIndex, 0), L05Badges.current.count - 1)] }
    private var interactive: Bool { state == "normal" || state == "reduced" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "徽章", en: "Badges"), showsLargeTitle: false) {
            ZStack(alignment: .top) {
                content
                    .id(state)
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .animation(systemReduce ? nil : CheinMotion.glass, value: state)
        }
        .overlay {
            if share {
                L05SheetHost(full: false, token: "share", onDismiss: { share = false }) {
                    L05ShareSheet { outcome in
                        share = false
                        toast = outcome
                    }
                }
            }
        }
        .l05Toast($toast)
    }

    @ViewBuilder
    private var content: some View {
        if state == "missing-param" {
            ScrollView {
                L05Status(symbol: "medal", title: CheinCopy(zh: "这个徽章打不开", en: "This badge can't be opened"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) {
                    l05.back()
                }
                if sessionPage != nil {
                    L05LinkButton(title: CheinCopy(zh: "查看我的勋章", en: "View my badges")) {
                        l05.open(CheinLink.to("p3-badge-wall"))
                    }
                }
            }
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    L05AlbMedalStage(badge: badge, state: state)
                    L05Text(copy: badge.name, style: .title3, weight: .bold, align: .center)
                        .padding(.horizontal, CheinSpace.side)
                    L05Text(copy: badge.rarity, style: .body, color: CheinColor.textSecondary, align: .center)
                        .padding(.top, CheinRadius.xs * 0.625)
                        .padding(.horizontal, CheinSpace.side)
                    L05Text(copy: hint, style: .caption, color: CheinColor.textTertiary, align: .center)
                        .accessibilityHidden(interactive)
                        .padding(.top, CheinRadius.s)
                        .padding(.bottom, CheinSpace.titleToContent)
                        .padding(.horizontal, CheinSpace.side)
                    if interactive {
                        HStack(spacing: CheinRadius.s) {
                            L05HitButton(haptic: .medium) { share = true } label: {
                                HStack(spacing: CheinRadius.xs) {
                                    Image(systemName: "square.and.arrow.up")
                                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            L05BusyButton(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary) {
                                toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var hint: CheinCopy {
        switch state {
        case "loading": CheinCopy(zh: "正在准备 3D 徽章…", en: "Preparing 3D badge…")
        case "fallback": CheinCopy(zh: "静态预览", en: "Static preview")
        case _ where systemReduce || state == "reduced":
            CheinCopy(zh: "已减少动态效果，点一下翻面", en: "Reduced motion on. Tap to flip.")
        default: CheinCopy(zh: "点一下转一圈，左右拖动", en: "Tap to spin once, drag left or right")
        }
    }
}

/// §stage3d (320 pt, perspective) holding the gold medal (§medal3d, 200 pt): intro spin to 360° after 300 ms (1.6 s
/// spring), drag follows the finger (0.8°/pt), release settles on the projected face (180° steps), a tap spins one full turn.
private struct L05AlbMedalStage: View {
    let badge: L05Badge
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @State private var angle = 0.0
    @State private var base = 0.0
    @State private var dragging = false
    @State private var moved = false
    @State private var introTask: Task<Void, Never>?
    @State private var faceIndex = 0
    @State private var faceTick = 0

    private var still: Bool { systemReduce || state == "reduced" }
    private var stageHeight: CGFloat { CheinSpace.rowHeight * 5 + CheinRadius.xs + 2 }
    private var medalSide: CGFloat { CheinSpace.rowHeight * 3 + CheinRadius.s + 2 }

    var body: some View {
        Group {
            switch state {
            case "loading":
                L05AlbBone(radius: medalSide / 2)
                    .frame(width: medalSide, height: medalSide)
            case "fallback":
                L05AlbMono(glyph: badge.glyph, tone: badge.tone, glyphScale: 80.0 / 28.0)
                    .frame(width: medalSide * 1.1, height: medalSide * 1.1)
            default:
                target
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(badge.name.text(lang)))
                    .accessibilityValue(Text(face.text(lang)))
                    .accessibilityHint(Text(CheinCopy(zh: "点一下翻面", en: "Tap to flip").text(lang)))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { flip() }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: stageHeight)
        .cheinHaptic(.medium, trigger: faceTick)
        .onAppear(perform: intro)
        .onChange(of: still) { _, reduced in
            guard reduced else { return }
            introTask?.cancel()
            dragging = false
            angle = (angle / 180).rounded() * 180
        }
        .onDisappear { introTask?.cancel() }
    }

    @ViewBuilder private var target: some View {
        let stage = medal
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        if still {
            Button { flip() } label: { stage }
                .buttonStyle(L05AlbPress())
        } else {
            stage.gesture(drag)
        }
    }

    private var face: CheinCopy {
        let back = Int((angle / 180).rounded()) % 2 != 0
        return back
            ? CheinCopy(zh: "背面，CHEIN，\(badge.meta.zh)", en: "Back, CHEIN, \(badge.meta.en)")
            : CheinCopy(zh: "正面，\(badge.glyph)", en: "Front, \(badge.glyph)")
    }

    private func flip() {
        introTask?.cancel()
        withAnimation(turn()) { angle = ((angle / 180).rounded() + 1) * 180 }
    }

    private var medal: some View {
        ZStack {
            front.modifier(L05AlbSpin(angle: angle, back: false))
            reverse.modifier(L05AlbSpin(angle: angle, back: true))
        }
        .frame(width: medalSide, height: medalSide)
    }

    private var front: some View {
        ZStack {
            CheinColor.primaryText
            RadialGradient(
                stops: [
                    .init(color: CheinColor.primaryFill, location: 0),
                    .init(color: CheinColor.warning, location: 0.45),
                    .init(color: CheinColor.warning.opacity(0.5), location: 1)
                ],
                center: UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                endRadius: medalSide * 0.75
            )
            .hueRotation(.degrees(8))
            Circle()
                .strokeBorder(CheinColor.primaryFill.opacity(0.25), lineWidth: CheinRadius.xs + 2)
            Text(badge.glyph)
                .font(.chein(.largeTitle, weight: .heavy))
                .scaleEffect(72.0 / 34.0)
                .foregroundStyle(CheinColor.primaryText.opacity(0.68))
        }
        .clipShape(Circle())
        .shadow(color: CheinColor.primaryText.opacity(0.6), radius: CheinSpace.sectionTop, y: CheinSpace.sectionTop)
    }

    private var reverse: some View {
        ZStack {
            L05AlbSilver()
            VStack(spacing: 0) {
                Text("CHEIN")
                Text(badge.meta.text(lang))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.body, weight: .heavy))
            .foregroundStyle(CheinColor.primaryText.opacity(0.8))
            .padding(CheinSpace.side)
        }
        .clipShape(Circle())
    }

    private func turn(velocity: CGFloat = 0) -> Animation? {
        guard !still else { return nil }
        if velocity == 0 { return CheinMotion.pop.speed(0.6) }
        return L05Feel.spring(response: 0.36 / 0.6, dampingFraction: 0.78, velocity: velocity)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging {
                    dragging = true
                    moved = false
                    base = angle
                    faceIndex = Int((angle / 180).rounded())
                    introTask?.cancel()
                }
                if abs(value.translation.width) > 4 { moved = true }
                let next = base + Double(value.translation.width) * 0.8
                let face = Int((next / 180).rounded())
                if face != faceIndex {
                    faceIndex = face
                    faceTick += 1
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) { angle = next }
            }
            .onEnded { value in
                dragging = false
                if moved {
                    let projected = base + Double(value.predictedEndTranslation.width) * 0.8
                    let velocity = value.velocity.width * 0.8
                    withAnimation(turn(velocity: velocity)) { angle = (projected / 180).rounded() * 180 }
                } else {
                    spin()
                }
                moved = false
            }
    }

    private func spin() {
        withAnimation(turn()) { angle += 360 }
    }

    private func intro() {
        guard state == "normal", !systemReduce else { return }
        introTask?.cancel()
        introTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, !dragging else { return }
            withAnimation(CheinMotion.pop.speed(0.35)) { angle = 360 }
        }
    }
}

import SwiftUI
import CheinDesign

struct AlbumChips<Tools: View>: View {
    let active: String
    @ViewBuilder var tools: () -> Tools
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var picks = 0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                chips
                Spacer(minLength: CheinRadius.xs)
                tools()
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(spacing: CheinRadius.xs) { chips }
                tools()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .cheinHaptic(.selection, trigger: picks)
    }

    private var chips: some View {
        HStack(spacing: CheinRadius.xs) {
            chip("medal", CheinCopy(zh: "勋章", en: "Badges"), "p3-badge-wall")
            chip("stamp", CheinCopy(zh: "邮票", en: "Stamps"), "p3-stamp-album")
            chip("object", CheinCopy(zh: "藏品", en: "Collection"), "p3-object-cards")
        }
    }

    private func chip(_ key: String, _ title: CheinCopy, _ page: String) -> some View {
        CheinChip(title.text(lang), isOn: active == key) {
            picks += 1
            l05.swap(CheinLink.to(page))
        }
    }
}

struct BadgeWallPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var badge: BadgePick?
    @State private var ringOn = false
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var blocked: Bool { state != "normal" }
    private var ringSize: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "medal") { EmptyView() }
                if blocked {
                    blockedBody
                } else {
                    ScrollView { wall }
                }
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
        .onAppear {
            landed = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 200_000_000)
                ringOn = true
            }
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05Text(copy: CheinCopy(zh: "正在加载勋章", en: "Loading badges"), style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L05Skeleton()
            }
        case "signed-out":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "登录后查看我的勋章", en: "Log in to view my badges"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "勋章数据没有到达", en: "Badge data didn't arrive"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) { state = "normal" }
        case "partial":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "部分勋章数据未到达，当前结果不完整", en: "Some badge data didn't arrive, so the result is incomplete"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) { state = "normal" }
        default:
            L05Status(symbol: "star", title: CheinCopy(zh: "还没有点亮勋章", en: "No badges lit up yet"), actionTitle: CheinCopy(zh: "去探索", en: "Explore")) { l05.open(CheinLink.to("roam-start")) }
        }
    }

    private var wall: some View {
        VStack(alignment: .leading, spacing: 0) {
            ring
            ForEach(Array(L05Badges.groups.enumerated()), id: \.offset) { _, group in
                L05Text(copy: group, style: .subhead, weight: .bold, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(Array(L05Badges.all.enumerated()), id: \.offset) { index, item in
                        if item.group.zh == group.zh {
                            badgeTile(item, index: index)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var ring: some View {
        let total = L05Badges.all.count
        let lit = L05Badges.litCount
        let dots = 24
        let on = Int((Double(lit) / Double(max(total, 1)) * Double(dots)).rounded())
        return ZStack {
            ForEach(0..<dots, id: \.self) { index in
                let litDot = ringOn && index < on
                Circle()
                    .fill(litDot ? CheinColor.sealInk : CheinColor.textPrimary.opacity(0.22))
                    .frame(width: CheinRadius.xs / 2, height: CheinRadius.xs / 2)
                    .scaleEffect(litDot ? 1.3 : 1)
                    .offset(y: -ringSize * 0.46)
                    .rotationEffect(.degrees(Double(index) / Double(dots) * 360))
                    .animation(CheinMotion.push, value: ringOn)
            }
            VStack(spacing: 0) {
                Text("\(lit)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "of \(total)" : "共 \(total)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: ringSize, height: ringSize)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(lang == .en ? "\(lit) of \(total)" : "\(lit) 共 \(total)"))
    }

    private func badgeTile(_ item: L05Badge, index: Int) -> some View {
        L05HitButton {
            badge = BadgePick(id: index)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                ZStack {
                    L05Tone.color(item.tone).opacity(34.0 / 255.0)
                    Text(item.glyph)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(CheinSpace.side * 0.12)
                        .background(L05Tone.color(item.tone), in: Circle())
                        .padding(CheinSpace.side * 0.12)
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .rotationEffect(.degrees(index % 2 == 0 ? -1.5 : 1.5))
                .grayscale(item.locked ? 1 : 0)
                .opacity(item.locked ? 0.55 : 1)
                L05Text(copy: item.name, style: .subhead, weight: .semibold, align: .center)
                L05Text(copy: item.locked ? item.condition : item.meta, style: .caption, color: CheinColor.textTertiary, align: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
            .opacity(reduce || landed ? 1 : 0)
            .offset(y: reduce || landed ? 0 : CheinSpace.side)
            .animation(reduce ? nil : CheinMotion.push.delay(Double(index) * 0.04), value: landed)
        }
        .accessibilityLabel(Text(item.name.text(lang)))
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

    private var badge: L05Badge { L05Badges.all[index] }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L05Text(copy: badge.name, style: .title3, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                CheinGlassClose { close() }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            }
            VStack(spacing: CheinRadius.s) {
                Text(badge.glyph)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                    .background(L05Tone.color(badge.tone), in: Circle())
                    .grayscale(badge.locked ? 1 : 0)
                    .opacity(badge.locked ? 0.55 : 1)
                Text(badge.rarity.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L05Tone.color(badge.tone))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs / 2)
                    .overlay { Capsule().stroke(L05Tone.color(badge.tone), lineWidth: 1) }
                if !badge.detail.zh.isEmpty {
                    L05Text(copy: badge.detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
                }
            }
            .frame(maxWidth: .infinity)
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "获得时间", en: "Earned on"),
                    value: badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit") : badge.meta
                )
                L05Cell(
                    title: badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up") : CheinCopy(zh: "获得条件", en: "How to earn"),
                    subtitle: badge.condition
                )
            }
            .padding(.horizontal, -CheinSpace.side)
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
                    HStack(spacing: CheinRadius.xs) {
                        Text(CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang))
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.right")
                    }
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }
}

struct Badge3DPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var angle = 0.0
    @State private var dragBase = 0.0
    @State private var dragging = false
    @State private var moved = false
    @State private var spinning = false
    @State private var didIntro = false
    @State private var share = false
    @State private var toast: CheinCopy?

    private var badge: L05Badge { L05Badges.all[min(l05.badgeIndex, L05Badges.all.count - 1)] }
    private var interactive: Bool { state == "normal" || state == "reduced" }
    private var animates: Bool { !reduce && spinning }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "徽章", en: "Badges")) {
            if state == "missing-param" {
                L05Status(symbol: "medal", title: CheinCopy(zh: "这个徽章打不开", en: "This badge can't be opened"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    stage
                    L05Text(copy: badge.name, style: .title3, weight: .bold, align: .center)
                    L05Text(copy: badge.rarity, style: .body, color: CheinColor.textSecondary, align: .center)
                    L05Text(copy: hint, style: .caption, color: CheinColor.textTertiary, align: .center)
                        .padding(.horizontal, CheinSpace.side)
                    if interactive {
                        HStack(spacing: CheinSpace.cardGap) {
                            L05HitButton(haptic: .medium) { share = true } label: {
                                HStack(spacing: CheinRadius.xs) {
                                    Image(systemName: "square.and.arrow.up")
                                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            L05BusyButton(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary) {
                                toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Spacer(minLength: 0)
                }
            }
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
        .onAppear { scheduleIntro() }
        .onChange(of: state) { _ in scheduleIntro() }
    }

    @ViewBuilder
    private var stage: some View {
        if state == "loading" {
            Circle()
                .fill(CheinColor.surface)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
        } else if state == "fallback" {
            Text(badge.glyph)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.side, height: CheinSpace.rowHeight * 3 + CheinSpace.side)
                .background(L05Tone.color(badge.tone), in: Circle())
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
        } else {
            medal
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
                .contentShape(Rectangle())
                .gesture(drag)
        }
    }

    private var medal: some View {
        let size = CheinSpace.rowHeight * 3
        return ZStack {
            medalFace(front: true, size: size)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(showingFront ? 1 : 0)
            medalFace(front: false, size: size)
                .rotation3DEffect(.degrees(angle + 180), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(showingFront ? 0 : 1)
        }
        .animation(animates ? CheinMotion.push : nil, value: angle)
    }

    private func medalFace(front: Bool, size: CGFloat) -> some View {
        ZStack {
            if front {
                RadialGradient(
                    colors: [CheinColor.warning, CheinColor.warning.opacity(0.72), CheinColor.ground],
                    center: UnitPoint(x: 0.35, y: 0.3),
                    startRadius: 0,
                    endRadius: size
                )
                Circle()
                    .stroke(CheinColor.textPrimary.opacity(0.25), lineWidth: CheinRadius.s)
                    .padding(CheinRadius.s)
                Text(badge.glyph)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            } else {
                RadialGradient(
                    colors: [CheinColor.primaryFill, CheinColor.secondaryFill, CheinColor.surface],
                    center: UnitPoint(x: 0.6, y: 0.3),
                    startRadius: 0,
                    endRadius: size
                )
                VStack(spacing: CheinRadius.xs) {
                    Text("CHEIN")
                        .font(.chein(.body, weight: .bold))
                    Text(badge.meta.text(lang))
                        .font(.chein(.caption))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.primaryText)
                .padding(CheinSpace.side)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var showingFront: Bool {
        var turn = angle.truncatingRemainder(dividingBy: 360)
        if turn < 0 { turn += 360 }
        return turn <= 90 || turn >= 270
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging {
                    dragging = true
                    moved = false
                    dragBase = angle
                    spinning = false
                }
                if abs(value.translation.width) > 4 { moved = true }
                angle = dragBase + Double(value.translation.width) * 0.8
            }
            .onEnded { _ in
                dragging = false
                if !moved {
                    spinning = animatesTurn
                    angle += 360
                } else {
                    spinning = animatesTurn
                    angle = (angle / 180).rounded() * 180
                }
                dragBase = angle
                moved = false
            }
    }

    private var animatesTurn: Bool { !reduce }

    private var hint: CheinCopy {
        switch state {
        case "loading": CheinCopy(zh: "正在准备 3D 徽章…", en: "Preparing 3D badge…")
        case "fallback": CheinCopy(zh: "静态预览", en: "Static preview")
        case "reduced": CheinCopy(zh: "已减少动态效果", en: "Reduced motion on")
        default: CheinCopy(zh: "点一下转一圈，左右拖动", en: "Tap to spin once, drag left or right")
        }
    }

    private func scheduleIntro() {
        guard state == "normal", !reduce, !didIntro else { return }
        didIntro = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard state == "normal", !reduce, !dragging else { return }
            spinning = true
            angle = 360
            dragBase = 360
        }
    }
}

struct StampAlbumPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var openStamp: L05Stamp?
    @State private var veilOn = false
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var blocked: Bool { ["signed-out", "no-permission", "error", "loading", "empty"].contains(state) }
    private var stamps: [L05Stamp] {
        state == "normal" ? L05Stamps.all : Array(L05Stamps.all.prefix(6))
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "stamp") { EmptyView() }
                if blocked {
                    blockedBody
                } else {
                    ScrollView { collage }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !blocked {
                    L05HitButton(haptic: .medium) { l05.open(CheinLink.to("p3-stamp-camera")) } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                            .background(CheinColor.primaryFill, in: Circle())
                    }
                    .padding(.trailing, CheinSpace.side + CheinRadius.xs)
                    .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
                    .accessibilityLabel(Text(CheinCopy(zh: "打开集邮相机", en: "Open stamp camera").text(lang)))
                }
            }
        }
        .overlay {
            if let stamp = openStamp {
                ZStack {
                    CheinColor.primaryText.opacity(veilOn ? 0.82 : 0).ignoresSafeArea()
                    VStack(spacing: CheinSpace.cardGap) {
                        PerfStamp(tone: L05Tone.color(stamp.tone))
                            .frame(width: CheinSpace.rowHeight * 4 + CheinRadius.s, height: CheinSpace.rowHeight * 5 + CheinRadius.s)
                            .rotationEffect(.degrees(-3))
                        L05Text(copy: stamp.place, style: .title3, weight: .bold, align: .center)
                        L05Text(
                            copy: CheinCopy(zh: "\(stamp.date) · 点任意处返回", en: "\(stamp.date) · Tap anywhere to go back"),
                            style: .caption,
                            color: CheinColor.textSecondary,
                            align: .center
                        )
                    }
                    .padding(CheinSpace.side)
                    .scaleEffect(veilOn ? 1 : 0.5)
                    .rotationEffect(.degrees(veilOn ? 0 : -8))
                }
                .contentShape(Rectangle())
                .onAppear { openVeil() }
                .onTapGesture { closeVeil() }
            }
        }
        .onAppear { landed = true }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Log in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"))
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "集邮册无法打开", en: "Can't open the stamp album"), actionTitle: CheinCopy(zh: "重新载入", en: "Reload")) { state = "normal" }
        case "loading":
            L05Skeleton(rows: 3)
        default:
            L05Status(symbol: "camera", title: CheinCopy(zh: "还没有邮票", en: "No stamps yet"), actionTitle: CheinCopy(zh: "打开集邮相机", en: "Open stamp camera")) { l05.open(CheinLink.to("p3-stamp-camera")) }
        }
    }

    private var collage: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                Text("\(stamps.count)")
                    .font(.chein(.largeTitle, weight: .light))
                    .foregroundStyle(CheinColor.textPrimary)
                if lang != .en {
                    L05Text(copy: CheinCopy(zh: "枚", en: ""), style: .subhead, color: CheinColor.textSecondary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(Array(stamps.enumerated()), id: \.element.id) { index, stamp in
                        let box = stampBox(index, width: width)
                        L05HitButton { openStamp = stamp } label: {
                            PerfStamp(tone: L05Tone.color(stamp.tone))
                                .frame(width: box.width, height: box.height)
                        }
                        .rotationEffect(.degrees(box.turn))
                        .offset(x: box.x, y: landed || reduce ? box.y : box.y + CheinSpace.side)
                        .zIndex(Double(index))
                        .opacity(openStamp?.id == stamp.id ? 0 : (landed || reduce ? 1 : 0))
                        .animation(reduce ? nil : CheinMotion.push.delay(Double(index) * 0.06), value: landed)
                        .accessibilityLabel(Text(CheinCopy(zh: "\(stamp.place.zh) 的邮票", en: "\(stamp.place.en)’s stamp").text(lang)))
                    }
                }
            }
            .aspectRatio(390 / stageHeight(stamps.count), contentMode: .fit)
            if state == "next-page" {
                L05Text(copy: CheinCopy(zh: "正在读取下一页", en: "Reading next page"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            } else if state == "page-failed" {
                L05HitButton { state = "normal" } label: {
                    L05Text(copy: CheinCopy(zh: "这一页没读到 · 点此重试", en: "Couldn't read this page · Tap to retry"), style: .caption, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                }
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private func stampBox(_ index: Int, width: CGFloat) -> (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, turn: Double) {
        let scale = width / 390
        let x = (14 + CGFloat(index % 3) * 112 + CGFloat((index * 17) % 20)) * scale
        let y = (10 + CGFloat(index / 3) * 150 + CGFloat((index * 29) % 24)) * scale
        return (x, y, 100 * scale, 124 * scale, Double((index * 37) % 21) - 10)
    }

    private func stageHeight(_ count: Int) -> CGFloat {
        CGFloat((count + 2) / 3) * 150 + 40
    }

    private func openVeil() {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { veilOn = false }
        withAnimation(reduce ? nil : CheinMotion.push) { veilOn = true }
    }

    private func closeVeil() {
        withAnimation(reduce ? nil : CheinMotion.push, completionCriteria: .logicallyComplete) {
            veilOn = false
        } completion: {
            openStamp = nil
        }
    }
}

private struct PerfStamp: View {
    let tone: Color

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.primaryFill
                tone.padding(7)
                Canvas { context, size in
                    let step: CGFloat = 10
                    let radius: CGFloat = 3
                    func punch(_ point: CGPoint) {
                        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(CheinColor.ground))
                    }
                    var x: CGFloat = 0
                    while x <= size.width {
                        punch(CGPoint(x: x, y: 0))
                        punch(CGPoint(x: x, y: size.height))
                        x += step
                    }
                    var y: CGFloat = step
                    while y < size.height {
                        punch(CGPoint(x: 0, y: y))
                        punch(CGPoint(x: size.width, y: y))
                        y += step
                    }
                }
                .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

struct StampCameraPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var ask: L05Ask?
    @State private var flash = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var saveTask: Task<Void, Never>?

    private var shot: Bool { state == "shot" || state == "saving" || state == "save-error" }

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [CheinColor.surface, CheinColor.ground],
                center: .top,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 8
            )
            .ignoresSafeArea()
            VStack(spacing: 0) {
                finder
                    .frame(height: CheinSpace.rowHeight * 7)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
                if state == "normal" {
                    Spacer(minLength: CheinSpace.side)
                    shutter
                    Spacer(minLength: CheinSpace.sectionTop)
                } else if shot {
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(CheinCopy(zh: "重拍", en: "Retake").text(lang), kind: .secondary, enabled: state != "saving") { state = "normal" }
                        CheinButton(
                            state == "saving" ? CheinCopy(zh: "存入中…", en: "Saving…").text(lang) : CheinCopy(zh: "存入集邮册", en: "Save to stamp album").text(lang),
                            enabled: state != "saving"
                        ) { state = "saving" }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap)
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: 0)
                }
            }
        }
        .l05PopAsk($ask)
        .onAppear { if state == "saving" { armSave() } }
        .onChange(of: state) { value in
            guard value == "saving" else {
                saveTask?.cancel()
                return
            }
            armSave()
        }
        .onDisappear { saveTask?.cancel() }
    }

    private var finder: some View {
        ZStack {
            CheinRadius.continuous(CheinRadius.l)
                .fill(state == "cam-denied" ? CheinColor.ground : L05Tone.color(3))
            if state == "cam-denied" {
                VStack(spacing: CheinSpace.cardGap) {
                    L05Text(copy: CheinCopy(zh: "相机没有打开", en: "Camera didn’t open"), style: .title3, weight: .bold, align: .center)
                    L05Text(copy: CheinCopy(zh: "需要相机权限才能拍邮票", en: "Camera permission is needed to capture stamps"), style: .subhead, color: CheinColor.textSecondary, align: .center)
                    CheinButton(CheinCopy(zh: "去设置里开启", en: "Turn on in Settings").text(lang)) {
                        ask = L05Ask(
                            title: CheinCopy(zh: "去设置里开启相机？", en: "Turn on camera in Settings?"),
                            message: nil,
                            confirm: CheinCopy(zh: "去设置", en: "Go to settings"),
                            destructive: false
                        ) { state = "normal" }
                    }
                }
                .padding(CheinSpace.side)
            } else if state == "normal" {
                L05Text(
                    copy: CheinCopy(zh: "邮票比例 4 : 5 · 双指缩放", en: "Stamp ratio 4 : 5 · Pinch to zoom"),
                    style: .caption,
                    color: CheinColor.textPrimary,
                    align: .center
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, CheinRadius.s)
            }
            CheinColor.textPrimary
                .opacity(flash ? 0.92 : 0)
                .animation(reduce ? nil : CheinMotion.glass, value: flash)
                .allowsHitTesting(false)
            if state == "save-error" {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: CheinCopy(zh: "没有存进去", en: "Not saved"), style: .subhead, weight: .semibold, color: CheinColor.destructive)
                        L05Text(copy: CheinCopy(zh: "网络开小差了，照片还在", en: "Network hiccup; your photo is still here"), style: .caption, color: CheinColor.textSecondary)
                    }
                    L05BusyButton(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary) { state = "saving" }
                        .frame(maxWidth: CheinSpace.rowHeight * 2)
                }
                .padding(CheinRadius.s)
                .background(CheinColor.primaryText.opacity(0.75), in: CheinRadius.continuous(CheinRadius.s))
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            CheinGlassClose { l05.back() }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    private var shutter: some View {
        let side = CheinSpace.rowHeight + CheinRadius.s
        return L05HitButton(haptic: .medium) { shoot() } label: {
            ZStack {
                Circle().fill(CheinColor.textPrimary.opacity(0.25))
                Circle().stroke(CheinColor.textPrimary, lineWidth: 5)
                Circle().fill(CheinColor.textPrimary).padding(CheinRadius.s)
            }
            .frame(width: side, height: side)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
    }

    private func shoot() {
        flash = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            flash = false
            state = "shot"
        }
    }

    private func armSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, state == "saving" else { return }
            l05.notice(CheinCopy(zh: "已存入集邮册", en: "Saved to stamp album"))
            l05.back()
        }
    }
}

struct ObjectCardsPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var sheet: ObjectSheet?
    @State private var toast: CheinCopy?
    @State private var dropped = false

    private var blocked: Bool { ["signed-out", "no-permission", "error", "loading"].contains(state) }
    private var filterKey: String {
        if state == "filtered" { return "food" }
        if state == "filtered-empty" { return "daily" }
        return "all"
    }
    private var filterName: CheinCopy {
        L05Objects.categories.first { $0.key == filterKey }?.name ?? CheinCopy(zh: "全部", en: "All")
    }
    private var objects: [L05Object] {
        if state == "filtered" { return L05Objects.all.filter { $0.key == "food" } }
        return L05Objects.all
    }
    private var tile: CGFloat { CheinSpace.rowHeight + CheinRadius.l }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "object") { tools }
                if blocked {
                    blockedBody
                } else if state == "empty" || state == "filtered-empty" {
                    emptyPile
                } else {
                    pile
                }
            }
        }
        .overlay {
            if case .categories = sheet {
                L05SheetHost(full: false, token: "categories", onDismiss: { sheet = nil }) {
                    categorySheet
                }
            } else if sheet != nil {
                ObjectSheetStack(sheet: $sheet) { toast = $0 }
            }
        }
        .l05Toast($toast)
        .onAppear { dropped = true }
    }

    private var tools: some View {
        HStack(spacing: CheinRadius.xs) {
            L05HitButton { sheet = .categories } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: L05Objects.categories.first { $0.key == filterKey }?.symbol ?? "square.grid.2x2")
                        .font(.chein(.footnote, weight: .semibold))
                    L05Text(copy: filterName, style: .footnote, weight: .semibold, color: filterKey == "all" ? CheinColor.textPrimary : CheinColor.primaryText)
                }
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.hit)
                .background(filterKey == "all" ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
            }
            if state == "normal" || state == "gathered" {
                L05HitButton { state = state == "gathered" ? "normal" : "gathered" } label: {
                    Image(systemName: "sparkles")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(state == "gathered" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .background(state == "gathered" ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "聚成一团", en: "Huddle up").text(lang)))
            }
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Log in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"))
        case "error":
            VStack(spacing: CheinRadius.xs) {
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "藏品册无法打开", en: "Couldn’t open the collection"))
                L05Text(copy: CheinCopy(zh: "正在返回…", en: "Going back…"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            }
        default:
            L05Skeleton(rows: 3)
        }
    }

    private var emptyPile: some View {
        ZStack {
            ground
            L05Status(
                symbol: "bag",
                title: state == "empty"
                    ? CheinCopy(zh: "还没有收过东西", en: "You haven't collected anything yet")
                    : CheinCopy(zh: "这一类还没收过东西", en: "You haven't collected anything in this category yet")
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var pile: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ground
                    .frame(width: geo.size.width, height: geo.size.height)
                ForEach(Array(objects.enumerated()), id: \.element.id) { index, object in
                    let place = spot(index, in: geo.size)
                    let drop = (dropped || reduce) ? 0 : -(geo.size.height + tile)
                    L05HitButton { sheet = .card(object.id) } label: {
                        objectTile(object)
                    }
                    .rotationEffect(.degrees((dropped || reduce) ? place.turn : -40))
                    .offset(x: place.point.x - tile / 2, y: place.point.y - tile / 2 + drop)
                    .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.12), value: dropped)
                    .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.12), value: state)
                    .accessibilityLabel(Text(object.title.text(lang)))
                }
            }
        }
    }

    private var ground: some View {
        VStack {
            Spacer()
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.15))
                .frame(height: 1)
                .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func spot(_ index: Int, in size: CGSize) -> (point: CGPoint, turn: Double) {
        let scaleX = size.width / 360
        let scaleY = max(size.height, 1) / 520
        if state == "gathered" {
            let x = (130 + CGFloat((index * 13) % 40) - 20) * scaleX + tile / 2
            let y = (200 + CGFloat((index * 17) % 40) - 20) * scaleY + tile / 2
            return (CGPoint(x: x, y: y), Double(index * 51))
        }
        let x = (10 + CGFloat((index * 97) % 260)) * scaleX + tile / 2
        let y = (400 - CGFloat(index / 4) * 70 - CGFloat((index * 31) % 30)) * scaleY + tile / 2
        return (CGPoint(x: x, y: y), Double((index * 53) % 50) - 25)
    }

    private func objectTile(_ object: L05Object) -> some View {
        Image(systemName: object.symbol)
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: tile, height: tile)
            .background(L05Tone.color(object.tone), in: CheinRadius.continuous(CheinRadius.m))
    }

    private var categorySheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "分类", en: "Category"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                ForEach(L05Objects.categories) { category in
                    L05HitButton {
                        if category.key == "all" { state = "normal" }
                        else if category.key == "food" { state = "filtered" }
                        else { state = "filtered-empty" }
                        sheet = nil
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: category.symbol)
                                .font(.chein(.title3))
                                .foregroundStyle(selected(category) ? CheinColor.primaryText : CheinColor.textPrimary)
                            L05Text(
                                copy: category.name,
                                style: .caption,
                                weight: .semibold,
                                color: selected(category) ? CheinColor.primaryText : CheinColor.textPrimary,
                                align: .center
                            )
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(CheinRadius.xs)
                        .background(selected(category) ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func selected(_ category: L05Category) -> Bool {
        category.key == "all"
    }
}

struct ObjectDetailSheet: View {
    let object: L05Object
    var rename: () -> Void
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var flipped = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: object.title, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            VStack(spacing: CheinRadius.xs) {
                L05HitButton { flipped.toggle() } label: {
                    ZStack {
                        cardFace(front: true)
                            .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                            .opacity(flipped ? 0 : 1)
                        cardFace(front: false)
                            .rotation3DEffect(.degrees(flipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                            .opacity(flipped ? 1 : 0)
                    }
                    .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                    .animation(CheinMotion.push, value: flipped)
                }
                L05Text(copy: CheinCopy(zh: "点一下翻面", en: "Tap to flip"), style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity)
            L05Group {
                L05HitButton(action: rename) {
                    infoRow(symbol: "pencil", tone: CheinColor.accent, title: CheinCopy(zh: "名称", en: "Name"), value: object.title)
                }
                infoRow(symbol: "line.3.horizontal.decrease.circle", tone: CheinColor.warning, title: CheinCopy(zh: "分类", en: "Category"), value: object.category)
            }
            .padding(.horizontal, -CheinSpace.side)
            L05Section(title: CheinCopy(zh: "物品信息", en: "Item info"))
            L05Group {
                L05HitButton { l05.open(CheinLink.to("poi-detail")) } label: {
                    infoRow(symbol: "mappin", tone: CheinColor.success, title: CheinCopy(zh: "地点", en: "Place"), value: object.place)
                }
            }
            .padding(.horizontal, -CheinSpace.side)
            if object.generating {
                L05Text(copy: CheinCopy(zh: "3D 生成中", en: "3D generating"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func cardFace(front: Bool) -> some View {
        ZStack {
            RadialGradient(
                colors: [CheinColor.surface, CheinColor.ground],
                center: .center,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 2
            )
            if front {
                Image(systemName: object.symbol)
                    .font(.chein(.largeTitle, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else {
                L05Text(copy: object.place, style: .subhead, weight: .semibold, align: .center)
                    .padding(CheinSpace.side)
            }
        }
        .clipShape(Circle())
    }

    private func infoRow(symbol: String, tone: Color, title: CheinCopy, value: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .background(tone, in: Circle())
            L05Text(copy: title, style: .body)
            Spacer(minLength: CheinRadius.xs)
            L05Text(copy: value, style: .body, color: CheinColor.textSecondary, align: .trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
    }
}

struct RenameSheet: View {
    let object: L05Object
    var onDone: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var note = ""
    @State private var saving = false
    @State private var saveTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "改名", en: "Rename"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: CheinCopy(zh: "卡名", en: "Card name"), style: .footnote, color: CheinColor.textSecondary)
                TextField(CheinCopy(zh: "给这张卡起个名字", en: "Name this card").text(lang), text: $name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(note.isEmpty ? CheinColor.surface : CheinColor.destructive.opacity(0.2), in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: name) { value in
                        if value.count > 64 { name = String(value.prefix(64)) }
                        if !note.isEmpty { note = "" }
                    }
                HStack(alignment: .top) {
                    Text(note)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.xs)
                    Text("\(name.count)/64")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            CheinButton(
                CheinCopy(zh: "保存", en: "Save").text(lang),
                kind: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .secondary : .primary,
                enabled: !saving
            ) { save() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
        .onAppear { name = CheinCopy(zh: "外滩夜行票根", en: "Bund Night Walk ticket stub").text(lang) }
        .onDisappear { saveTask?.cancel() }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            note = CheinCopy(zh: "名字不能为空", en: "Name can't be empty").text(lang)
            return
        }
        note = ""
        saving = true
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            onDone(CheinCopy(zh: "已改名为「\(trimmed)」", en: "Renamed to “\(trimmed)”"))
        }
    }
}

fileprivate enum ObjectSheet: Identifiable {
    case categories
    case card(String)
    case rename(String)
    var id: String {
        switch self {
        case .categories: "categories"
        case .card(let id): "card-\(id)"
        case .rename(let id): "rename-\(id)"
        }
    }
}

enum L05SheetMath {
    static func rubber(_ raw: CGFloat) -> CGFloat {
        if raw < 0 { return -min(pow(-raw, 0.7), CheinSpace.rowHeight) }
        return raw
    }

    static func fade(_ shift: CGFloat, _ travel: CGFloat) -> CGFloat {
        max(0, 1 - max(0, shift) / max(travel, 1))
    }
}

struct L05SheetHost<Content: View>: View {
    var full: Bool
    var token: String
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @State private var presented = false
    @State private var drag: CGFloat = 0
    @State private var closing = false
    @State private var dismisses = 0
    @State private var seen = ""

    var body: some View {
        GeometryReader { geo in
            let travel = full ? max(geo.size.height - CheinSpace.hit, 1) : geo.size.height * 0.62
            let shift = presented ? L05SheetMath.rubber(drag) : travel
            let fade = L05SheetMath.fade(shift, travel)
            ZStack(alignment: .bottom) {
                CheinColor.primaryText.opacity(0.5 * fade)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close(travel) }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                L05SheetPanel(
                    full: full,
                    sunk: false,
                    shift: shift,
                    presented: presented,
                    travel: travel,
                    enabled: true,
                    onDrag: { follow($0) },
                    onRelease: { release($0, travel) },
                    content: content
                )
            }
        }
        .ignoresSafeArea()
        .cheinHaptic(.light, trigger: dismisses)
        .onAppear { play(token) }
        .onChange(of: token) { _, value in play(value) }
    }

    private func follow(_ raw: CGFloat) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { drag = raw }
    }

    private func release(_ predicted: CGFloat, _ travel: CGFloat) {
        if predicted > travel / 2 {
            close(travel)
        } else {
            withAnimation(reduce ? nil : CheinMotion.sheet) { drag = 0 }
        }
    }

    private func play(_ value: String) {
        guard seen != value else { return }
        seen = value
        closing = false
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            presented = false
            drag = 0
        }
        withAnimation(reduce ? nil : CheinMotion.sheet) { presented = true }
    }

    private func close(_ travel: CGFloat) {
        guard !closing else { return }
        closing = true
        dismisses += 1
        withAnimation(reduce ? nil : CheinMotion.sheet, completionCriteria: .logicallyComplete) {
            drag = travel
            presented = false
        } completion: {
            onDismiss()
        }
    }
}

struct L05SheetPanel<Content: View>: View {
    var full: Bool
    var sunk: Bool
    var shift: CGFloat
    var presented: Bool
    var travel: CGFloat
    var enabled: Bool
    var onDrag: (CGFloat) -> Void
    var onRelease: (CGFloat) -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(spacing: 0) {
            grabber
            content()
                .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
                .overlay(alignment: .top) { headerStrip }
        }
        .frame(maxWidth: .infinity)
        .frame(height: full ? travel : nil, alignment: .top)
        .frame(maxHeight: full ? nil : travel, alignment: .top)
        .background { glass }
        .clipShape(shape)
        .padding(.horizontal, full ? 0 : CheinRadius.xs)
        .padding(.bottom, full ? 0 : CheinRadius.xs)
        .offset(y: sunk ? CheinRadius.xs : shift)
        .scaleEffect(sunk ? 0.92 : 1, anchor: .bottom)
        .brightness(sunk ? -0.2 : 0)
        .animation(reduce ? nil : CheinMotion.sheet, value: sunk)
        .allowsHitTesting(enabled && !sunk)
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(
                topLeading: CheinRadius.sheet,
                bottomLeading: full ? 0 : CheinRadius.sheet,
                bottomTrailing: full ? 0 : CheinRadius.sheet,
                topTrailing: CheinRadius.sheet
            ),
            style: .continuous
        )
    }

    private var glass: some View {
        ZStack {
            CheinColor.ground.opacity(0.66)
            Rectangle().fill(.ultraThinMaterial)
        }
        .opacity(sunk || presented ? 1 : 0)
        .animation(reduce ? nil : CheinMotion.glass, value: presented)
    }

    private var grabber: some View {
        Capsule()
            .fill(CheinColor.textPrimary.opacity(0.3))
            .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs / 2)
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.hit)
            .contentShape(Rectangle())
            .gesture(pull)
            .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang)))
            .accessibilityAddTraits(.isButton)
    }

    private var headerStrip: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(height: CheinSpace.hit)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(pull)
            Color.clear
                .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                .allowsHitTesting(false)
        }
    }

    private var pull: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in onDrag(value.translation.height) }
            .onEnded { value in onRelease(value.predictedEndTranslation.height) }
    }
}

private struct ObjectSheetStack: View {
    @Binding var sheet: ObjectSheet?
    var onToast: (CheinCopy) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @State private var presented = false
    @State private var drag: CGFloat = 0
    @State private var closing = false
    @State private var dismisses = 0

    private var objectID: String? {
        switch sheet {
        case .card(let id), .rename(let id): id
        default: nil
        }
    }
    private var renameID: String? {
        if case .rename(let id) = sheet { return id }
        return nil
    }
    private var token: String { sheet?.id ?? "" }

    var body: some View {
        GeometryReader { geo in
            let travel = max(geo.size.height - CheinSpace.hit, 1)
            let shift = presented ? L05SheetMath.rubber(drag) : travel
            let fade = L05SheetMath.fade(shift, travel)
            ZStack(alignment: .bottom) {
                CheinColor.primaryText.opacity(0.5 * fade)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close(travel) }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                if let id = objectID {
                    L05SheetPanel(full: true, sunk: renameID != nil, shift: shift, presented: presented, travel: travel, enabled: renameID == nil, onDrag: follow, onRelease: { release($0, travel) }) {
                        ScrollView {
                            if let object = L05Objects.all.first(where: { $0.id == id }) {
                                ObjectDetailSheet(object: object) { sheet = .rename(id) }
                            }
                        }
                    }
                    .zIndex(1)
                }
                if let id = renameID {
                    L05SheetPanel(full: true, sunk: false, shift: shift, presented: presented, travel: travel, enabled: true, onDrag: follow, onRelease: { release($0, travel) }) {
                        if let object = L05Objects.all.first(where: { $0.id == id }) {
                            RenameSheet(object: object) { outcome in
                                sheet = nil
                                onToast(outcome)
                            }
                        }
                    }
                    .zIndex(2)
                }
            }
        }
        .ignoresSafeArea()
        .cheinHaptic(.light, trigger: dismisses)
        .onAppear { play() }
        .onChange(of: token) { old, new in
            if old.hasPrefix("rename-"), new.hasPrefix("card-") { return }
            play()
        }
    }

    private func follow(_ raw: CGFloat) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { drag = raw }
    }

    private func release(_ predicted: CGFloat, _ travel: CGFloat) {
        if predicted > travel / 2 {
            close(travel)
        } else {
            withAnimation(reduce ? nil : CheinMotion.sheet) { drag = 0 }
        }
    }

    private func play() {
        closing = false
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            presented = false
            drag = 0
        }
        withAnimation(reduce ? nil : CheinMotion.sheet) { presented = true }
    }

    private func close(_ travel: CGFloat) {
        guard !closing else { return }
        closing = true
        dismisses += 1
        let next: ObjectSheet? = {
            if case .rename(let id) = sheet { return .card(id) }
            return nil
        }()
        withAnimation(reduce ? nil : CheinMotion.sheet, completionCriteria: .logicallyComplete) {
            drag = travel
            presented = false
        } completion: {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                drag = 0
                presented = true
                closing = false
            }
            sheet = next
        }
    }
}

private struct L05PopAsk: ViewModifier {
    @Binding var ask: L05Ask?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    @State private var closing = false

    func body(content: Content) -> some View {
        content.overlay {
            if ask != nil {
                ZStack {
                    CheinColor.primaryText.opacity(shown ? 0.72 : 0)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss() }
                    if let item = ask {
                        L05AskCard(ask: item) { dismiss() }
                            .scaleEffect(shown ? 1 : 1.08)
                            .opacity(shown ? 1 : 0)
                    }
                }
                .onAppear {
                    closing = false
                    var tx = Transaction()
                    tx.disablesAnimations = true
                    withTransaction(tx) { shown = false }
                    withAnimation(reduce ? nil : CheinMotion.pop) { shown = true }
                }
            }
        }
    }

    private func dismiss() {
        guard !closing else { return }
        closing = true
        withAnimation(reduce ? nil : CheinMotion.pop, completionCriteria: .logicallyComplete) {
            shown = false
        } completion: {
            ask = nil
            closing = false
        }
    }
}

extension View {
    func l05PopAsk(_ ask: Binding<L05Ask?>) -> some View {
        modifier(L05PopAsk(ask: ask))
    }
}

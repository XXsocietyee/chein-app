import SwiftUI
import CheinDesign

// p3-stamp-album (collage, fly-to-veil zoom, FAB) and p3-stamp-camera. Prototype: proto/pages/roam-journey/p3.js.

struct StampAlbumPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var openStamp: L05Stamp?
    @State private var veilOn = false

    private var collageStates: Bool { state == "normal" || state == "next-page" || state == "page-failed" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "stamp") { EmptyView() }
                ZStack(alignment: .top) {
                    stateBody
                        .id(state)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(reduce ? nil : CheinMotion.glass, value: state)
            }
            .overlay(alignment: .bottomTrailing) {
                if collageStates { fab }
            }
            .ignoresSafeArea(.container, edges: collageStates ? .bottom : [])
        }
        .accessibilityHidden(openStamp != nil)
        .overlay { veil }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch state {
        case "signed-out":
            ScrollView {
                L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Log in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Log in"), boxed: true) {
                    l05.open(CheinLink.to("login"))
                }
            }
        case "no-permission":
            ScrollView {
                L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"), boxed: true)
            }
        case "error":
            ScrollView {
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "集邮册无法打开", en: "Can't open the stamp album"), actionTitle: CheinCopy(zh: "重新载入", en: "Reload"), boxed: true, busy: true) {
                    state = "normal"
                }
            }
        case "loading":
            ScrollView { L05AlbSkeletonCards() }
                .scrollDisabled(true)
        case "empty":
            ScrollView {
                L05Status(symbol: "camera", title: CheinCopy(zh: "还没有邮票", en: "No stamps yet"), actionTitle: CheinCopy(zh: "打开集邮相机", en: "Open stamp camera"), boxed: true) {
                    l05.open(CheinLink.to("p3-stamp-camera"))
                }
            }
        default:
            ScrollView {
                L05AlbCollage(
                    stamps: state == "normal" ? L05Stamps.all : Array(L05Stamps.all.prefix(6)),
                    state: state,
                    hidden: openStamp?.id,
                    retry: { state = "normal" },
                    fly: present
                )
            }
        }
    }

    /// §fab: 52 pt white disc, 20 pt from the trailing edge, 40 pt from the bottom, presses to 0.9.
    private var fab: some View {
        L05AlbTap(scale: 0.9, haptic: .medium) { l05.open(CheinLink.to("p3-stamp-camera")) } label: {
            Image(systemName: "plus")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Circle())
                .shadow(color: CheinColor.primaryText.opacity(0.5), radius: CheinRadius.s, y: CheinRadius.xs)
        }
        .padding(.trailing, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.bottom, CheinSpace.sectionTop + CheinRadius.xs + 2)
        .accessibilityLabel(Text(CheinCopy(zh: "打开集邮相机", en: "Open stamp camera").text(lang)))
    }

    /// §veil: 82 % black fades in (0.3 s) while the stamp springs from scale 0.5 / −8° to rest; any tap closes it.
    @ViewBuilder
    private var veil: some View {
        if let stamp = openStamp {
            ZStack {
                CheinColor.primaryText.opacity(veilOn ? 0.82 : 0)
                    .animation(reduce ? nil : CheinMotion.glass, value: veilOn)
                    .ignoresSafeArea()
                VStack(spacing: CheinRadius.s) {
                    L05AlbPerf(picture: stamp.picture)
                        .frame(width: CheinSpace.rowHeight * 4 + CheinRadius.s, height: CheinSpace.rowHeight * 5 + CheinRadius.xs + 2)
                        .rotationEffect(.degrees(-3))
                    L05Text(copy: stamp.place, style: .body, weight: .bold, align: .center)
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
                .opacity(veilOn ? 1 : 0)
                .animation(reduce ? nil : CheinMotion.pop.speed(0.8), value: veilOn)
            }
            .contentShape(Rectangle())
            .onTapGesture { closeVeil() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(CheinCopy(
                zh: "关闭邮票预览，\(stamp.place.zh)，\(stamp.date)",
                en: "Close stamp preview, \(stamp.place.en), \(stamp.date)"
            ).text(lang)))
            .accessibilityAction { closeVeil() }
            .accessibilityAction(.escape) { closeVeil() }
            .onAppear {
                Task { @MainActor in veilOn = true }
            }
        }
    }

    private func present(_ stamp: L05Stamp) {
        guard openStamp == nil else { return }
        veilOn = false
        openStamp = stamp
    }

    private func closeVeil() {
        guard veilOn else { return }
        veilOn = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            openStamp = nil
        }
    }
}

/// The scattered collage: three columns, `x = 14 + col·112 + (i·17 % 20)`, `y = 10 + row·150 + (i·29 % 24)`,
/// `rotate((i·37 % 21) − 10)`, 100 × 124 stamps; each rises in (rjin 0.6 s spring) with a 60 ms stagger.
private struct L05AlbCollage: View {
    let stamps: [L05Stamp]
    let state: String
    let hidden: String?
    var retry: () -> Void
    var fly: (L05Stamp) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var landed = false
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 44

    /// Prototype phone width the collage coordinates were laid out for.
    private let canvas: CGFloat = 402

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                Text("\(stamps.count)")
                    .font(.system(size: countSize, weight: .light))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                L05Text(copy: CheinCopy(zh: "枚", en: "pcs"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
            GeometryReader { geo in
                let scale = geo.size.width / canvas
                ZStack(alignment: .topLeading) {
                    ForEach(Array(stamps.enumerated()), id: \.element.id) { index, stamp in
                        let box = stampBox(index, scale: scale)
                        let shown = landed || reduce
                        L05HitButton(haptic: .light) { fly(stamp) } label: {
                            L05AlbPerf(picture: stamp.picture)
                                .frame(width: box.width, height: box.height)
                        }
                        .rotationEffect(.degrees(shown ? box.turn : 0))
                        .offset(x: box.x, y: shown ? box.y : box.y + CheinSpace.side)
                        .opacity(hidden == stamp.id ? 0 : (shown ? 1 : 0))
                        .zIndex(Double(index))
                        .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.06), value: landed)
                        .accessibilityLabel(Text(CheinCopy(zh: "\(stamp.place.zh) 的邮票", en: "\(stamp.place.en)’s stamp").text(lang)))
                    }
                }
            }
            .aspectRatio(canvas / stageHeight, contentMode: .fit)
            footer
            Color.clear.frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent + 4)
        }
        .onAppear { landed = true }
    }

    @ViewBuilder
    private var footer: some View {
        if state == "next-page" {
            L05Text(copy: CheinCopy(zh: "正在读取下一页", en: "Reading next page"), style: .caption, color: CheinColor.textTertiary, align: .center)
                .frame(maxWidth: .infinity)
        } else if state == "page-failed" {
            L05HitButton(action: retry) {
                L05Text(copy: CheinCopy(zh: "这一页没读到 · 点此重试", en: "Couldn't read this page · Tap to retry"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
            }
        }
    }

    private var stageHeight: CGFloat {
        CGFloat((stamps.count + 2) / 3) * 150 + 40
    }

    private func stampBox(_ index: Int, scale: CGFloat) -> (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, turn: Double) {
        let x = (14 + CGFloat(index % 3) * 112 + CGFloat((index * 17) % 20)) * scale
        let y = (10 + CGFloat(index / 3) * 150 + CGFloat((index * 29) % 24)) * scale
        return (x, y, 100 * scale, 124 * scale, Double((index * 37) % 21) - 10)
    }
}

struct StampCameraPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var ask: L05Ask?
    @State private var flash = 0.0
    @State private var sway = false
    @State private var shooting = false
    @State private var shotTask: Task<Void, Never>?
    @State private var saveTask: Task<Void, Never>?

    private var shot: Bool { state == "shot" || state == "saving" || state == "save-error" }
    private var cardHeight: CGFloat { CheinSpace.rowHeight * 7 + CheinRadius.xs - 2 }

    var body: some View {
        ZStack(alignment: .top) {
            background
            VStack(spacing: 0) {
                finder
                    .frame(height: cardHeight)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                    .padding(.top, CheinSpace.cta)
                controls
                Spacer(minLength: 0)
            }
            .animation(reduce ? nil : CheinMotion.glass, value: state)
        }
        .l05PopAsk($ask)
        .onAppear {
            startSway()
            if state == "saving" { armSave() }
        }
        .onChange(of: state) { _, value in
            if value == "normal" { shooting = false }
            guard value == "saving" else {
                saveTask?.cancel()
                return
            }
            armSave()
        }
        .onDisappear {
            shotTask?.cancel()
            saveTask?.cancel()
        }
    }

    /// §sg night gradient, dimmed 60 % outside the viewfinder (box-shadow 0 0 0 999px rgba(0,0,0,.6)).
    private var background: some View {
        ZStack {
            CheinColor.ground
            RadialGradient(
                colors: [CheinColor.accent.opacity(0.16), CheinColor.surface.opacity(0.4), CheinColor.ground],
                center: .top,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 11
            )
            CheinColor.primaryText.opacity(0.6)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var controls: some View {
        if state == "normal" {
            shutter
                .padding(.top, CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s)
                .transition(.opacity)
        } else if shot {
            HStack(spacing: CheinRadius.s) {
                L05AlbPillButton(title: CheinCopy(zh: "重拍", en: "Retake"), kind: .secondary, enabled: state != "saving", haptic: .selection) {
                    state = "normal"
                }
                L05AlbPillButton(
                    title: state == "saving" ? CheinCopy(zh: "存入中…", en: "Saving…") : CheinCopy(zh: "存入集邮册", en: "Save to stamp album"),
                    busy: state == "saving"
                ) {
                    state = "saving"
                }
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2 + 2)
            .transition(.opacity)
        }
    }

    private var finder: some View {
        ZStack {
            if state == "cam-denied" {
                CheinColor.ground
                VStack(spacing: CheinRadius.s) {
                    L05Text(copy: CheinCopy(zh: "相机没有打开", en: "Camera didn’t open"), style: .body, weight: .bold, align: .center)
                    L05Text(copy: CheinCopy(zh: "需要相机权限才能拍邮票", en: "Camera permission is needed to capture stamps"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    L05AlbPillButton(title: CheinCopy(zh: "去设置里开启", en: "Turn on in Settings"), compact: true) {
                        ask = L05Ask(
                            title: CheinCopy(zh: "去设置里开启相机？", en: "Turn on camera in Settings?"),
                            message: nil,
                            confirm: CheinCopy(zh: "去设置", en: "Go to settings"),
                            destructive: false
                        ) { state = "normal" }
                    }
                }
                .padding(CheinSpace.titleToContent)
            } else {
                L05AlbStampArt()
                if state == "normal" {
                    L05AlbStampArt()
                        .scaleEffect(sway ? 1.08 : 1)
                        .offset(x: sway ? -CheinRadius.xs : 0, y: sway ? CheinRadius.xs * 0.75 : 0)
                    L05Text(
                        copy: CheinCopy(zh: "邮票比例 4 : 5 · 双指缩放", en: "Stamp ratio 4 : 5 · Pinch to zoom"),
                        style: .caption,
                        color: CheinColor.textPrimary.opacity(0.85),
                        align: .center
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, CheinRadius.s)
                    .padding(.horizontal, CheinRadius.xs)
                }
            }
            CheinColor.primaryFill
                .opacity(flash)
                .allowsHitTesting(false)
            if state == "save-error" {
                saveError
            }
            CheinGlassClose {
                if !l05.isRoot {
                    shotTask?.cancel()
                    saveTask?.cancel()
                }
                l05.back()
            }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    private var saveError: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L05Text(copy: CheinCopy(zh: "没有存进去", en: "Not saved"), style: .footnote, weight: .bold, color: CheinColor.destructive)
                L05Text(copy: CheinCopy(zh: "网络开小差了，照片还在", en: "Network hiccup; your photo is still here"), style: .caption, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L05BusyButton(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary) { state = "saving" }
                .fixedSize()
        }
        .padding(CheinRadius.s)
        .background(CheinColor.primaryText.opacity(0.75), in: CheinRadius.continuous(CheinRadius.s))
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// §shutter: 76 pt ring (5 pt white border, 25 % white fill, white core inset 5 pt), presses to 0.88.
    private var shutter: some View {
        let side = CheinSpace.rowHeight + CheinRadius.s + 2
        return L05AlbTap(scale: 0.88, haptic: .medium) { shoot() } label: {
            ZStack {
                Circle().fill(CheinColor.primaryFill.opacity(0.25))
                Circle().strokeBorder(CheinColor.primaryFill, lineWidth: CheinRadius.xs * 0.625)
                Circle().fill(CheinColor.primaryFill).padding(CheinRadius.xs + 2)
            }
            .frame(width: side, height: side)
        }
        .disabled(shooting)
        .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
    }

    private func startSway() {
        guard !reduce, !sway else { return }
        withAnimation(CheinMotion.push.speed(0.08).repeatForever(autoreverses: true)) { sway = true }
    }

    /// Flash: white at 95 % fading out over 0.45 s; the shot lands at 420 ms.
    private func shoot() {
        guard !shooting else { return }
        shooting = true
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { flash = 0.95 }
        withAnimation(reduce ? nil : CheinMotion.glass.speed(0.55)) { flash = 0 }
        shotTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled, state == "normal" else { return }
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

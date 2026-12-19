import SwiftUI
import CheinDesign
import CheinAssets

// 扫一扫 (scan-entry) — proto/pages/home-search/zz-discover.js. Reached from the home feed's qr button and from
// channel/zz-social.js "扫码添加好友". States: normal · found · invalid · no-camera · link (the universal-link
// landing `link-open` sheet over the camera).

struct L02ScanEntry: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode: String
    @State private var code = ""
    @State private var askCode = false
    @State private var askCamera = false
    @State private var linkOpen: Bool
    @State private var okTick = 0
    @State private var badTick = 0
    @State private var toolTick = 0
    /// Live: the app's camera scanner and the landing for codes that have no native page.
    @State private var liveScanner = false
    @State private var liveScanned: String?
    @State private var liveLanding: L02SCLanding?

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state == "link" ? "normal" : state)
        _linkOpen = State(initialValue: state == "link")
    }

    var body: some View {
        ZStack {
            if mode == "no-camera" {
                noCamera
                    .transition(.opacity)
            } else {
                camera
                    .transition(.opacity)
            }
            overlays
        }
        .animation(CheinMotion.push, value: mode == "no-camera")
        .animation(CheinMotion.pop, value: askCamera)
        .l02Screen()
        .onChange(of: mode) { _, next in
            if next == "found" { okTick += 1 }
            if next == "invalid" { badTick += 1 }
        }
        .cheinHaptic(.success, trigger: okTick)
        .cheinHaptic(.error, trigger: badTick)
        .cheinHaptic(.light, trigger: toolTick)
        .cheinCover(isPresented: $liveScanner, showsClose: false, onDismiss: openLiveScanned) {
            if let data = L02SocialLive.data {
                data.scanner { raw in
                    liveScanned = raw
                    liveScanner = false
                }
            }
        }
        .cheinSheet(item: $liveLanding, kind: .tall) { landing in
            landing.view
        }
    }

    /// Live: route a scanned or typed code through the app. Supported codes open their page; others say so.
    private func resolveLive(_ raw: String) {
        guard let data = L02SocialLive.data else { return }
        switch data.scan(raw) {
        case .open(let page, let params):
            mode = "normal"
            okTick += 1
            session.open(CheinLink.to(page), params: params)
        case .landing(let view):
            mode = "normal"
            okTick += 1
            liveLanding = L02SCLanding(view: view)
        case .invalid:
            withAnimation(CheinMotion.glass) { mode = "invalid" }
        }
    }

    private func openLiveScanned() {
        guard let raw = liveScanned else { return }
        liveScanned = nil
        resolveLive(raw)
    }

    @ViewBuilder
    private var overlays: some View {
        if askCode {
            L02SCSheet(onClose: { askCode = false }) { close in
                codeSheet(close)
            }
        }
        if linkOpen {
            L02SCSheet(onClose: { linkOpen = false }) { close in
                linkSheet(close)
            }
        }
        if askCamera {
            L02SCDialog(
                title: CheinCopy(zh: "在“设置”中允许相机", en: "Allow camera in Settings").l02(lang),
                ok: L02Copy.settings.l02(lang),
                cancel: L02Copy.cancel.l02(lang),
                onOK: {
                    askCamera = false
                    mode = "normal"
                },
                onCancel: { askCamera = false }
            )
            .transition(.opacity)
        }
    }

    // MARK: camera

    private var found: Bool { mode == "found" }
    private var invalid: Bool { mode == "invalid" }

    private var camera: some View {
        VStack(spacing: 0) {
            viewfinder
            if found {
                foundCard
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                Spacer(minLength: CheinSpace.side)
                foundCTA
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                toolRow
                    .transition(.opacity)
                Spacer(minLength: 0)
            }
        }
        .animation(CheinMotion.pop, value: found)
        .overlay(alignment: .topLeading) { backButton }
        .background(CheinColor.ground)
    }

    private var backButton: some View {
        CheinBackButton { session.pop() }
            .background(.ultraThinMaterial, in: Circle())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(L02Copy.back.l02(lang)))
    }

    private var viewfinder: some View {
        VStack(spacing: 0) {
            Spacer()
                .frame(height: L02SCMetric.frameTop)
            L02SCFrame(found: found, invalid: invalid)
            Text(hint)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .multilineTextAlignment(.center)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.titleToContent)
                .padding(.top, CheinSpace.titleToContent - CheinRadius.xs / 4)
                .id(mode)
                .transition(.opacity)
                .animation(CheinMotion.glass, value: mode)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L02SCMetric.camera)
        .background {
            RadialGradient(
                colors: [CheinColor.surface, CheinColor.ground],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadius: 0,
                endRadius: L02SCMetric.camera * 0.7
            )
            .ignoresSafeArea(edges: .top)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "相机取景", en: "Camera view").l02(lang)))
        .accessibilityValue(Text(hint))
    }

    private var hint: String {
        if invalid {
            return CheinCopy(zh: "这个码不是城瘾的，换一个试试", en: "This isn't a Chein code. Try another.").l02(lang)
        }
        if found {
            return CheinCopy(zh: "已识别：门店码", en: "Recognized: shop code").l02(lang)
        }
        return CheinCopy(zh: "把门店、活动或主题上的城瘾码放进框里", en: "Fit the Chein code on a shop, event, or theme in the frame").l02(lang)
    }

    private var toolRow: some View {
        HStack(spacing: CheinRadius.s) {
            tool(
                system: "qrcode",
                // Live opens the real camera scanner, so the button must not say 模拟 (simulate).
                title: L02SocialLive.data != nil ? CheinCopy(zh: "扫码", en: "Scan") : CheinCopy(zh: "模拟扫码", en: "Simulate scan"),
                label: L02SocialLive.data != nil ? CheinCopy(zh: "打开相机扫码", en: "Open the camera to scan") : CheinCopy(zh: "模拟扫到门店码", en: "Simulate scanning shop code")
            ) {
                if L02SocialLive.data != nil {
                    // Live: the real camera scanner instead of the simulated shop code.
                    toolTick += 1
                    mode = "normal"
                    liveScanner = true
                } else {
                    mode = "found"
                }
            }
            tool(
                system: "photo",
                title: CheinCopy(zh: "相册", en: "Photo library"),
                label: CheinCopy(zh: "从相册识别", en: "Scan from Photos")
            ) {
                toolTick += 1
                session.say(CheinCopy(zh: "打开相册", en: "Open Photos"), lang)
            }
            tool(
                system: "pencil",
                title: CheinCopy(zh: "输入编号", en: "Enter number"),
                label: CheinCopy(zh: "输入编号", en: "Enter number")
            ) {
                toolTick += 1
                code = ""
                askCode = true
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side + CheinRadius.xs / 4)
    }

    private func tool(system: String, title: CheinCopy, label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: system)
                    .font(.chein(.title3))
                Text(title.l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: L02SCMetric.toolWidth, height: L02SCMetric.toolHeight)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5)
            )
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L02SCGlassPress())
        .accessibilityLabel(Text(label.l02(lang)))
    }

    private var foundCard: some View {
        L02SCCodeCard(
            symbol: "moon.stars",
            photo: "fe-night.jpg",
            tint: CheinColor.accent,
            kicker: CheinCopy(zh: "门店码 · 外滩老码头", en: "Shop code · Old Dock, the Bund").l02(lang),
            title: CheinCopy(zh: "外滩夜行 · 第 3 站", en: "Bund Night Walk · Stop 3").l02(lang),
            detail: CheinCopy(zh: "你在 30 米内，可以直接开始这一站", en: "You're within 30 m. You can start this stop now.").l02(lang)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s + 2)
    }

    private var foundCTA: some View {
        HStack(spacing: CheinRadius.xs + 2) {
            CheinButton(CheinCopy(zh: "重新扫描", en: "Rescan").l02(lang), kind: .secondary, haptic: .light) {
                mode = "normal"
            }
            CheinButton(CheinCopy(zh: "开始这一站", en: "Start this stop").l02(lang)) {
                session.open(CheinLink.to("play-session"), state: "leg")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    // MARK: no-camera

    private var noCamera: some View {
        VStack(spacing: 0) {
            HStack {
                CheinBackButton { session.pop() }
                    .background(.ultraThinMaterial, in: Circle())
                    .accessibilityLabel(Text(L02Copy.back.l02(lang)))
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
                .frame(height: L02SCMetric.noCameraTop)
            L02SCLockBox(
                title: CheinCopy(zh: "需要相机权限", en: "Camera permission needed").l02(lang),
                detail: CheinCopy(zh: "扫门店、活动或主题上的城瘾码", en: "Scan the Chein code on a shop, event, or theme").l02(lang),
                action: L02Copy.settings.l02(lang),
                onAction: { askCamera = true }
            )
            Spacer(minLength: 0)
        }
    }

    // MARK: sheets

    private var codeReady: Bool {
        !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func codeSheet(_ close: @escaping L02SCClose) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L02SCSheetTitle(text: CheinCopy(zh: "输入城瘾码", en: "Enter Chein code").l02(lang))
            TextField(CheinCopy(zh: "例如：CY-7Q2K", en: "e.g. CY-7Q2K").l02(lang), text: $code)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l02scCodeKeyboard()
                .submitLabel(.done)
                .onSubmit { acceptCode(close) }
                .onChange(of: code) { _, next in
                    let upper = next.uppercased()
                    if upper != next { code = upper }
                }
                // proto.css token block: `.field input{border-radius:22px;padding:18px;min-height:58px;font-size:17px}`
                .padding(.horizontal, CheinSpace.side + 2)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(Text(CheinCopy(zh: "城瘾码", en: "Chein code").l02(lang)))
                .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "印在门店桌牌、活动海报和主题卡上", en: "Printed on shop table cards, event posters, and theme cards").l02(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs - 2)
                .padding(.top, CheinRadius.xs)
            CheinButton(
                CheinCopy(zh: "确认", en: "Confirm").l02(lang),
                enabled: codeReady,
                disabledReason: CheinCopy(zh: "请输入城瘾码", en: "Enter a Chein code").l02(lang),
                haptic: .medium
            ) {
                acceptCode(close)
            }
            .opacity(codeReady ? 1 : 0.45)
            .animation(CheinMotion.glass, value: codeReady)
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
        }
        .padding(.bottom, CheinSpace.titleToContent - 2)
    }

    private func acceptCode(_ close: @escaping L02SCClose) {
        guard codeReady else {
            session.say(CheinCopy(zh: "请输入城瘾码", en: "Enter a Chein code"), lang)
            return
        }
        if L02SocialLive.data != nil {
            let typed = code.trimmingCharacters(in: .whitespacesAndNewlines)
            close { resolveLive(typed) }
            return
        }
        close { mode = "found" }
    }

    /// The sample link names the configured share host; without one it stays a plain invite line.
    private var linkKicker: CheinCopy {
        guard let host = CheinShareLink.base?.host else {
            return CheinCopy(zh: "邀请链接 · 来自 阿柚 的邀请", en: "Invite link · Invite from A-You")
        }
        return CheinCopy(zh: "\(host)/t/CY-7Q2K · 来自 阿柚 的邀请", en: "\(host)/t/CY-7Q2K · Invite from A-You")
    }

    private func linkSheet(_ close: @escaping L02SCClose) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L02SCSheetTitle(text: CheinCopy(zh: "打开链接", en: "Open link").l02(lang))
            L02SCCodeCard(
                symbol: "fork.knife",
                photo: "flavor-tour.jpg",
                tint: CheinColor.warning,
                kicker: linkKicker.l02(lang),
                title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter").l02(lang),
                detail: CheinCopy(zh: "城市定向 · 3 章 · 约 4 小时", en: "City Orienteering · 3 chapters · about 4 hours").l02(lang)
            )
            .padding(.horizontal, CheinSpace.side)
            VStack(spacing: CheinRadius.xs) {
                CheinButton(CheinCopy(zh: "查看主题", en: "View theme").l02(lang)) {
                    close { session.open(CheinLink.to("topic-detail"), item: "t1") }
                }
                CheinButton(CheinCopy(zh: "稍后", en: "Later").l02(lang), kind: .secondary, haptic: .light) {
                    close {}
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s + 2)
            Text(CheinCopy(zh: "通过邀请首单立减 10 元，邀请人获得 1 枚纪念印章", en: "¥10 off the first order with your invite, and the inviter gets 1 commemorative stamp").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l02Wrap()
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
        }
        .padding(.bottom, CheinRadius.xs)
    }
}

// MARK: - metrics (proto zz-discover.js css: .se-cam 560, .se-frame 236, corners 40 × 4, .se-row .glass-btn 96 × 72)

fileprivate enum L02SCMetric {
    /// `.se-cam{height:560px;margin-top:-106px}` measured from the top of the screen; below the 54 pt status bar
    /// that leaves 506 pt, with the flex-centred frame starting 87 pt under it.
    static let camera: CGFloat = CheinSpace.rowHeight * 8 + CheinRadius.xs + 2
    static let frameTop: CGFloat = CheinSpace.rowHeight + CheinSpace.titleToContent + 1
    static let frame: CGFloat = CheinHit.minimum * 5 + CheinSpace.side
    static let corner: CGFloat = CheinHit.minimum - CheinRadius.xs / 2
    static let stroke: CGFloat = CheinRadius.xs / 2
    static let lineInset: CGFloat = CheinRadius.xs + 2
    static let sweepTop: CGFloat = CheinRadius.s
    static let sweepBottom: CGFloat = frame - CheinSpace.side
    /// seScan keyframes: 2 s ease-in-out, top → bottom → top.
    static let sweepPeriod: Double = Double(CheinUndo.window) / 2
    static let toolWidth: CGFloat = CheinSpace.titleToContent * 4
    static let toolHeight: CGFloat = CheinSpace.titleToContent * 3
    static let thumb: CGFloat = CheinHit.minimum + CheinSpace.side + CheinRadius.xs / 2
    /// nav (46 pt under the status bar) + the 120 pt spacer − the 44 pt back row (= 122), before the box's 28 pt margin
    static let noCameraTop: CGFloat = CheinSpace.rowHeight * 2 - 2
}

fileprivate typealias L02SCClose = (@escaping () -> Void) -> Void

fileprivate extension View {
    /// `<input inputmode="latin" style="text-transform:uppercase">`: Latin keyboard, capitals, no autocorrect.
    @ViewBuilder
    func l02scCodeKeyboard() -> some View {
        #if os(iOS)
        self
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .keyboardType(.asciiCapable)
        #else
        self.autocorrectionDisabled()
        #endif
    }
}

// MARK: - viewfinder

fileprivate struct L02SCLanding: Identifiable {
    let id = UUID()
    let view: AnyView
}

fileprivate struct L02SCFrame: View {
    let found: Bool
    let invalid: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tint: Color {
        if found { return CheinColor.success }
        if invalid { return CheinColor.destructive }
        return CheinColor.textPrimary
    }

    var body: some View {
        ZStack(alignment: .top) {
            corners
            if !found {
                sweep
                    .transition(.opacity)
            }
        }
        .frame(width: L02SCMetric.frame, height: L02SCMetric.frame)
        .scaleEffect(found ? 0.96 : 1)
        .animation(CheinMotion.pop, value: found)
        .animation(CheinMotion.glass, value: invalid)
        .accessibilityHidden(true)
    }

    private var corners: some View {
        ZStack {
            corner(.topLeading, angle: 0)
            corner(.topTrailing, angle: 90)
            corner(.bottomTrailing, angle: 180)
            corner(.bottomLeading, angle: 270)
        }
    }

    private func corner(_ alignment: Alignment, angle: Double) -> some View {
        L02SCCorner(radius: CheinRadius.xs)
            .stroke(tint, style: StrokeStyle(lineWidth: L02SCMetric.stroke, lineCap: .butt, lineJoin: .round))
            .frame(width: L02SCMetric.corner, height: L02SCMetric.corner)
            .rotationEffect(.degrees(angle))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    private var sweep: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            line.offset(y: sweepY(context.date))
        }
    }

    private var line: some View {
        LinearGradient(
            colors: [CheinColor.accent.opacity(0), CheinColor.accent, CheinColor.accent.opacity(0)],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: 2)
        .padding(.horizontal, L02SCMetric.lineInset)
    }

    private func sweepY(_ date: Date) -> CGFloat {
        let top = L02SCMetric.sweepTop
        let bottom = L02SCMetric.sweepBottom
        if reduceMotion { return (top + bottom) / 2 }
        let period = L02SCMetric.sweepPeriod
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        let eased = (1 - cos(phase * 2 * Double.pi)) / 2
        return top + (bottom - top) * CGFloat(eased)
    }
}

/// One rounded L of the scan frame, drawn for the top-leading corner and rotated into place.
fileprivate struct L02SCCorner: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let inset = L02SCMetric.stroke / 2
        let r = min(radius, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset + r))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + inset + r, y: rect.minY + inset),
            control: CGPoint(x: rect.minX + inset, y: rect.minY + inset)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + inset))
        return path
    }
}

fileprivate struct L02SCGlassPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(CheinMotion.glass, value: configuration.isPressed)
    }
}

// MARK: - cards

/// `.se-card`: 64 pt artwork + kicker / bold title / detail.
fileprivate struct L02SCCodeCard: View {
    let symbol: String
    /// zz-discover.js `.se-card img` (found = fe-night, link-open = flavor-tour).
    let photo: String
    let tint: Color
    let kicker: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            art
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(kicker)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
                Text(title)
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinRadius.s)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    private var art: some View {
        ZStack {
            tint.opacity(0.3)
            CheinPicture(photo)
        }
        .frame(width: L02SCMetric.thumb, height: L02SCMetric.thumb)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }
}

/// `ui.noPermission` state box: lock disc, title, detail, white pill.
fileprivate struct L02SCLockBox: View {
    let title: String
    let detail: String
    let action: String
    let onAction: () -> Void

    var body: some View {
        VStack(spacing: CheinRadius.s + 2) {
            Image(systemName: "lock")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            Text(detail)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            L02Pill(title: action, filled: true, haptic: .medium, action: onAction)
                .padding(.top, CheinRadius.xs + 2)
        }
        // proto.css token block: `.state-box{margin:28px 16px;padding:32px 22px;gap:14px}`
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs - 2)
        .overlay(
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop - 2)
        .l02Rise()
    }
}

// MARK: - sheet (proto openSheet + sheet drag: glass, inset 8, medium ↔ large, velocity-projected dismiss)

fileprivate struct L02SCSheetTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .l02Wrap()
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, CheinRadius.s + 2)
            .accessibilityAddTraits(.isHeader)
    }
}

fileprivate struct L02SCSheet<Content: View>: View {
    let onClose: () -> Void
    @ViewBuilder let content: (@escaping L02SCClose) -> Content
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var large = false
    @State private var drag: CGFloat = 0
    @State private var closeTick = 0
    @State private var growTick = 0
    @State private var closing = false

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            ZStack(alignment: .bottom) {
                scrim(height)
                card(height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear { withAnimation(CheinMotion.sheet) { shown = true } }
        .cheinHaptic(.light, trigger: closeTick)
        .cheinHaptic(.selection, trigger: growTick)
    }

    private func scrim(_ height: CGFloat) -> some View {
        let travel = max(drag, 0)
        let level = shown ? max(0, 1 - travel / height) : 0
        return CheinColor.ground
            .opacity(0.5 * level)
            .ignoresSafeArea()
            .onTapGesture { dismiss(then: {}) }
            .accessibilityLabel(Text(L02Copy.close.l02(lang)))
            .accessibilityAddTraits(.isButton)
    }

    private func card(_ height: CGFloat) -> some View {
        VStack(spacing: 0) {
            grabber(height)
            content { then in dismiss(then: then) }
        }
        .frame(maxWidth: .infinity, minHeight: large ? height * 0.92 : 0, alignment: .top)
        .frame(maxHeight: large ? height * 0.92 : height * 0.62, alignment: .top)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(
            CheinRadius.continuous(CheinRadius.sheet)
                .strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5)
        )
        .padding(.horizontal, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
        .offset(y: shown ? drag : height)
        .simultaneousGesture(pull(height))
        .animation(CheinMotion.sheet, value: large)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { dismiss(then: {}) }
    }

    private func grabber(_ height: CGFloat) -> some View {
        Capsule()
            .fill(CheinColor.textTertiary)
            .frame(width: CheinSpace.sectionTop + CheinRadius.xs - 2, height: CheinRadius.xs / 2 + 1)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.titleToContent)
            .contentShape(Rectangle())
            .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").l02(lang)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                large.toggle()
                growTick += 1
            }
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                guard !closing else { return }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    let raw = value.translation.height
                    drag = raw < 0 ? raw / 3 : raw
                }
            }
            .onEnded { value in
                guard !closing else { return }
                let projected = value.predictedEndTranslation.height
                let sheetHeight = large ? height * 0.92 : height * 0.62
                if projected > sheetHeight * 0.45 {
                    closeTick += 1
                    dismiss(then: {})
                } else if projected < -(CheinSpace.sectionTop + CheinSpace.cardGap / 2 + 2), !large {
                    growTick += 1
                    withAnimation(CheinMotion.sheet) {
                        large = true
                        drag = 0
                    }
                } else if projected > CheinSpace.sectionTop + CheinSpace.cardGap / 2 + 2, large {
                    growTick += 1
                    withAnimation(CheinMotion.sheet) {
                        large = false
                        drag = 0
                    }
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func dismiss(then: @escaping () -> Void) {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.sheet) {
            shown = false
            drag = 0
        }
        then()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02Timing.beat)
            onClose()
        }
    }
}

// MARK: - dialog (proto openDialog, Revolut card: bold title, white pill OK, secondary cancel)

fileprivate struct L02SCDialog: View {
    let title: String
    let ok: String
    let cancel: String
    let onOK: () -> Void
    let onCancel: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            CheinColor.ground
                .opacity(shown ? 0.5 : 0)
                .ignoresSafeArea()
                .onTapGesture { onCancel() }
            VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .padding(.horizontal, CheinRadius.xs / 2)
                    .padding(.bottom, CheinRadius.s)
                    .accessibilityAddTraits(.isHeader)
                CheinButton(ok, haptic: .medium, action: onOK)
                CheinButton(cancel, kind: .secondary, haptic: .light, action: onCancel)
            }
            .padding(.top, CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2 + 2)
            .padding(.bottom, CheinSpace.side + CheinRadius.xs / 2 + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .overlay(
                CheinRadius.continuous(CheinRadius.sheet)
                    .strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
            )
            .padding(.horizontal, CheinSpace.side + 2)
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { onCancel() }
        }
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }
}

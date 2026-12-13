import SwiftUI
import CheinDesign

struct L16HitButton<Label: View>: View {
    private let haptic: CheinHaptic
    private let action: () -> Void
    private let label: () -> Label
    @State private var taps = 0

    init(haptic: CheinHaptic = .selection, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.haptic = haptic
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L16Press())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Sheet title matches prototype `h4`: centered, no close button. The grabber and this title drag the sheet.
struct L16HeadedSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .l16HeaderDrag()
                .padding(.top, CheinRadius.s)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

@MainActor
final class L16SheetMotion: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var dragging = false
    @Published var releaseID = 0
    var releaseValue: CGFloat = 0
    var travel: CGFloat = 1
    var screen: CGFloat = 1
    private var origin: CGFloat = 0

    func follow(_ value: DragGesture.Value) {
        if !dragging {
            dragging = true
            origin = offset
        }
        offset = origin + value.translation.height
    }

    func release(_ value: DragGesture.Value) {
        guard dragging else { return }
        dragging = false
        releaseValue = origin + value.predictedEndTranslation.height
        releaseID += 1
    }
}

private struct L16SheetMotionKey: EnvironmentKey {
    static let defaultValue: L16SheetMotion? = nil
}

extension EnvironmentValues {
    var l16SheetMotion: L16SheetMotion? {
        get { self[L16SheetMotionKey.self] }
        set { self[L16SheetMotionKey.self] = newValue }
    }
}

private struct L16HeaderDrag: ViewModifier {
    @Environment(\.l16SheetMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        if let motion {
            content.gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { motion.follow($0) }
                    .onEnded { motion.release($0) }
            )
        } else {
            content
        }
    }
}

private struct L16WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A row or tile settles in the way `member-in` does.
private struct L16Settle: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinRadius.xs)
            .scaleEffect(on ? 1 : 0.98)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

/// Edge swipe follows the finger, then finishes or cancels with the swipe-back springs.
private struct L16EdgeBack: ViewModifier {
    @EnvironmentObject private var bus: L16Bus
    var enabled: Bool
    @State private var drag: CGFloat = 0
    @State private var tracking = false
    @State private var width: CGFloat = 1
    @State private var finishPulse = 0
    @State private var cancelPulse = 0

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: L16WidthKey.self, value: max(proxy.size.width, 1))
                }
            }
            .onPreferenceChange(L16WidthKey.self) { width = max($0, 1) }
            .simultaneousGesture(edge)
            .cheinHaptic(.light, trigger: finishPulse)
            .cheinHaptic(.selection, trigger: cancelPulse)
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if !tracking {
                    guard value.startLocation.x < CheinSpace.titleToContent else { return }
                    guard value.translation.width > CheinRadius.xs else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    tracking = true
                }
                let raw = value.translation.width
                drag = raw < 0 ? raw / 3 : raw
            }
            .onEnded { value in
                guard tracking else { return }
                tracking = false
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    finishPulse += 1
                    withAnimation(CheinMotion.swipeBackFinish) { drag = width }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        drag = 0
                        bus.pop()
                    }
                } else {
                    cancelPulse += 1
                    withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                }
            }
    }
}

extension View {
    func l16Settle() -> some View { modifier(L16Settle()) }
    func l16EdgeBack(enabled: Bool = true) -> some View { modifier(L16EdgeBack(enabled: enabled)) }
    func l16HeaderDrag() -> some View { modifier(L16HeaderDrag()) }
}

/// Bottom sheet. Present and dismiss with `CheinMotion.sheet` (a menu uses `CheinMotion.pop`).
/// The grabber and header follow the finger. Past about half the sheet height it dismisses; otherwise it snaps back.
/// The scrim fades with the drag. A sheet under another scales to 0.92. Glass fades in with `CheinMotion.glass`.
struct L16MotionSheet<Content: View>: View {
    var full: Bool = false
    var recessed: Bool = false
    var menu: Bool = false
    var dismissSignal: Int = 0
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @StateObject private var motion = L16SheetMotion()
    @State private var presented = false
    @State private var popped = false
    @State private var glassOn = false
    @State private var closed = false
    @State private var dismissPulse = 0

    private var curve: Animation { menu ? CheinMotion.pop : CheinMotion.sheet }

    var body: some View {
        GeometryReader { geo in
            let screen = max(geo.size.height, 1)
            let y = presented ? rubber(motion.offset) : screen
            let limit = motion.travel > 1 ? motion.travel : screen * 0.5
            let scrim = presented ? max(0, 1 - max(0, y) / max(limit, 1)) : 0
            ZStack(alignment: .bottom) {
                if !recessed {
                    Color.black.opacity((menu ? 0.72 : 0.45) * scrim)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss() }
                }
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    card(height: full ? max(screen - CheinSpace.sectionTop - CheinSpace.side, 1) : screen * 0.62)
                        .padding(.horizontal, full ? 0 : CheinRadius.xs)
                        .padding(.bottom, full ? 0 : CheinRadius.xs)
                        .scaleEffect(recessed ? 0.92 : (menu && !popped ? 0.6 : 1), anchor: .bottom)
                        .opacity(menu && !popped ? 0 : 1)
                        .brightness(recessed ? -0.2 : 0)
                        .offset(y: y + (recessed ? CheinRadius.xs : 0))
                        .allowsHitTesting(!recessed)
                }
            }
            .animation(motion.dragging ? nil : curve, value: presented)
            .animation(motion.dragging ? nil : curve, value: motion.offset)
            .animation(motion.dragging ? nil : curve, value: popped)
            .animation(CheinMotion.sheet, value: recessed)
            .onAppear {
                motion.screen = screen
                withAnimation(curve) {
                    presented = true
                    popped = true
                }
                withAnimation(CheinMotion.glass) { glassOn = true }
            }
            .onChange(of: geo.size.height) { _, height in
                motion.screen = max(height, 1)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .cheinHaptic(.light, trigger: dismissPulse)
        .onChange(of: motion.releaseID) { _, _ in
            let projected = motion.releaseValue
            let travel = motion.travel > 1 ? motion.travel : motion.screen * 0.5
            if projected > travel * 0.45 {
                dismiss()
            } else {
                withAnimation(curve) { motion.offset = 0 }
            }
        }
        .onChange(of: dismissSignal) { _, signal in
            guard signal > 0 else { return }
            dismiss()
        }
    }

    private func card(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textPrimary.opacity(0.3))
                .frame(width: CheinSpace.hit, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .l16HeaderDrag()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: height, alignment: .top)
        .frame(height: menu ? nil : height, alignment: .top)
        .background {
            ZStack {
                CheinColor.surface.opacity(0.66)
                Rectangle().fill(.ultraThinMaterial).opacity(glassOn ? 1 : 0)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { motion.travel = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, height in motion.travel = height }
            }
        }
        .environment(\.l16SheetMotion, motion)
    }

    private func rubber(_ raw: CGFloat) -> CGFloat {
        guard raw < 0 else { return raw }
        return -CGFloat(pow(Double(-raw), 0.7))
    }

    private func dismiss() {
        guard !closed else { return }
        closed = true
        dismissPulse += 1
        withAnimation(curve) {
            presented = false
            popped = false
            motion.offset = 0
        }
        let wait: UInt64 = menu ? 360_000_000 : 330_000_000
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: wait)
            onDismiss()
        }
    }
}

/// Centered dialog. Opens and closes with `CheinMotion.pop`.
struct L16MotionDialog: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var destructive = false
    var onConfirm: () -> Void
    var onDismiss: () -> Void
    @State private var on = false
    @State private var closed = false
    @State private var taps = 0

    var body: some View {
        ZStack {
            Color.black.opacity(on ? 0.72 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if destructive {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity)
                }
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                Text(message.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                if destructive {
                    Button {
                        taps += 1
                        onConfirm()
                        close()
                    } label: {
                        Text(confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L16Press())
                    .cheinHaptic(.warning, trigger: taps)
                } else {
                    CheinButton(confirm.text(lang)) {
                        onConfirm()
                        close()
                    }
                }
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { close() }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(on ? 1 : 1.08)
            .opacity(on ? 1 : 0)
        }
        .animation(CheinMotion.pop, value: on)
        .onAppear { withAnimation(CheinMotion.pop) { on = true } }
    }

    private func close() {
        guard !closed else { return }
        closed = true
        withAnimation(CheinMotion.pop) { on = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            onDismiss()
        }
    }
}

/// Share sheet rows from the prototype share surface.
struct L16ShareCover: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    var onPick: () -> Void

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Touch and hold to save it.")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos")),
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                ForEach(items.indices, id: \.self) { i in
                    let item = items[i]
                    Button {
                        onPick()
                        bus.say(item.2, lang: lang)
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: item.1)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(.ultraThinMaterial, in: Circle())
                            Text(item.0.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent)
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L16Press())
                }
            }
        }
    }
}

struct ReportPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let target: String?
    @State private var phase: String
    @State private var reason: String = ""
    @State private var detail = ""
    @State private var shots: [Int] = []
    @State private var hint = ""

    init(state: String, target: String?) {
        self.state = state
        self.target = target
        _phase = State(initialValue: state)
    }

    private var pageTitle: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "举报帖文", en: "Report post")
        case "用户": CheinCopy(zh: "举报用户", en: "Report user")
        case "活动": CheinCopy(zh: "举报活动", en: "Report event")
        case "俱乐部": CheinCopy(zh: "举报俱乐部", en: "Report club")
        case "内容": CheinCopy(zh: "举报内容", en: "Report content")
        case let word? where !word.isEmpty: CheinCopy(zh: "举报\(word)", en: "Report \(word)")
        default: CheinCopy(zh: "举报", en: "Report")
        }
    }

    private var lead: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "你正在举报这个帖文，请选择原因", en: "You're reporting this post. Choose a reason.")
        case "用户": CheinCopy(zh: "你正在举报这个用户，请选择原因", en: "You're reporting this user. Choose a reason.")
        case "活动": CheinCopy(zh: "你正在举报这个活动，请选择原因", en: "You're reporting this event. Choose a reason.")
        case "俱乐部": CheinCopy(zh: "你正在举报这个俱乐部，请选择原因", en: "You're reporting this club. Choose a reason.")
        default: CheinCopy(zh: "你正在举报这个内容，请选择原因", en: "You're reporting this content. Choose a reason.")
        }
    }

    private var chosen: (CheinCopy, CheinCopy, CheinCopy?)? {
        L16Library.reportReasons.first { $0.0.zh == reason }
    }

    private var formReady: Bool {
        detail.trimmingCharacters(in: .whitespacesAndNewlines).count >= 5
    }

    private var showsBar: Bool {
        switch phase {
        case "normal", "form":
            true
        default:
            false
        }
    }

    var body: some View {
        L16Page(title: pageTitle, footer: {
            if showsBar { bar }
        }) {
                switch phase {
                case "loading":
                    L16Status(spinning: true, title: CheinCopy(zh: "正在读取举报原因", en: "Loading report reasons"))
                case "load-failed":
                    L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "暂时无法举报", en: "Can't report right now"), detail: CheinCopy(zh: "举报原因没有加载出来，请检查网络", en: "Report reasons didn't load. Check your network"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { bus.pop() }
                        .padding(.horizontal, CheinSpace.side)
                case "submitting":
                    L16Status(spinning: true, title: CheinCopy(zh: "正在提交举报", en: "Submitting report"), detail: CheinCopy(zh: "请勿离开本页", en: "Please don't leave this page"))
                case "success":
                    L16Status(symbol: "checkmark.circle", title: CheinCopy(zh: "举报已提交", en: "Report submitted"), detail: CheinCopy(zh: "受理编号 RP20261211-0231。处理进度会通过系统消息通知你。", en: "Case no. RP20261211-0231. You'll be notified of progress through system messages."), actionTitle: CheinCopy(zh: "知道了", en: "Got it")) { bus.pop() }
                    CheinButton(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary) { bus.push(CheinLink.to("report-list"), lang: lang) }
                        .padding(.horizontal, CheinSpace.side)
                case "failed":
                    L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报没有提交成功", en: "Report couldn't be submitted"), detail: CheinCopy(zh: "说明里包含无法识别的内容，请修改后再试", en: "The description contains unrecognizable content. Edit it and try again"), actionTitle: CheinCopy(zh: "返回修改", en: "Back to edit")) { phase = "form" }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { bus.pop() }
                        .padding(.horizontal, CheinSpace.side)
                case "unknown":
                    L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "提交结果未知", en: "Submission result unknown"), detail: CheinCopy(zh: "网络中断，暂时无法确认是否已提交。再试一次不会重复提交。", en: "Network interrupted; can’t confirm if it was submitted yet. Trying again won’t submit twice."), actionTitle: CheinCopy(zh: "再试一次", en: "Try again")) { phase = "submitting" }
                    CheinButton(CheinCopy(zh: "稍后再说", en: "Maybe later").text(lang), kind: .secondary) { bus.pop() }
                        .padding(.horizontal, CheinSpace.side)
                case "form":
                    form
                case "normal":
                    reasons
                default:
                    EmptyView()
                }
        }
        .l16EdgeBack()
        .task(id: phase) {
            if phase == "loading" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
                phase = "normal"
            } else if phase == "submitting" {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                guard !Task.isCancelled else { return }
                phase = "success"
            }
        }
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(lead.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            L16Group {
                ForEach(L16Library.reportReasons.indices, id: \.self) { i in
                    let item = L16Library.reportReasons[i]
                    L16HitButton {
                        reason = item.0.zh
                    } label: {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(item.0.text(lang))
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !item.1.zh.isEmpty {
                                    Text(item.1.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: CheinSpace.side)
                            if reason == item.0.zh {
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(CheinColor.accent)
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            } else {
                                Color.clear
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            }
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .l16Settle()
                    .accessibilityAddTraits(reason == item.0.zh ? .isSelected : AccessibilityTraits())
                }
            }
            Text(CheinCopy(zh: "恶意举报会影响你的账号信誉", en: "Malicious reports affect your account reputation").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
        }
    }

    private var form: some View {
        let current = chosen ?? L16Library.reportReasons[2]
        let shown = formHint
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            (
                Text(CheinCopy(zh: "举报原因：", en: "Report reason:").text(lang) + (lang == .en ? " " : ""))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                + Text(current.0.text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            )
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            if let note = current.2 {
                L16Banner(text: note.text(lang))
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(spacing: 0) {
                    Text(CheinCopy(zh: "具体说明", en: "Details").text(lang))
                        .foregroundStyle(CheinColor.textTertiary)
                    Text(" *")
                        .foregroundStyle(CheinColor.destructive)
                }
                .font(.chein(.footnote, weight: .medium))
                L16TextArea(placeholder: CheinCopy(zh: "写一下具体发生了什么，便于平台核实", en: "Describe what happened so we can verify").text(lang), text: $detail, limit: 300)
                    .overlay {
                        if !hint.isEmpty {
                            CheinRadius.continuous(CheinRadius.m)
                                .stroke(CheinColor.destructive, lineWidth: 1)
                        }
                    }
                    .onChange(of: detail) { _, _ in
                        if formReady { hint = "" }
                    }
                Text(shown.0)
                    .font(.chein(.footnote))
                    .foregroundStyle(shown.1 ? CheinColor.destructive : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(shots, id: \.self) { shot in
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                .fill(CheinColor.secondaryFill)
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    Image(systemName: "photo")
                                        .font(.chein(.title3))
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                            L16HitButton {
                                shots.removeAll { $0 == shot }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "删除截图", en: "Delete screenshot").text(lang)))
                        }
                        .l16Settle()
                    }
                    L16HitButton {
                        if shots.count >= 3 {
                            bus.say(CheinCopy(zh: "最多 3 张截图", en: "Up to 3 screenshots"), lang: lang)
                        } else {
                            shots.append((shots.max() ?? 0) + 1)
                        }
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: "camera")
                                .font(.chein(.title3))
                            Text(CheinCopy(zh: "添加截图", en: "Add screenshot").text(lang))
                                .font(.chein(.caption))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        .overlay {
                            CheinRadius.continuous(CheinRadius.s)
                                .stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        }
                    }
                    .l16Settle()
                }
                Text(CheinCopy(zh: "被举报方看不到你的身份。", en: "The reported party can’t see your identity.").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var formHint: (String, Bool) {
        if !hint.isEmpty { return (hint, true) }
        if formReady {
            return (CheinCopy(zh: "描述清晰会更快处理", en: "A clear description gets handled faster").text(lang), false)
        }
        return (CheinCopy(zh: "至少 5 个字", en: "At least 5 characters").text(lang), false)
    }

    @ViewBuilder
    private var bar: some View {
        Group {
            if phase == "form" {
                HStack(spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "换个原因", en: "Choose another reason").text(lang), kind: .secondary) { phase = "normal" }
                    L16Submit(
                        title: CheinCopy(zh: "提交举报", en: "Submit report").text(lang),
                        ready: formReady,
                        missing: CheinCopy(zh: "请至少写 5 个字说明", en: "Write at least 5 characters").text(lang)
                    ) {
                        hint = ""
                        phase = "submitting"
                    }
                    .id(formReady)
                    .simultaneousGesture(TapGesture().onEnded {
                        if !formReady {
                            hint = CheinCopy(zh: "请至少写 5 个字说明", en: "Write at least 5 characters").text(lang)
                        }
                    })
                }
            } else {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    CheinButton(CheinCopy(zh: "下一步", en: "Next").text(lang), enabled: !reason.isEmpty) {
                        phase = "form"
                    }
                    .opacity(reason.isEmpty ? 0.38 : 1)
                    if reason.isEmpty {
                        Text(CheinCopy(zh: "请选择原因", en: "Choose a reason").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .background(CheinColor.ground)
    }
}

struct ReportListPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var more = false
    @State private var loadingMore = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的举报", en: "My reports")) {
            switch phase {
            case "signed-out":
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), detail: CheinCopy(zh: "登录后查看举报进度", en: "Sign in to view report progress"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { bus.push(CheinLink.to("login"), lang: lang) }
            case "loading":
                L16Skeleton()
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报记录加载失败", en: "Report history failed to load"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
            case "empty":
                L16Status(symbol: "shield", title: CheinCopy(zh: "还没有举报记录", en: "No reports yet"), detail: CheinCopy(zh: "在帖文、用户或活动的「更多」里可以举报", en: "You can report from “More” on a post, user, or event"))
            case "normal":
                L16FillTabs(titles: [
                    CheinCopy(zh: "全部", en: "All"),
                    CheinCopy(zh: "处理中", en: "Processing"),
                    CheinCopy(zh: "已有结论", en: "Concluded"),
                ], index: $tab)
                list
            default:
                EmptyView()
            }
        }
        .l16EdgeBack()
    }

    private var rows: [L16Report] {
        let all = L16Library.reports + (more ? L16Library.moreReports : [])
        switch tab {
        case 1: return all.filter { !$0.decided }
        case 2: return all.filter { $0.decided }
        default: return all
        }
    }

    @ViewBuilder
    private var list: some View {
        if rows.isEmpty {
            L16Status(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已出结论的举报", en: "No reports with a ruling yet")
                : CheinCopy(zh: "没有处理中的举报", en: "No reports in progress"))
        } else {
            L16Group {
                ForEach(rows) { report in
                    L16HitButton {
                        bus.push(CheinLink.to("report-detail"), param: report.id, lang: lang)
                    } label: {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                                    Text("\(report.target.text(lang)) · \(report.reason.text(lang))")
                                        .font(.chein(.body, weight: .medium))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    L16Tag(text: report.stage.text(lang), tone: report.tone)
                                }
                                Text(report.created)
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let eta = report.eta {
                                    Text(eta.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .l16Settle()
                }
            }
            if tab == 0 && !more {
                L16TextButton(title: loadingMore ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang)) {
                    loadingMore = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        more = true
                        loadingMore = false
                    }
                }
            } else {
                Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

private enum AppealSheet: Identifiable, Equatable {
    case form, confirm, busy, ok
    var id: String {
        switch self {
        case .form: "form"
        case .confirm: "confirm"
        case .busy: "busy"
        case .ok: "ok"
        }
    }
}

struct ReportDetailPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let reportID: String?
    @State private var phase: String
    @State private var covers: [AppealSheet] = []
    @State private var dismissSignal = 0
    @State private var clearAll = false
    @State private var afterClose: AppealSheet?
    @State private var finishAppeal = false
    @State private var draft = ""
    @State private var hint = ""

    init(state: String, reportID: String?) {
        self.state = state
        self.reportID = reportID
        _phase = State(initialValue: state)
    }

    private var report: L16Report {
        if phase == "investigating" { return L16Library.reports[1] }
        return L16Library.report(id: reportID)
    }

    private var appealing: Bool { phase == "appealing" }
    private var missing: String { CheinCopy(zh: "请至少写 10 个字说明异议", en: "Write at least 10 characters explaining your objection").text(lang) }

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报进度", en: "Report progress")) {
            switch phase {
            case "loading":
                L16Skeleton(rows: 3)
            case "missing-param":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "no-permission":
                L16Status(symbol: "lock", title: CheinCopy(zh: "暂时不能查看这条举报", en: "Can't view this report right now"), detail: CheinCopy(zh: "仅举报人可查看", en: "Visible only to the reporter"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报进度加载失败", en: "Report progress failed to load"), detail: CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
            case "normal", "appealing", "investigating":
                detail
            default:
                EmptyView()
            }
        }
        .l16EdgeBack(enabled: covers.isEmpty)
        .overlay {
            ZStack {
                ForEach(Array(covers.enumerated()), id: \.element.id) { index, item in
                    L16MotionSheet(
                        full: item == .form,
                        recessed: index < covers.count - 1,
                        dismissSignal: index == covers.count - 1 ? dismissSignal : 0,
                        onDismiss: { closedCover() }
                    ) {
                        appealCover(item)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func appealCover(_ item: AppealSheet) -> some View {
        switch item {
        case .form:
            L16HeadedSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal")) {
                L16TextArea(placeholder: CheinCopy(zh: "说明你对处理结论的异议和相关事实", en: "Explain your objection to the decision and the relevant facts").text(lang), text: $draft, limit: 300)
                if !hint.isEmpty {
                    Text(hint)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                CheinButton(CheinCopy(zh: "下一步", en: "Next").text(lang), action: nextAppeal)
            }
        case .confirm:
            L16HeadedSheet(title: CheinCopy(zh: "确认提交申诉", en: "Confirm appeal submission")) {
                Text(CheinCopy(zh: "提交后举报会进入「申诉中」，申诉说明提交后不能修改。", en: "After submitting, the report moves to \"Appeal in progress.\" Appeal notes can't be edited once submitted.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(CheinColor.textTertiary)
                        .frame(width: 3)
                    Text(draft)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.textPrimary.opacity(0.04), in: CheinRadius.continuous(CheinRadius.s))
                HStack(spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "返回修改", en: "Back to edit").text(lang), kind: .secondary) {
                        if covers.last != .form { covers.append(.form) }
                    }
                    CheinButton(CheinCopy(zh: "确认提交", en: "Confirm submission").text(lang)) {
                        covers.append(.busy)
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 1_100_000_000)
                            if covers.last == .busy { covers.append(.ok) }
                        }
                    }
                }
            }
        case .busy:
            L16HeadedSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal")) {
                L16Status(spinning: true, title: CheinCopy(zh: "正在提交申诉…", en: "Submitting appeal…"))
            }
        case .ok:
            L16HeadedSheet(title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted")) {
                L16Status(symbol: "checkmark.circle", title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), detail: CheinCopy(zh: "受理编号 AP-0931。平台会重新调查，结果会更新在举报进度里。", en: "Case no. AP-0931. The platform will investigate again, and results will be updated in report progress."), actionTitle: CheinCopy(zh: "知道了", en: "Got it")) {
                    finishAppeal = true
                    clearAll = true
                    dismissSignal += 1
                }
            }
        }
    }

    private func closedCover() {
        if finishAppeal {
            finishAppeal = false
            phase = "appealing"
        }
        if clearAll {
            clearAll = false
            let next = afterClose
            afterClose = nil
            covers = next.map { [$0] } ?? []
        } else if !covers.isEmpty {
            covers.removeLast()
        }
    }

    private func groupTitle(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
    }

    private var detail: some View {
        let stage = appealing ? CheinCopy(zh: "申诉中", en: "Appeal in progress") : report.stage
        let tone: L16Tone = appealing ? .warning : report.tone
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L16Card {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text("\(report.target.text(lang)) · \(report.reason.text(lang))")
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    L16Tag(text: stage.text(lang), tone: tone)
                }
                Text(appealing
                    ? CheinCopy(zh: "申诉已受理，平台会重新调查", en: "Appeal accepted; the platform will investigate again").text(lang)
                    : report.hint.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CheinCopy(zh: "提交于 \(report.created)", en: "Submitted \(report.created)").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if let eta = report.eta, !appealing {
                    Text(eta.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    Image(systemName: "lock")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.success)
                    Text(CheinCopy(zh: "被举报方看不到你的身份和举报内容", en: "The reported party can’t see your identity or report content").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.success)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let decision = report.decision {
                groupTitle(CheinCopy(zh: "处理结论", en: "Outcome"))
                L16Card {
                    Text(decision.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let desc = report.desc, !desc.zh.isEmpty {
                groupTitle(CheinCopy(zh: "你的举报说明", en: "Your report details"))
                L16Card {
                    Text(desc.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            groupTitle(CheinCopy(zh: "处理进度", en: "Progress"))
            L16Card {
                timeline
            }
            if report.appealable && !appealing {
                CheinButton(CheinCopy(zh: "提交申诉", en: "Submit appeal").text(lang), kind: .secondary) { covers = [.form] }
                    .padding(.horizontal, CheinSpace.side)
            } else if appealing {
                Text(CheinCopy(zh: "申诉已受理，复核结果会更新在这里", en: "Appeal accepted; review results will be updated here").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
            }
            L16TextButton(title: CheinCopy(zh: "查看我的全部举报", en: "View all my reports").text(lang)) {
                bus.push(CheinLink.to("report-list"), lang: lang)
            }
        }
    }

    private var nodes: [(String, String)] {
        var list: [(CheinCopy, String)] = [(CheinCopy(zh: "举报已提交", en: "Report submitted"), report.created)]
        if report.stage.zh == "已受理" || report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「已受理」", en: "Enter \"Accepted\""), acceptedStamp(report.created)))
        }
        if report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「调查中」", en: "Enter \"Under investigation\""), "2026-12-09 10:00"))
        }
        if report.decided {
            list.append((CheinCopy(zh: "进入「\(report.stage.zh)」", en: "Enter \"\(report.stage.en)\""), "2026-12-05 18:20"))
        }
        if appealing {
            list.append((CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), CheinCopy(zh: "刚刚", en: "Just now").text(lang)))
        }
        return list.map { ($0.0.text(lang), $0.1) }
    }

    private func acceptedStamp(_ created: String) -> String {
        guard let range = created.range(of: #"\d{2}:\d{2}$"#, options: .regularExpression) else { return created }
        return created.replacingCharacters(in: range, with: "22:30")
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(nodes.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Circle()
                        .fill(i == nodes.count - 1 ? CheinColor.accent : CheinColor.textTertiary)
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                        .padding(.top, CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(nodes[i].0)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(nodes[i].1)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func nextAppeal() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count < 10 {
            hint = missing
            return
        }
        hint = ""
        draft = text
        afterClose = .confirm
        clearAll = true
        dismissSignal += 1
    }
}

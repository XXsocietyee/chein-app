import SwiftUI
import CheinDesign

extension L08Session {
    func leaveForm(to page: String? = nil, state: String = "normal") {
        toast = nil
        if let page {
            open(page, state: state)
        } else {
            back(fromForm: true)
        }
    }
}

struct L08Pick: Identifiable {
    let id: String
}

enum L08ClubCopy {
    static let experiences: [CheinCopy] = [
        CheinCopy(zh: "没有经验", en: "No experience"),
        CheinCopy(zh: "1-5场", en: "1–5 sessions"),
        CheinCopy(zh: "5-20场", en: "5–20 sessions"),
        CheinCopy(zh: "20场以上", en: "20+ sessions")
    ]
    static let capabilities: [(String, CheinCopy)] = [
        ("canDesignRoute", CheinCopy(zh: "能设计城市路线", en: "Can design city routes")),
        ("canDesignTask", CheinCopy(zh: "能设计任务 · 解谜", en: "Can design tasks · puzzles")),
        ("canNpc", CheinCopy(zh: "能带 NPC · 角色", en: "Can lead NPCs · roles")),
        ("canMerchantCoop", CheinCopy(zh: "能与商家联动", en: "Can partner with merchants"))
    ]
    static let directions: [CheinCopy] = [
        CheinCopy(zh: "轻社交", en: "Light social"),
        CheinCopy(zh: "深度社交", en: "Deeper connections"),
        CheinCopy(zh: "RPG体验", en: "RPG experience"),
        CheinCopy(zh: "城市定向", en: "City Orienteering"),
        CheinCopy(zh: "解谜路线", en: "Puzzle route"),
        CheinCopy(zh: "沉浸式剧情", en: "Immersive story"),
        CheinCopy(zh: "运动路线", en: "Sports route"),
        CheinCopy(zh: "艺术体验", en: "Art experience"),
        CheinCopy(zh: "美食体验", en: "Food experience"),
        CheinCopy(zh: "主题聚会", en: "Theme meetup")
    ]
    static let types: [CheinCopy] = [
        CheinCopy(zh: "校园社团", en: "Campus clubs"),
        CheinCopy(zh: "旅行组织", en: "Travel organizer"),
        CheinCopy(zh: "兴趣社群", en: "Interest group"),
        CheinCopy(zh: "商业活动组织方", en: "Commercial event organizer"),
        CheinCopy(zh: "内容创作团队", en: "Content creation team"),
        CheinCopy(zh: "其他", en: "Other")
    ]
    static let cities: [CheinCopy] = [
        CheinCopy(zh: "上海", en: "Shanghai"),
        CheinCopy(zh: "北京", en: "Beijing"),
        CheinCopy(zh: "杭州", en: "Hangzhou"),
        CheinCopy(zh: "苏州", en: "Suzhou"),
        CheinCopy(zh: "成都", en: "Chengdu")
    ]
    static let taken = ["外滩夜行俱乐部", "苏州河摄影社", "Bund Night Walk Club", "Suzhou Creek Photo Club"]
    static let pictures: [CheinCopy] = [
        CheinCopy(zh: "夜色", en: "Dusk"),
        CheinCopy(zh: "相机", en: "Camera"),
        CheinCopy(zh: "河岸", en: "Riverbank"),
        CheinCopy(zh: "寻宝", en: "Treasure"),
        CheinCopy(zh: "寻味", en: "Flavor")
    ]
    static let profileIntro = CheinCopy(
        zh: "每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。新人跟着走一次就熟了。",
        en: "Every Friday night, walk a night route between the Bund, the North Bund, and Old Dock: solve puzzles, take photos, and eat a bowl of noodles by the river. Newcomers get the hang of it after one walk."
    )
    static let hiccup = CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment.")
    static let logIn = CheinCopy(zh: "登录", en: "Log in")
}

struct L08Cert: Identifiable, Equatable {
    let id = UUID()
    var uploading: Bool
    var failed: Bool
}

struct L08ReadyButton: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var ready: Bool = true
    var busy: Bool = false
    var kind: CheinButton.Kind = .primary
    let action: () -> Void

    var body: some View {
        ZStack {
            CheinButton(title.text(lang), kind: kind, haptic: ready && !busy ? .medium : .warning, action: action)
                .opacity(busy ? 0 : (ready ? 1 : 0.38))
            if busy {
                ProgressView()
                    .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct L08Field: View {
    let title: String
    @Binding var text: String
    var limit: Int = 30

    var body: some View {
        TextField(title, text: $text, axis: .vertical)
            .lineLimit(1...4)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .onChange(of: text) { _, newValue in
                if newValue.count > limit { text = String(newValue.prefix(limit)) }
            }
    }
}

struct L08Area: View {
    let title: String
    @Binding var text: String
    var limit: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinSpace.side)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .scrollContentBackground(.hidden)
                .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.cardGap)
                .padding(.vertical, CheinSpace.cardGap)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .onChange(of: text) { _, newValue in
            if newValue.count > limit { text = String(newValue.prefix(limit)) }
        }
    }
}

struct L08FieldError: View {
    let copy: CheinCopy
    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            L08Text(copy: copy, style: .footnote, color: CheinColor.destructive)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }
}

struct L08Choice: View {
    let title: CheinCopy
    let on: Bool
    var checkbox: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L08Text(copy: title, style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: on ? (checkbox ? "checkmark.square.fill" : "circle.inset.filled") : (checkbox ? "square" : "circle"))
                    .font(.chein(.title3))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.leading, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textPrimary)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct L08WrapLayout: Layout {
    var spacing: CGFloat = CheinSpace.side

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

struct L08ClubFormsPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L08DragSheet<Content: View>: View {
    var presented: Bool
    var buried: Bool = false
    var full: Bool = false
    var cover: Bool = false
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var visible = false
    @State private var offset: CGFloat = 800
    @State private var dragging = false
    @State private var closing = false
    @State private var sheetHeight: CGFloat = 400
    @State private var dismisses = 0
    @State private var generation = 0

    var body: some View {
        GeometryReader { geo in
            let travel = max(sheetHeight, 1)
            let progress = min(1, max(0, offset) / travel)
            let scrim = (visible ? 0.45 : 0) * (1 - progress)
            ZStack(alignment: .bottom) {
                Color.black.opacity(buried ? 0 : scrim)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { requestClose(travel) }
                sheet(in: geo)
                    .offset(y: (visible ? offset : geo.size.height) + (buried ? -CheinRadius.xs : 0))
                    .scaleEffect(buried ? 0.92 : 1, anchor: .bottom)
                    .animation(dragging ? nil : CheinMotion.sheet, value: offset)
                    .animation(CheinMotion.sheet, value: visible)
                    .animation(CheinMotion.sheet, value: buried)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting((visible || presented) && !buried)
        .cheinHaptic(.light, trigger: dismisses)
        .onAppear { sync(presented) }
        .onChange(of: presented) { _, show in sync(show) }
    }

    private func sheet(in geo: GeometryProxy) -> some View {
        let limit = cover ? geo.size.height : (full ? geo.size.height - CheinSpace.rowHeight : geo.size.height * 0.62)
        return VStack(spacing: 0) {
            if !cover {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.sectionTop + CheinSpace.cardGap, height: CheinRadius.xs / 2)
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(drag)
                    .accessibilityLabel(Text("调整高度"))
            }
            content()
                .overlay(alignment: .top) {
                    if !cover {
                        Color.clear
                            .frame(height: CheinHit.minimum)
                            .contentShape(Rectangle())
                            .gesture(drag)
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: limit, alignment: .top)
        .background(
            GeometryReader { inner in
                Color.clear.preference(key: L08SheetHeightKey.self, value: inner.size.height)
            }
        )
        .onPreferenceChange(L08SheetHeightKey.self) { sheetHeight = $0 }
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, cover ? 0 : CheinRadius.xs)
        .padding(.bottom, cover ? 0 : CheinRadius.xs)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard !buried else { return }
                let raw = value.translation.height
                dragging = true
                offset = raw < 0 ? -pow(-raw, 0.7) : raw
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let travel = max(sheetHeight, 1)
                let projected = offset + value.velocity.height * 0.2
                if projected > travel * 0.5 {
                    requestClose(travel)
                } else {
                    withAnimation(CheinMotion.sheet) { offset = 0 }
                }
            }
    }

    private func sync(_ show: Bool) {
        if show {
            generation += 1
            closing = false
            offset = 800
            withAnimation(CheinMotion.sheet) {
                visible = true
                offset = 0
            }
        } else if visible {
            withAnimation(CheinMotion.sheet) {
                visible = false
                offset = max(sheetHeight, 1)
            }
        }
    }

    private func requestClose(_ travel: CGFloat) {
        guard visible, !closing, !buried else { return }
        closing = true
        dismisses += 1
        let ticket = generation
        withAnimation(CheinMotion.sheet) {
            visible = false
            offset = travel
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard ticket == generation else { return }
            closing = false
            onDismiss()
        }
    }
}

struct L08SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct L08PopCard: View {
    @Environment(\.cheinLang) private var lang
    let dialog: L08Dialog
    var onClose: () -> Void
    @State private var shown = false
    @State private var closing = false

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close(confirm: false) }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: dialog.title, style: .title3, weight: .bold)
                if let message = dialog.message {
                    L08Text(copy: message, style: .body, color: CheinColor.textSecondary)
                }
                if dialog.destructive {
                    Button { close(confirm: true) } label: {
                        Text(dialog.confirmTitle.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                } else {
                    CheinButton(dialog.confirmTitle.text(lang), haptic: .success) { close(confirm: true) }
                }
                if let cancel = dialog.cancelTitle {
                    CheinButton(cancel.text(lang), kind: .secondary) { close(confirm: false) }
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(shown ? 1 : 0.6)
            .opacity(shown ? 1 : 0)
        }
        .animation(CheinMotion.pop, value: shown)
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }

    private func close(confirm: Bool) {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.pop) { shown = false }
        let action = dialog.onConfirm
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
            if confirm { action() }
        }
    }
}

struct L08PopMenu<Content: View>: View {
    var presented: Bool
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(shown ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
                .scaleEffect(shown ? 1 : 0.6, anchor: .bottom)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : CheinSpace.rowHeight * 4)
        }
        .ignoresSafeArea()
        .allowsHitTesting(shown || presented)
        .animation(CheinMotion.pop, value: shown)
        .onAppear { if presented { withAnimation(CheinMotion.pop) { shown = true } } }
        .onChange(of: presented) { _, show in
            withAnimation(CheinMotion.pop) { shown = show }
        }
    }

    private func dismiss() {
        withAnimation(CheinMotion.pop) { shown = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            onDismiss()
        }
    }
}

struct L08EdgeBack: ViewModifier {
    @EnvironmentObject private var session: L08Session
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 390
    @State private var armed = false

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, next in width = next }
                }
            }
            .overlay(alignment: .leading) {
                Color.clear
                    .frame(width: CheinSpace.side + CheinRadius.xs)
                    .contentShape(Rectangle())
                    .gesture(swipe)
            }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard !session.path.isEmpty else { return }
                armed = true
                let raw = value.translation.width
                offset = raw < 0 ? raw / 3 : max(0, raw)
            }
            .onEnded { value in
                guard armed else { return }
                armed = false
                let projected = offset + value.velocity.width * 0.2
                if projected > width * 0.5 {
                    withAnimation(CheinMotion.swipeBackFinish) { offset = width }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(320))
                        session.back(fromForm: true)
                        offset = 0
                    }
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                }
            }
    }
}

extension View {
    func l08EdgeBack() -> some View { modifier(L08EdgeBack()) }

    func l08Pop(_ dialog: Binding<L08Dialog?>) -> some View {
        overlay {
            if let value = dialog.wrappedValue {
                L08PopCard(dialog: value) { dialog.wrappedValue = nil }
            }
        }
    }
}

struct ClubApplyPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    @State private var leaderName: String
    @State private var phone: String
    @State private var identity: String
    @State private var coFounders: String
    @State private var experience: String
    @State private var maxSize: String
    @State private var avgSize: String
    @State private var caps: Set<String>
    @State private var hasCert: Bool
    @State private var certs: [L08Cert]
    @State private var submitting: Bool
    @State private var submitError: CheinCopy?
    @State private var failOnce: Bool
    @State private var nameError: CheinCopy?
    @State private var phoneError: CheinCopy?
    @State private var expError: CheinCopy?
    @State private var recovered = false
    @State private var token = UUID()
    @State private var seededSubmit = false
    @State private var localized = false

    init(state: String) {
        self.state = state
        let filled = ["step2", "step3", "step4", "failed", "submitting", "success"].contains(state)
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "failed": 4, "submitting": 4][state] ?? 1
        let blocked = ["loading", "error", "signed-out", "merchant"].contains(state)
        _mode = State(initialValue: state == "success" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _leaderName = State(initialValue: filled ? "阿柚" : "")
        _phone = State(initialValue: filled ? "138 0000 0000" : "")
        _identity = State(initialValue: filled ? "户外领队" : "")
        _coFounders = State(initialValue: "")
        _experience = State(initialValue: filled ? "5-20场" : "")
        _maxSize = State(initialValue: "")
        _avgSize = State(initialValue: "")
        _caps = State(initialValue: filled ? ["canDesignRoute", "canMerchantCoop"] : [])
        _hasCert = State(initialValue: false)
        _certs = State(initialValue: filled ? [L08Cert(uploading: false, failed: false)] : [])
        _submitting = State(initialValue: state == "submitting")
        _failOnce = State(initialValue: state == "failed")
    }

    private var canNext: Bool {
        if step == 1 { return !leaderName.trimmingCharacters(in: .whitespaces).isEmpty && !phone.trimmingCharacters(in: .whitespaces).isEmpty }
        if step == 2 { return !experience.isEmpty }
        return true
    }

    private var titles: [CheinCopy] {
        [
            CheinCopy(zh: "先认识一下你", en: "Let's get to know you"),
            CheinCopy(zh: "你带过多少场？", en: "How many sessions have you led?"),
            CheinCopy(zh: "你能自己做哪些？", en: "What can you do on your own?"),
            CheinCopy(zh: "有资质就传一份", en: "Upload one if you have credentials")
        ]
    }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                loading
            } else if !recovered && state == "error" {
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "主理人资格未确认", en: "Club manager qualification unconfirmed"),
                    detail: L08ClubCopy.hiccup,
                    primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                    onPrimary: { recovered = true }
                )
            } else if state == "signed-out" {
                L08StateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后申请成为主理人", en: "Log in to apply to be a club manager"),
                    primary: L08ClubCopy.logIn,
                    primaryPage: CheinLink.to("login")
                )
            } else if state == "merchant" {
                L08StateBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                    detail: CheinCopy(zh: "一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营", en: "One account can't be both a merchant and a club manager. Switch to the merchant side to continue."),
                    primary: CheinCopy(zh: "切换到商家端", en: "Switch to merchant view"),
                    primaryPage: CheinLink.to("merchant-intro"),
                    secondary: L08Strings.back,
                    secondaryBack: true
                )
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onAppear {
            localize()
            if state == "submitting", !seededSubmit {
                seededSubmit = true
                finishSubmit()
            }
        }
        .onDisappear {
            token = UUID()
            session.toast = nil
        }
        .l08EdgeBack()
        .animation(CheinMotion.push, value: step)
        .animation(CheinMotion.push, value: mode)
    }

    private var loading: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            }
        }
        .padding(CheinSpace.side)
    }

    private var wizard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    CheinBackButton { goBack() }
                    Spacer(minLength: CheinSpace.side)
                    if mode == "form" {
                        L08Text(copy: CheinCopy(zh: "\(step) / 4", en: "\(step) / 4"), style: .subhead, color: CheinColor.textSecondary)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if mode == "intro" {
                    intro
                } else if mode == "done" {
                    done
                } else {
                    progress
                    L08Text(copy: titles[step - 1], style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    stepBody
                    if let submitError {
                        L08InlineNote(title: CheinCopy(zh: "提交没有完成", en: "Submission didn't go through"), detail: submitError, action: L08Strings.retry) { advance() }
                    }
                }
            }
            .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) {
            if mode == "form" {
                L08ReadyButton(
                    title: step == 4 ? CheinCopy(zh: "成为俱乐部主理人", en: "Become a club host") : CheinCopy(zh: "下一步", en: "Next"),
                    ready: canNext && !submitting,
                    busy: submitting
                ) { advance() }
                .padding(CheinSpace.side)
                .background(CheinColor.ground)
            } else if mode == "done" {
                L08ReadyButton(title: CheinCopy(zh: "创建我的俱乐部", en: "Create my club")) {
                    session.leaveForm(to: CheinLink.to("club-create"), state: "step1")
                }
                .padding(CheinSpace.side)
                .background(CheinColor.ground)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight * 7 + CheinSpace.sectionTop)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CheinRadius.l, bottomTrailingRadius: CheinRadius.l, topTrailingRadius: 0, style: .continuous))
                .accessibilityLabel(Text(CheinCopy(zh: "主理人申请封面", en: "Host application cover").text(lang)))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "把你带的人，\n变成你的俱乐部", en: "Turn your crew\ninto a club"), style: .largeTitle, weight: .bold)
                L08ReadyButton(title: CheinCopy(zh: "成为主理人", en: "Become a club host")) {
                    mode = "form"
                    step = 1
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "成为主理人", en: "Become a club host"), style: .largeTitle, weight: .bold)
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                L08Text(copy: CheinCopy(zh: "已生效", en: "In effect"), style: .subhead, weight: .semibold, color: CheinColor.success)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.success.opacity(0.16), in: Capsule())
            labeled(CheinCopy(zh: "主理人", en: "Host"), CheinCopy(zh: leaderName.isEmpty ? "阿柚" : leaderName, en: leaderName.isEmpty ? "Ayou" : leaderName))
            labeled(CheinCopy(zh: "可建俱乐部", en: "Can create clubs"), CheinCopy(zh: "最多 2 个", en: "Up to 2"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var progress: some View {
        HStack(spacing: CheinSpace.cardGap) {
            ForEach(1...4, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill)
                    .frame(height: CheinRadius.xs)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共4步", en: "Step \(step) of 4").text(lang)))
    }

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            labeledField(CheinCopy(zh: "实名/昵称", en: "Real name/nickname"), text: $leaderName, placeholder: CheinCopy(zh: "你的称呼", en: "Your name"), required: true, error: nameError)
            labeledField(CheinCopy(zh: "联系方式", en: "Contact info"), text: $phone, placeholder: CheinCopy(zh: "手机号或微信号", en: "Phone or WeChat ID"), required: true, error: phoneError)
            labeledField(CheinCopy(zh: "身份说明（选填）", en: "Identity note (optional)"), text: $identity, placeholder: CheinCopy(zh: "如 高校社团负责人 / 户外领队", en: "e.g. University club lead / Outdoor guide"), required: false, error: nil)
            labeledField(CheinCopy(zh: "联合创始人（选填）", en: "Co-founder (optional)"), text: $coFounders, placeholder: CheinCopy(zh: "多人用逗号分隔", en: "Separate multiple with commas"), required: false, error: nil)
            L08Foot(copy: CheinCopy(zh: "联系方式不对外展示", en: "Contact info isn’t shown publicly"))
        } else if step == 2 {
            ForEach(L08ClubCopy.experiences, id: \.zh) { item in
                L08Choice(title: item, on: experience == item.zh) {
                    experience = item.zh
                    expError = nil
                }
                .padding(.horizontal, CheinSpace.side)
            }
            if let expError {
                L08FieldError(copy: expError).padding(.horizontal, CheinSpace.side)
            }
            labeledField(CheinCopy(zh: "最大带队人数（选填）", en: "Max team leader count (optional)"), text: $maxSize, placeholder: CheinCopy(zh: "如 50", en: "e.g. 50"), required: false, error: nil, limit: 5)
            labeledField(CheinCopy(zh: "平均参与人数（选填）", en: "Average participants (optional)"), text: $avgSize, placeholder: CheinCopy(zh: "如 20", en: "e.g. 20"), required: false, error: nil, limit: 5)
        } else if step == 3 {
            ForEach(L08ClubCopy.capabilities, id: \.0) { item in
                L08Choice(title: item.1, on: caps.contains(item.0), checkbox: true) {
                    if caps.contains(item.0) { caps.remove(item.0) } else { caps.insert(item.0) }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            L08Foot(copy: CheinCopy(zh: "已选 \(caps.count) 项", en: "Selected \(caps.count)"))
        } else {
            Toggle(isOn: $hasCert) {
                L08Text(copy: CheinCopy(zh: "持导游 / 旅游资质", en: "Licensed guide / tourism qualification"), style: .body, weight: .semibold)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            L08Text(copy: CheinCopy(zh: "资质 / 案例图", en: "Credentials / case photos"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(certs) { cert in
                    certCell(cert)
                }
                if certs.count < 9 {
                    Button(action: addCert) {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(CheinCopy(zh: "添加资质图", en: "Add credential image").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func certCell(_ cert: L08Cert) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                .fill(CheinColor.surface)
                .frame(minHeight: CheinSpace.rowHeight)
                .aspectRatio(1, contentMode: .fit)
            if cert.uploading {
                ProgressView()
                    .tint(CheinColor.textPrimary)
            }
            if cert.failed {
                Button {
                    retry(cert)
                } label: {
                    L08Text(copy: CheinCopy(zh: "上传失败 · 重试", en: "Upload failed · Retry"), style: .caption, color: CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08ClubFormsPressStyle())
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        certs.removeAll { $0.id == cert.id }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(CheinCopy(zh: "删除", en: "Delete").text(lang)))
                }
                Spacer()
            }
        }
    }

    private func labeledField(_ label: CheinCopy, text: Binding<String>, placeholder: CheinCopy, required: Bool, error: CheinCopy?, limit: Int = 30) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                L08Text(copy: label, style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                if required {
                    L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, weight: .bold, color: CheinColor.destructive)
                }
            }
            L08Field(title: placeholder.text(lang), text: text, limit: limit)
                .onChange(of: text.wrappedValue) { _, _ in
                    if label.zh == "实名/昵称" { nameError = nil }
                    if label.zh == "联系方式" { phoneError = nil }
                }
            if let error { L08FieldError(copy: error) }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func labeled(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L08Text(copy: title, style: .body, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            L08Text(copy: value, style: .body, weight: .semibold)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if leaderName == "阿柚" { leaderName = "Ayou" }
        if identity == "户外领队" { identity = "Outdoor guide" }
    }

    private func goBack() {
        token = UUID()
        submitting = false
        if mode == "form" && step > 1 {
            step -= 1
            nameError = nil
            phoneError = nil
            expError = nil
            submitError = nil
            return
        }
        session.leaveForm()
    }

    private func advance() {
        guard !submitting else { return }
        if !canNext {
            if step == 1 {
                nameError = leaderName.trimmingCharacters(in: .whitespaces).isEmpty ? CheinCopy(zh: "请填写称呼", en: "Enter a form of address") : nil
                phoneError = phone.trimmingCharacters(in: .whitespaces).isEmpty ? CheinCopy(zh: "请填写联系方式", en: "Enter contact info") : nil
            }
            if step == 2 { expError = CheinCopy(zh: "请选择你带过多少场", en: "Choose how many sessions you've led") }
            return
        }
        nameError = nil
        phoneError = nil
        expError = nil
        if certs.contains(where: \.uploading) {
            session.say(CheinCopy(zh: "图片还在上传", en: "Image is still uploading"))
            return
        }
        if step < 4 {
            step += 1
            submitError = nil
            return
        }
        submitting = true
        submitError = nil
        finishSubmit()
    }

    private func finishSubmit() {
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard ticket == token else { return }
            submitting = false
            if failOnce {
                failOnce = false
                submitError = CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network error. Check your connection and try again")
                return
            }
            mode = "done"
            session.say(CheinCopy(zh: "已成为俱乐部主理人", en: "Became a club manager"))
        }
    }

    private func addCert() {
        guard certs.count < 9 else { return }
        let willFail = certs.count == 2
        let cert = L08Cert(uploading: true, failed: false)
        certs.append(cert)
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            guard let index = certs.firstIndex(where: { $0.id == cert.id }) else { return }
            certs[index].uploading = false
            certs[index].failed = willFail
        }
    }

    private func retry(_ cert: L08Cert) {
        guard let index = certs.firstIndex(where: { $0.id == cert.id }) else { return }
        certs[index].failed = false
        certs[index].uploading = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard ticket == token else { return }
            guard let index = certs.firstIndex(where: { $0.id == cert.id }) else { return }
            certs[index].uploading = false
            certs[index].failed = false
        }
    }
}

struct ClubCreatePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    @State private var clubType: String
    @State private var prefs: [String]
    @State private var name: String
    @State private var about: String
    @State private var city: String
    @State private var keywords: String
    @State private var style: String
    @State private var cover: String
    @State private var logo: String
    @State private var nameError: CheinCopy?
    @State private var typeError: CheinCopy?
    @State private var cityError: CheinCopy?
    @State private var submitError: CheinCopy?
    @State private var nameTaken: Bool
    @State private var review: Bool
    @State private var submitting = false
    @State private var sheet: String?
    @State private var heldSheet = "cover"
    @State private var pop: L08Dialog?
    @State private var recovered = false
    @State private var token = UUID()
    @State private var localized = false
    @FocusState private var nameFocused: Bool

    init(state: String) {
        self.state = state
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "name-taken": 4][state] ?? 1
        let past1 = step > 1
        let past2 = step > 2 || state == "name-taken"
        let blocked = ["loading", "error", "signed-out", "no-permission", "limit"].contains(state)
        _mode = State(initialValue: state == "success" || state == "review" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _clubType = State(initialValue: past1 ? "兴趣社群" : "")
        _prefs = State(initialValue: past1 ? ["城市定向", "解谜路线"] : [])
        _name = State(initialValue: state == "name-taken" ? "外滩夜行俱乐部" : (past2 || state == "success" || state == "review" ? "北外滩夜走团" : ""))
        _about = State(initialValue: past2 ? "周末夜里一起走一条新路线" : "")
        _city = State(initialValue: state == "name-taken" || state == "success" || state == "review" ? "上海" : "")
        _keywords = State(initialValue: "")
        _style = State(initialValue: "")
        _cover = State(initialValue: past2 ? "夜色" : "")
        _logo = State(initialValue: past2 ? "相机" : "")
        _nameTaken = State(initialValue: false)
        _review = State(initialValue: state == "review")
    }

    private var dirty: Bool {
        !clubType.isEmpty || !name.isEmpty || !logo.isEmpty || !cover.isEmpty || !about.isEmpty || !city.isEmpty || !keywords.isEmpty || !style.isEmpty || !prefs.isEmpty
    }

    private var canNext: Bool {
        switch step {
        case 1: return !clubType.isEmpty
        case 3: return !name.trimmingCharacters(in: .whitespaces).isEmpty && nameError == nil
        case 4: return !city.trimmingCharacters(in: .whitespaces).isEmpty
        default: return true
        }
    }

    private var questions: [CheinCopy] {
        [
            CheinCopy(zh: "选择你的俱乐部类型", en: "Choose your club type"),
            CheinCopy(zh: "哪些最符合你的活动方向？", en: "Which best fit your event direction?"),
            CheinCopy(zh: "完善俱乐部资料", en: "Complete club profile"),
            CheinCopy(zh: "你的俱乐部在哪座城市？", en: "Which city is your club in?")
        ]
    }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                L08StateBox(symbol: "hourglass", title: CheinCopy(zh: "正在确认创建资格", en: "Confirming creation eligibility"))
            } else if !recovered && state == "error" {
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "创建资格未确认", en: "Creation eligibility not confirmed"),
                    detail: L08ClubCopy.hiccup,
                    primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                    onPrimary: { recovered = true },
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else if state == "signed-out" {
                L08StateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后创建俱乐部", en: "Log in to create a club"),
                    primary: L08ClubCopy.logIn,
                    primaryPage: CheinLink.to("login")
                )
            } else if state == "no-permission" {
                L08StateBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "请先成为俱乐部主理人", en: "Become a club host first"),
                    detail: CheinCopy(zh: "申请通过后即可创建与管理俱乐部", en: "Once approved, you can create and manage clubs"),
                    primary: CheinCopy(zh: "前往申请", en: "Go to apply"),
                    primaryPage: CheinLink.to("club-apply"),
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else if state == "limit" {
                L08StateBox(
                    symbol: "tray",
                    title: CheinCopy(zh: "已达创建上限", en: "Creation limit reached"),
                    detail: CheinCopy(zh: "每位主理人最多创建 2 个俱乐部", en: "Each club manager can create up to 2 clubs"),
                    primary: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs"),
                    onPrimary: { session.leaveForm(to: CheinLink.to("club-detail"), state: "owner") },
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onAppear(perform: localize)
        .onDisappear {
            token = UUID()
            session.toast = nil
        }
        .l08EdgeBack()
        .l08Pop($pop)
        .animation(CheinMotion.push, value: step)
        .animation(CheinMotion.push, value: mode)
        .onChange(of: sheet) { _, next in
            if let next { heldSheet = next }
        }
        .overlay {
            L08DragSheet(presented: sheet != nil, full: true, onDismiss: { sheet = nil }) {
                imageSheet(heldSheet)
            }
        }
    }

    private var wizard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { goBack() }
                    Spacer(minLength: CheinSpace.side)
                    if mode == "form" {
                        L08Text(copy: CheinCopy(zh: "\(step) / 4", en: "\(step) / 4"), style: .subhead, color: CheinColor.textSecondary)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if mode == "intro" {
                    intro
                } else if mode == "done" {
                    done
                } else {
                    progress
                    L08Text(copy: questions[step - 1], style: .largeTitle, weight: .bold)
                    stepBody
                    if let error = submitError {
                        L08InlineNote(
                            title: CheinCopy(zh: "创建没有完成", en: "Couldn't finish creating"),
                            detail: error,
                            action: nameTaken ? CheinCopy(zh: "去改名称", en: "Change name") : L08Strings.retry
                        ) {
                            if nameTaken {
                                step = 3
                                submitError = nil
                                nameTaken = false
                                checkName()
                            } else {
                                submit()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) {
            if mode == "form" {
                L08ReadyButton(
                    title: step < 4 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "创建俱乐部", en: "Create club"),
                    ready: canNext && !submitting,
                    busy: submitting
                ) { advance() }
                .padding(CheinSpace.side)
                .background(CheinColor.ground)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight * 7 + CheinSpace.sectionTop)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CheinRadius.l, bottomTrailingRadius: CheinRadius.l, topTrailingRadius: 0, style: .continuous))
                .accessibilityLabel(Text(CheinCopy(zh: "创建俱乐部封面", en: "Create club cover").text(lang)))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "召集同好，带大家去走城市主题", en: "Gather like-minded people and lead them through city themes"), style: .body, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "建一个俱乐部", en: "Create a club"), style: .largeTitle, weight: .bold)
                L08ReadyButton(title: CheinCopy(zh: "开始创建", en: "Start creating")) {
                    mode = "form"
                    step = 1
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "checkmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.success.opacity(0.16), in: Circle())
            L08Text(
                copy: review
                    ? CheinCopy(zh: "已重新提交，等待审核", en: "Resubmitted, awaiting review")
                    : CheinCopy(zh: "俱乐部已创建", en: "Club created"),
                style: .title2,
                weight: .bold
            )
            L08Text(copy: CheinCopy(zh: "\(name) · \(city)", en: "\(name) · \(city)"), style: .body, color: CheinColor.textSecondary)
            L08ReadyButton(title: CheinCopy(zh: "进入俱乐部管理", en: "Open club management")) {
                session.leaveForm(to: CheinLink.to("club-detail"), state: "owner")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var progress: some View {
        HStack(spacing: CheinSpace.cardGap) {
            ForEach(1...4, id: \.self) { index in
                Capsule().fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(height: CheinRadius.xs)
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共4步", en: "Step \(step) of 4").text(lang)))
    }

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            ForEach(L08ClubCopy.types, id: \.zh) { type in
                L08Choice(title: type, on: clubType == type.zh) {
                    clubType = clubType == type.zh ? "" : type.zh
                    typeError = nil
                }
            }
            if let typeError { L08FieldError(copy: typeError) }
        } else if step == 2 {
            L08WrapLayout(spacing: CheinSpace.side) {
                ForEach(L08ClubCopy.directions, id: \.zh) { item in
                    CheinChip(item.text(lang), isOn: prefs.contains(item.zh)) { togglePref(item) }
                }
            }
            L08Text(copy: CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) / 3"), style: .footnote, color: CheinColor.textSecondary)
                .accessibilityLabel(Text(CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) of 3").text(lang)))
        } else if step == 3 {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                imageButton(CheinCopy(zh: "封面 · 16:9 横图", en: "Cover · 16:9 landscape"), access: CheinCopy(zh: "选择俱乐部封面", en: "Choose a club cover"), value: cover) { sheet = "cover" }
                imageButton(CheinCopy(zh: "Logo 1:1", en: "Logo 1:1"), access: CheinCopy(zh: "选择俱乐部Logo", en: "Choose a club logo"), value: logo) { sheet = "logo" }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "俱乐部名称", en: "Club name"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, weight: .bold, color: CheinColor.destructive)
                }
                L08Field(title: CheinCopy(zh: "给你的俱乐部起个名字", en: "Name your club").text(lang), text: $name)
                    .focused($nameFocused)
                    .onChange(of: name) { _, _ in
                        nameError = nil
                        nameTaken = false
                    }
                    .onChange(of: nameFocused) { _, focused in
                        if !focused { checkName() }
                    }
                if let nameError { L08FieldError(copy: nameError) }
                L08Text(copy: CheinCopy(zh: "一句话介绍（选填）", en: "One-line intro (optional)"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Area(title: CheinCopy(zh: "用一句话说清你的俱乐部是做什么的", en: "Describe what your club does in one sentence").text(lang), text: $about, limit: 60)
                L08Text(copy: CheinCopy(zh: "\(about.count)/60", en: "\(about.count)/60"), style: .caption, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "城市", en: "City"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, weight: .bold, color: CheinColor.destructive)
                }
                L08Field(title: CheinCopy(zh: "如 上海", en: "e.g. Shanghai").text(lang), text: $city, limit: 20)
                    .onChange(of: city) { _, _ in cityError = nil }
                if let cityError { L08FieldError(copy: cityError) }
            }
            L08WrapLayout(spacing: CheinSpace.side) {
                ForEach(L08ClubCopy.cities, id: \.zh) { item in
                    CheinChip(item.text(lang), isOn: city == item.zh || city == item.en) {
                        city = item.text(lang)
                        cityError = nil
                    }
                }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "核心关键词（选填）", en: "Core keywords (optional)"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Field(title: CheinCopy(zh: "逗号分隔，如 徒步，摄影", en: "Separate with commas, e.g. hiking, photography").text(lang), text: $keywords, limit: 60)
                L08Text(copy: CheinCopy(zh: "风格/调性（选填）", en: "Style/tone (optional)"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Field(title: CheinCopy(zh: "如 沉浸剧情", en: "e.g. Immersive story").text(lang), text: $style)
            }
        }
    }

    private func imageButton(_ title: CheinCopy, access: CheinCopy, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: value.isEmpty ? "plus" : "checkmark")
                    .font(.chein(.title3, weight: .bold))
                L08Text(copy: value.isEmpty ? title : CheinCopy(zh: value, en: value), style: .caption)
            }
            .foregroundStyle(value.isEmpty ? CheinColor.textSecondary : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .accessibilityLabel(Text(access.text(lang)))
    }

    private func imageSheet(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: kind == "cover" ? CheinCopy(zh: "选择封面", en: "Choose a cover") : CheinCopy(zh: "选择 Logo", en: "Choose Logo"), style: .title3, weight: .bold)
                ForEach(L08ClubCopy.pictures, id: \.zh) { picture in
                    Button {
                        if kind == "cover" { cover = picture.text(lang) } else { logo = picture.text(lang) }
                        sheet = nil
                    } label: {
                        HStack {
                            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                .fill(CheinColor.secondaryFill)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.fieldHeight)
                            L08Text(copy: picture, style: .body, weight: .semibold)
                            Spacer()
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                }
                L08ReadyButton(title: CheinCopy(zh: "拍摄", en: "Shoot"), kind: .secondary) {
                    let shot = CheinCopy(zh: "拍摄", en: "Shoot").text(lang)
                    if kind == "cover" { cover = shot } else { logo = shot }
                    sheet = nil
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private func togglePref(_ item: CheinCopy) {
        if let index = prefs.firstIndex(of: item.zh) {
            prefs.remove(at: index)
        } else if prefs.count >= 3 {
            session.say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
        } else {
            prefs.append(item.zh)
        }
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if name == "北外滩夜走团" { name = "North Bund night walk group" }
        if name == "外滩夜行俱乐部" { name = "Bund Night Walk Club" }
        if about == "周末夜里一起走一条新路线" { about = "Walk a new route together on weekend nights" }
        if city == "上海" { city = "Shanghai" }
        if cover == "夜色" { cover = "Dusk" }
        if logo == "相机" { logo = "Camera" }
    }

    private func goBack() {
        token = UUID()
        submitting = false
        if mode == "form" && step > 1 {
            step -= 1
            return
        }
        if mode != "done" && dirty {
            pop = L08Dialog(
                title: CheinCopy(zh: "放弃创建俱乐部？", en: "Discard club creation?"),
                message: CheinCopy(zh: "已填写的内容不会保存", en: "What you've entered won't be saved"),
                confirmTitle: CheinCopy(zh: "放弃", en: "Give up"),
                cancelTitle: CheinCopy(zh: "继续填写", en: "Continue filling out"),
                destructive: true,
                onConfirm: { session.leaveForm() }
            )
            return
        }
        session.leaveForm()
    }

    private func checkName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let taken = L08ClubCopy.taken.contains { $0.compare(trimmed, options: .caseInsensitive) == .orderedSame }
        nameError = taken ? CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another") : nil
    }

    private func advance() {
        guard !submitting else { return }
        if step == 3 { checkName() }
        if !canNext {
            if step == 1 { typeError = CheinCopy(zh: "请选择俱乐部类型", en: "Choose a club type") }
            if step == 3 && name.trimmingCharacters(in: .whitespaces).isEmpty {
                nameError = CheinCopy(zh: "请给俱乐部起个名字", en: "Give your club a name")
            }
            if step == 4 { cityError = CheinCopy(zh: "请填写所在城市", en: "Enter your city") }
            return
        }
        if step < 4 {
            step += 1
            return
        }
        submit()
    }

    private func submit() {
        submitting = true
        submitError = nil
        let ticket = token
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1100))
            guard ticket == token else { return }
            submitting = false
            let taken = L08ClubCopy.taken.contains { $0.compare(trimmed, options: .caseInsensitive) == .orderedSame }
            if taken {
                nameError = CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another")
                submitError = nameError
                nameTaken = true
                return
            }
            mode = "done"
        }
    }
}

struct ClubEditPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var name: String
    @State private var city: String
    @State private var keywords: String
    @State private var styleName: String
    @State private var intro: String
    @State private var clubType: String
    @State private var prefs: [String]
    @State private var memberFirst = true
    @State private var needsReview: Bool
    @State private var quota = 4
    @State private var dirty: Bool
    @State private var saving = false
    @State private var handling: Set<Int> = []
    @State private var showDraft: Bool
    @State private var saveError: Bool
    @State private var failOnce: Bool
    @State private var fieldError: CheinCopy?
    @State private var sheet: L08EditSheet?
    @State private var heldSheet: L08EditSheet = .dissolve
    @State private var pop: L08Dialog?
    @State private var handled: Set<Int> = []
    @State private var recovered = false
    @State private var token = UUID()
    @State private var localized = false
    @State private var logo = true
    @State private var cover = true

    init(state: String) {
        self.state = state
        let club = L08Data.bund
        _name = State(initialValue: club.name.zh)
        _city = State(initialValue: club.city.zh)
        _keywords = State(initialValue: "城市探索、解谜")
        _styleName = State(initialValue: "轻松")
        _intro = State(initialValue: L08ClubCopy.profileIntro.zh)
        _clubType = State(initialValue: club.type.zh)
        _prefs = State(initialValue: ["城市定向", "解谜路线"])
        _needsReview = State(initialValue: club.joinPolicy == 1)
        _dirty = State(initialValue: state == "save-failed")
        _showDraft = State(initialValue: state == "draft")
        _saveError = State(initialValue: state == "save-failed")
        _failOnce = State(initialValue: state == "save-failed")
    }

    private var prefsLabel: CheinCopy {
        let picked = L08ClubCopy.directions.filter { prefs.contains($0.zh) }
        if picked.isEmpty { return CheinCopy(zh: "未选择", en: "Not selected") }
        let joined = picked.map(\.zh).joined(separator: "、")
        if joined == "城市定向、解谜路线" {
            return CheinCopy(zh: "城市定向、解谜路线", en: "City Orienteering, puzzle routes")
        }
        return CheinCopy(zh: joined, en: picked.map(\.en).joined(separator: ", "))
    }

    private var typeLabel: CheinCopy {
        L08ClubCopy.types.first { $0.zh == clubType } ?? CheinCopy(zh: clubType, en: clubType)
    }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                }
            } else if !recovered && state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    L08StateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂无编辑权限", en: "No edit permission"),
                        detail: CheinCopy(zh: "只有主理人和管理员可以编辑俱乐部资料", en: "Only the club manager and admins can edit club info"),
                        primary: L08Strings.back,
                        primaryBack: true
                    )
                }
            } else if !recovered && (state == "error" || state == "offline") {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    L08StateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline"
                            ? CheinCopy(zh: "网络连接失败", en: "Network connection failed")
                            : CheinCopy(zh: "编辑资料没能打开", en: "Couldn’t open Edit profile"),
                        detail: state == "offline"
                            ? CheinCopy(zh: "检查网络后重新读取", en: "Check your network, then reload")
                            : L08ClubCopy.hiccup,
                        primary: CheinCopy(zh: "重新读取", en: "Reload"),
                        onPrimary: { recovered = true }
                    )
                }
            } else {
                form
            }
        }
        .background(CheinColor.ground)
        .onAppear {
            localize()
            if state == "dissolve" { sheet = .dissolve }
        }
        .onDisappear {
            token = UUID()
            session.toast = nil
        }
        .l08EdgeBack()
        .l08Pop($pop)
        .onChange(of: sheet?.id) { _, _ in
            if let sheet { heldSheet = sheet }
        }
        .overlay {
            L08DragSheet(presented: sheet != nil, full: true, onDismiss: { sheet = nil }) {
                editSheet(heldSheet)
            }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center) {
                    CheinBackButton { goBack() }
                    L08Text(copy: CheinCopy(zh: "编辑资料", en: "Edit profile"), style: .largeTitle, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
                if showDraft {
                    draftBanner
                }
                L08SectionTitle(copy: CheinCopy(zh: "俱乐部形象", en: "Club image"))
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    pictureButton(CheinCopy(zh: "头像", en: "Avatar"), label: CheinCopy(zh: "更换俱乐部头像", en: "Change club avatar"), filled: logo) { sheet = .image("logo") }
                    pictureButton(CheinCopy(zh: "封面", en: "Cover"), label: CheinCopy(zh: "更换俱乐部封面", en: "Change club cover"), filled: cover) { sheet = .image("cover") }
                }
                .padding(.horizontal, CheinSpace.side)
                L08SectionTitle(copy: CheinCopy(zh: "基础信息", en: "Basic info"))
                L08Group {
                    editRow(CheinCopy(zh: "名称", en: "Name"), text: $name, placeholder: CheinCopy(zh: "俱乐部名称", en: "Club name"), required: true)
                    editRow(CheinCopy(zh: "城市", en: "City"), text: $city, placeholder: CheinCopy(zh: "所在城市", en: "City"), required: true)
                    editRow(CheinCopy(zh: "关键词", en: "Keyword"), text: $keywords, placeholder: CheinCopy(zh: "如：城市探索、解谜（选填）", en: "e.g. City exploration, puzzles (optional)"), required: false)
                    editRow(CheinCopy(zh: "风格", en: "Style"), text: $styleName, placeholder: CheinCopy(zh: "如：轻松、沉浸、硬核（选填）", en: "e.g. Casual, immersive, hardcore (optional)"), required: false)
                }
                if let fieldError {
                    L08FieldError(copy: fieldError).padding(.horizontal, CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "俱乐部介绍", en: "Club intro"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                    L08Area(title: CheinCopy(zh: "简单介绍你的俱乐部，以及你希望创造怎样的活动体验。", en: "Briefly introduce your club and the kind of event experience you hope to create.").text(lang), text: $intro, limit: 200)
                        .accessibilityLabel(Text(CheinCopy(zh: "俱乐部介绍，最多 200 字", en: "Club intro, up to 200 characters").text(lang)))
                        .onChange(of: intro) { _, _ in mark() }
                    L08Text(copy: CheinCopy(zh: "\(intro.count)/200", en: "\(intro.count)/200"), style: .caption, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, CheinSpace.side)
                L08SectionTitle(copy: CheinCopy(zh: "定位", en: "Location"))
                L08Group {
                    CheinRow(CheinCopy(zh: "俱乐部类型", en: "Club type").text(lang), value: typeLabel.text(lang)) { sheet = .type }
                    CheinRow(CheinCopy(zh: "活动倾向", en: "Event preferences").text(lang), value: prefsLabel.text(lang)) { sheet = .prefs }
                }
                L08SectionTitle(copy: CheinCopy(zh: "会员经营配置", en: "Membership operations settings"))
                L08Group {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L08Text(copy: CheinCopy(zh: "当前：公开加入 · 成员保留 4 个名额", en: "Current: Open to join · 4 spots reserved for members"), style: .body, weight: .semibold)
                        L08Text(copy: CheinCopy(zh: "仅主理人可设置", en: "Only the club manager can set this"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    Toggle(isOn: $memberFirst) {
                        L08Text(copy: CheinCopy(zh: "成员优先报名", en: "Member priority sign-up"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .onChange(of: memberFirst) { _, _ in mark() }
                    Toggle(isOn: $needsReview) {
                        L08Text(copy: CheinCopy(zh: "入会需要审批", en: "Joining requires approval"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .onChange(of: needsReview) { _, _ in mark() }
                    HStack(spacing: CheinSpace.cardGap) {
                        L08Text(copy: CheinCopy(zh: "成员保留名额", en: "Member reserved spots"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L08Text(copy: CheinCopy(zh: "\(quota) 个", en: "\(quota)"), color: CheinColor.textSecondary)
                        Button { quota = max(0, quota - 1); mark() } label: {
                            Image(systemName: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "减少", en: "Reduce").text(lang)))
                        Button { quota = min(20, quota + 1); mark() } label: {
                            Image(systemName: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "增加", en: "Increase").text(lang)))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                }
                L08Foot(copy: CheinCopy(zh: "只有主理人能改经营配置", en: "Only the club manager can change business settings"))
                L08SectionTitle(copy: CheinCopy(zh: "危险操作", en: "Dangerous action"))
                L08Group {
                    Button(action: askDissolve) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L08Text(copy: CheinCopy(zh: "解散俱乐部", en: "Disband club"), style: .body, weight: .semibold, color: CheinColor.destructive)
                            L08Text(copy: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。", en: "Members will lose access to the club and group chat; existing sign-ups won't be refunded automatically."), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(CheinSpace.side)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
                if saveError {
                    L08InlineNote(
                        title: CheinCopy(zh: "保存失败", en: "Save failed"),
                        detail: CheinCopy(zh: "网络异常，修改仍保留在本页，请重试", en: "Network error; your changes are kept on this page. Please retry"),
                        action: L08Strings.retry,
                        onAction: save
                    )
                }
                L08ReadyButton(title: CheinCopy(zh: "保存修改", en: "Save changes"), ready: dirty, busy: saving) { save() }
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground)
    }

    private var draftBanner: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Image(systemName: "info.circle")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                L08Text(copy: CheinCopy(zh: "本机有一份未保存的草稿（12月10日 22:41）", en: "There's an unsaved draft on this device (Dec 10, 22:41)"), style: .subhead)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            L08WrapLayout(spacing: CheinSpace.side) {
                Button {
                    showDraft = false
                    name = lang == .en ? "Bund Night Walk Club · Winter" : "外滩夜行俱乐部 · 冬季"
                    mark()
                    session.say(CheinCopy(zh: "已恢复草稿", en: "Draft restored"))
                } label: {
                    Text(CheinCopy(zh: "恢复草稿", en: "Restore draft").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L08ClubFormsPressStyle())
                Button {
                    showDraft = false
                    session.say(CheinCopy(zh: "已读取当前资料", en: "Current profile loaded"))
                } label: {
                    Text(CheinCopy(zh: "放弃本机草稿，读取当前资料", en: "Discard this device's draft and load current data").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L08ClubFormsPressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func pictureButton(_ title: CheinCopy, label: CheinCopy, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: filled ? "photo" : "plus")
                    .font(.chein(.title2))
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.cta)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L08Text(copy: title, style: .caption, color: CheinColor.textSecondary)
            }
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func editRow(_ label: CheinCopy, text: Binding<String>, placeholder: CheinCopy, required: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.cardGap) {
                L08Text(copy: label, style: .body, weight: .semibold)
                if required {
                    L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .body, weight: .bold, color: CheinColor.destructive)
                }
            }
            .frame(minWidth: CheinSpace.rowHeight, alignment: .leading)
            TextField(placeholder.text(lang), text: text, axis: .vertical)
                .lineLimit(1...4)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .trailing)
                .onChange(of: text.wrappedValue) { _, _ in
                    mark()
                    fieldError = nil
                }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func mark() { dirty = true }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if name == L08Data.bund.name.zh { name = L08Data.bund.name.en }
        if city == L08Data.bund.city.zh { city = L08Data.bund.city.en }
        if keywords == "城市探索、解谜" { keywords = "City exploration, puzzles" }
        if styleName == "轻松" { styleName = "Easy" }
        if intro == L08ClubCopy.profileIntro.zh { intro = L08ClubCopy.profileIntro.en }
    }

    private func goBack() {
        token = UUID()
        if dirty {
            pop = L08Dialog(
                title: CheinCopy(zh: "放弃本轮修改", en: "Discard this round's changes"),
                message: nil,
                confirmTitle: CheinCopy(zh: "确认放弃", en: "Confirm give up"),
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                destructive: true,
                onConfirm: { session.leaveForm() }
            )
            return
        }
        session.leaveForm()
    }

    private func save() {
        if saving { return }
        if !dirty {
            session.say(CheinCopy(zh: "还没有修改", en: "No changes yet"))
            return
        }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            fieldError = CheinCopy(zh: "请填写俱乐部名称", en: "Enter a club name")
            return
        }
        if city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            fieldError = CheinCopy(zh: "请填写所在城市", en: "Enter your city")
            return
        }
        saving = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            saving = false
            if failOnce {
                failOnce = false
                saveError = true
                return
            }
            saveError = false
            dirty = false
            session.say(CheinCopy(zh: "已保存", en: "Saved"))
        }
    }

    private func askDissolve() {
        pop = L08Dialog(
            title: CheinCopy(zh: "解散「外滩夜行俱乐部」？", en: "Disband “Bund Night Walk Club”?"),
            message: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。解散前需要先处理完所有资金。", en: "Members will lose access to the club and group chat; existing sign-ups won't be refunded automatically. All funds must be settled before disbanding."),
            confirmTitle: CheinCopy(zh: "检查解散条件", en: "Check disband conditions"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { sheet = .dissolve }
        )
    }

    @ViewBuilder private func editSheet(_ item: L08EditSheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                switch item {
                case .image(let kind):
                    L08Text(copy: kind == "cover" ? CheinCopy(zh: "更换封面", en: "Change cover") : CheinCopy(zh: "更换头像", en: "Change avatar"), style: .title3, weight: .bold)
                    ForEach(L08ClubCopy.pictures, id: \.zh) { picture in
                        Button {
                            if kind == "cover" { cover = true } else { logo = true }
                            mark()
                            sheet = nil
                        } label: {
                            HStack {
                                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                    .fill(CheinColor.secondaryFill)
                                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.fieldHeight)
                                L08Text(copy: picture, style: .body, weight: .semibold)
                                Spacer()
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                case .type:
                    L08Text(copy: CheinCopy(zh: "俱乐部类型", en: "Club type"), style: .title3, weight: .bold)
                    ForEach(L08ClubCopy.types, id: \.zh) { type in
                        Button {
                            clubType = type.zh
                            mark()
                            sheet = nil
                        } label: {
                            HStack {
                                L08Text(copy: type, style: .body, weight: .semibold)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if clubType == type.zh { Image(systemName: "checkmark") }
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "俱乐部类型：\(type.zh)", en: "Club type: \(type.en)").text(lang)))
                    }
                case .prefs:
                    prefSheet
                case .dissolve:
                    dissolveSheet
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var prefSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "活动倾向", en: "Event preferences"), style: .title3, weight: .bold)
            L08WrapLayout {
                ForEach(L08ClubCopy.directions, id: \.zh) { item in
                    CheinChip(item.text(lang), isOn: prefs.contains(item.zh)) {
                        if let index = prefs.firstIndex(of: item.zh) {
                            prefs.remove(at: index)
                        } else if prefs.count >= 3 {
                            session.say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
                            return
                        } else {
                            prefs.append(item.zh)
                        }
                    }
                }
            }
            L08Text(copy: CheinCopy(zh: "已选 \(prefs.count) 个", en: "Selected \(prefs.count)"), style: .footnote, color: CheinColor.textSecondary)
            L08ReadyButton(title: CheinCopy(zh: "应用", en: "Use")) {
                mark()
                sheet = nil
            }
        }
    }

    private var dissolveSheet: some View {
        let items: [(CheinCopy, CheinCopy, CheinCopy)] = [
            (
                CheinCopy(zh: "外滩夜行档案 · 12月12日场", en: "Bund Night Walk archive · Dec 12 session"),
                CheinCopy(zh: "6 笔报名未结束 · ¥408.00", en: "6 sign-ups still open · ¥408.00"),
                CheinCopy(zh: "去退款", en: "Request refund")
            ),
            (
                CheinCopy(zh: "老码头咖啡 · 合作分润", en: "Old Dock Coffee · partner revenue share"),
                CheinCopy(zh: "待商家确认 · ¥120.00", en: "Awaiting merchant confirmation · ¥120.00"),
                CheinCopy(zh: "去处理", en: "Handle")
            )
        ]
        let ready = handled.count == items.count
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "解散前待处理", en: "To do before disbanding"), style: .title3, weight: .bold)
            L08Text(copy: CheinCopy(zh: "这些资金事实即使原合作或主题已隐藏也会保留。逐笔处理、系统确认终态后才能解散。", en: "These fund records are kept even if the original partnership or theme is hidden. You can only disband after each item is handled and the system confirms the final status."), style: .subhead, color: CheinColor.textSecondary)
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L08Text(copy: item.0, style: .body, weight: .semibold)
                        L08Text(copy: item.1, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if handled.contains(index) {
                        L08Text(copy: CheinCopy(zh: "已处理", en: "Handled"), style: .caption, weight: .semibold, color: CheinColor.success)
                            .frame(minHeight: CheinHit.minimum)
                    } else {
                        Button {
                            guard !handling.contains(index) else { return }
                            handling.insert(index)
                            let ticket = token
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(800))
                                guard ticket == token else { return }
                                handling.remove(index)
                                handled.insert(index)
                            }
                        } label: {
                            Group {
                                if handling.contains(index) {
                                    ProgressView().tint(CheinColor.primaryText)
                                } else {
                                    Text(item.2.text(lang))
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "\(item.2.zh)：\(item.0.zh)", en: "\(item.2.en): \(item.0.en)").text(lang)))
                    }
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            Button {
                guard ready else {
                    session.say(CheinCopy(zh: "暂时不能解散：还有待处理的资金", en: "Can't disband yet: funds are still pending"))
                    return
                }
                sheet = nil
                let ticket = token
                session.say(CheinCopy(zh: "俱乐部已解散", en: "Club disbanded"))
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    guard ticket == token else { return }
                    session.leaveForm(to: CheinLink.to("club-mine"))
                }
            } label: {
                Text(CheinCopy(zh: "解散俱乐部", en: "Disband club").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive, in: Capsule())
                    .opacity(ready ? 1 : 0.4)
            }
            .buttonStyle(L08ClubFormsPressStyle())
            L08ReadyButton(title: CheinCopy(zh: "改为转让主理人", en: "Transfer club manager instead"), kind: .secondary) {
                sheet = nil
                session.leaveForm(to: CheinLink.to("club-governance"))
            }
        }
    }
}

enum L08EditSheet: Identifiable {
    case image(String)
    case type
    case prefs
    case dissolve
    var id: String {
        switch self {
        case .image(let kind): return "image-\(kind)"
        case .type: return "type"
        case .prefs: return "prefs"
        case .dissolve: return "dissolve"
        }
    }
}

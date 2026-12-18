import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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
        CheinCopy(zh: "1-5场", en: "1–5 events"),
        CheinCopy(zh: "5-20场", en: "5–20 events"),
        CheinCopy(zh: "20场以上", en: "20+ events")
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
    /// Step 4 of 成为主理人 keeps 提交中… on the pill. Other busy buttons stay spinner-only.
    var busyKeepsTitle: Bool = false
    var kind: CheinButton.Kind = .primary
    let action: () -> Void

    var body: some View {
        let showTitle = !busy || busyKeepsTitle
        return ZStack {
            CheinButton(title.text(lang), kind: kind, haptic: .light, action: action)
                .opacity(showTitle ? (ready || busyKeepsTitle ? 1 : 0.38) : 0)
            if busy && !busyKeepsTitle {
                ProgressView()
                    .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
        }
        .allowsHitTesting(!busy)
        .accessibilityElement(children: .combine)
    }
}

/// `.field input`: elevated fill, 22 pt continuous corners, 18 pt inset, 58 pt tall; `.field.err` tints the fill red.
struct L08Field: View {
    let title: String
    @Binding var text: String
    var limit: Int = 30
    var error: Bool = false
    var embedded = false

    var body: some View {
        TextField(title, text: $text, axis: .vertical)
            .lineLimit(1...4)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: embedded ? CheinHit.minimum : CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, 18)
            .background(embedded ? Color.clear : (error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface), in: CheinRadius.continuous(CheinRadius.card))
            .animation(CheinMotion.pop, value: error)
            .onChange(of: text) { _, newValue in
                if newValue.count > limit { text = String(newValue.prefix(limit)) }
            }
    }
}

/// `.field textarea`: same fill and corners as `L08Field`, 110 pt minimum height.
struct L08Area: View {
    let title: String
    @Binding var text: String
    var limit: Int
    var error: Bool = false
    var embedded = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
                    .padding(.vertical, embedded ? 8 : 18)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .scrollContentBackground(.hidden)
                .frame(minHeight: embedded ? 76 : 110 - 26)
                .padding(.horizontal, 13)
                .padding(.vertical, embedded ? 0 : 10)
        }
        .background(embedded ? Color.clear : (error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface), in: CheinRadius.continuous(CheinRadius.card))
        .onChange(of: text) { _, newValue in
            if newValue.count > limit { text = String(newValue.prefix(limit)) }
        }
    }
}

/// `.clubs-a-ferr`: 13 pt warn glyph + 12 pt red line, 6 pt under the field, 4 pt inset.
struct L08FieldError: View {
    let copy: CheinCopy
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            L08Text(copy: copy, style: .caption, color: CheinColor.destructive)
        }
        .padding(.top, 6)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct L08Choice: View {
    let title: CheinCopy
    let on: Bool
    var checkbox: Bool = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L08Text(copy: title, style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                L08FmMark(on: on, checkbox: checkbox)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinRadius.xs)
            .frame(minHeight: 56)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(CheinColor.primaryFill.opacity(on ? 1 : 0), lineWidth: 1.5)
            )
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08FmOptPressStyle())
        .foregroundStyle(CheinColor.textPrimary)
        .animation(CheinMotion.pop, value: on)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// `.clubs-a-imgs button:active{transform:scale(.97)}`.
struct L08FmImgPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.clubs-a-opt:active{transform:scale(.98)}`.
struct L08FmOptPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Radio / checkbox glyph of the prototype's `.clubs-a-radio` / `.clubs-a-check`: an outline that fills white,
/// with a black dot or tick that pops in on the spring.
struct L08FmMark: View {
    let on: Bool
    var checkbox: Bool = false

    var body: some View {
        ZStack {
            if checkbox {
                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                    .strokeBorder(CheinColor.textTertiary, lineWidth: 1.5)
                    .opacity(on ? 0 : 1)
                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                    .fill(CheinColor.primaryFill)
                    .opacity(on ? 1 : 0)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .scaleEffect(on ? 1 : 0.3)
                    .opacity(on ? 1 : 0)
            } else {
                Circle()
                    .strokeBorder(CheinColor.textTertiary, lineWidth: 1.5)
                    .opacity(on ? 0 : 1)
                Circle()
                    .fill(CheinColor.primaryFill)
                    .opacity(on ? 1 : 0)
                Circle()
                    .fill(CheinColor.primaryText)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    .scaleEffect(on ? 1 : 0.2)
                    .opacity(on ? 1 : 0)
            }
        }
        .frame(width: 22, height: 22)
        .animation(CheinMotion.pop, value: on)
        .accessibilityHidden(true)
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
    var dismissTitle: CheinCopy? = nil
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var visible = false
    @State private var offset: CGFloat = 800
    @State private var dragging = false
    @State private var closing = false
    @State private var sheetHeight: CGFloat = 400
    @State private var dismisses = 0
    @State private var generation = 0
    @State private var snapArmed = false
    @State private var closeTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let travel = max(sheetHeight, 1)
            let progress = min(1, max(0, offset) / travel)
            let scrim = (visible ? 0.45 : 0) * (1 - progress)
            ZStack(alignment: .bottom) {
                CheinColor.settingsGround.opacity(buried ? 0 : scrim)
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
        .transaction { transaction in
            if dismissTitle != nil && reduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .onAppear { sync(presented) }
        .onChange(of: presented) { _, show in sync(show) }
    }

    @ViewBuilder private func sheet(in geo: GeometryProxy) -> some View {
        if let dismissTitle {
            if visible || presented {
                dismissibleSheet(dismissTitle, in: geo)
            }
        } else {
            standardSheet(in: geo)
        }
    }

    private func dismissibleSheet(_ title: CheinCopy, in geo: GeometryProxy) -> some View {
        let height = max(1, geo.size.height - 54)
        let shape = UnevenRoundedRectangle(topLeadingRadius: CheinRadius.sheet, topTrailingRadius: CheinRadius.sheet)
        return VStack(spacing: 0) {
            VStack(spacing: 20) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: 36, height: 5)
                    .padding(.top, 9)
                L08Text(copy: title, style: .body, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 64)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.bottom, CheinSpace.side)
            .contentShape(Rectangle())
            .gesture(drag)
            .overlay(alignment: .topLeading) {
                Button { requestClose(height) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 39, height: 39)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.16)))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08ClubFormsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .padding(.leading, 11)
                .padding(.top, 38)
            }
            content()
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .onAppear { sheetHeight = height }
        .onChange(of: height) { _, next in sheetHeight = next }
        .background(CheinColor.surface.opacity(0.8), in: shape)
        .background(.ultraThinMaterial, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(CheinColor.textPrimary.opacity(0.12)).allowsHitTesting(false))
        .accessibilityElement(children: visible && !buried ? .contain : .ignore)
        .accessibilityAddTraits(visible && !buried ? .isModal : [])
        .accessibilityAction(.escape) { requestClose(height) }
        .accessibilityHidden(!visible || buried)
    }

    private func standardSheet(in geo: GeometryProxy) -> some View {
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
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                guard !buried else { return }
                closeTask?.cancel()
                closing = false
                visible = true
                dragging = true
                let raw = value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    offset = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let travel = max(sheetHeight, 1)
                let inZone = raw > travel * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    dismisses += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let travel = max(sheetHeight, 1)
                let projected = value.predictedEndTranslation.height
                if projected > travel * 0.5 {
                    requestClose(travel, velocity: value.velocity.height, tick: snapArmed == false)
                } else {
                    snapArmed = false
                    withAnimation(L08Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                        offset = 0
                    }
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

    private func requestClose(_ travel: CGFloat, velocity: CGFloat = 0, tick: Bool = true) {
        guard visible, !buried else { return }
        closeTask?.cancel()
        closing = true
        if tick { dismisses += 1 }
        snapArmed = false
        let ticket = generation
        withAnimation(L08Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: velocity)) {
            visible = false
            offset = travel
        }
        closeTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard Task.isCancelled == false, ticket == generation else { return }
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

/// The prototype's alert dialog (`P.openDialog`): a centered #1C1C1F card with 38 pt corners, a warn glyph for
/// destructive asks, centered title + message, and the two pills side by side — the white confirm pill first
/// (red label when destructive), the grey cancel pill second. It scales in from 1.08 on the spring.
struct L08PopCard: View {
    @Environment(\.cheinLang) private var lang
    let dialog: L08Dialog
    var onConfirmStart: (() -> Void)? = nil
    var onClose: () -> Void
    @State private var shown = false
    @State private var closing = false
    @State private var confirms = 0
    @State private var cancels = 0

    var body: some View {
        ZStack {
            CheinColor.settingsGround.opacity(shown ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close(confirm: false) }
            card
                .padding(.horizontal, 18)
                .scaleEffect(shown ? 1 : 1.08)
                .opacity(shown ? 1 : 0)
        }
        .animation(CheinMotion.pop, value: shown)
        .cheinHaptic(.light, trigger: confirms)
        .cheinHaptic(.light, trigger: cancels)
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 0) {
            if dialog.destructive {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title1, weight: .regular))
                    .foregroundStyle(CheinColor.destructive)
                    .frame(width: 40, height: 40)
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
            }
            L08Text(copy: dialog.title, style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, dialog.message == nil ? 22 : 10)
            if let message = dialog.message {
                L08Text(copy: message, style: .subhead, color: CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 22)
            }
            HStack(spacing: 10) {
                pill(dialog.confirmTitle, fill: CheinColor.primaryFill, ink: dialog.destructive ? CheinColor.destructive : CheinColor.primaryText) {
                    confirms += 1
                    close(confirm: true)
                }
                if let cancel = dialog.cancelTitle {
                    pill(cancel, fill: CheinColor.secondaryFill, ink: CheinColor.textPrimary) {
                        cancels += 1
                        close(confirm: false)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 30)
        .padding(.horizontal, 22)
        .padding(.bottom, 22)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(
            CheinRadius.continuous(CheinRadius.sheet)
                .strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
        )
    }

    private func pill(_ title: CheinCopy, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L08FmDialogPressStyle())
    }

    private func close(confirm: Bool) {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.pop) { shown = false }
        if confirm { onConfirmStart?() }
        let action = dialog.onConfirm
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
            if confirm { action() }
        }
    }
}

/// `.rv-btn:active{transform:scale(.97);filter:brightness(1.1)}`.
struct L08FmDialogPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? 0.1 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L08PopMenu<Content: View>: View {
    var presented: Bool
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .bottom) {
            CheinColor.settingsGround.opacity(shown ? 0.45 : 0)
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

/// Every L08 page is already wrapped in `L08SwipeBack` (Chrome.swift), which owns the interactive edge swipe.
/// A second edge gesture here recognised alongside it, so one swipe popped two pages. Kept as a no-op so existing
/// `.l08EdgeBack()` call sites still compile; forms use `.l08FmLeave` to drop their toast when they are left.
struct L08EdgeBack: ViewModifier {
    func body(content: Content) -> some View {
        content
    }
}

/// Fires `onLeave` the moment this page is popped off the stack (before the pop animation ends) and clears
/// the session toast and any pending undo offer, so a form's toast can never fire or linger after the person
/// has left it, and an undo can never write into a form that is gone.
struct L08FmLeaveGuard: ViewModifier {
    @EnvironmentObject private var session: L08Session
    let onLeave: () -> Void
    @State private var depth: Int?

    func body(content: Content) -> some View {
        content
            .onAppear {
                if depth == nil { depth = session.path.count }
            }
            .onChange(of: session.path.count) { _, count in
                guard let depth, count < depth else { return }
                session.toast = nil
                session.undo = nil
                onLeave()
            }
            .onDisappear {
                session.toast = nil
                session.undo = nil
                onLeave()
            }
    }
}

extension L08Session {
    /// Outcome toast that hides itself after the prototype's 1.6 s.
    @MainActor func l08FmSay(_ copy: CheinCopy) {
        toast = copy
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1600))
            guard let self, self.toast == copy else { return }
            self.toast = nil
        }
    }
}

/// `.clubs-a-rise`: content fades in while rising 14 pt on the push spring; `order` staggers rows.
struct L08FmRise: ViewModifier {
    var order: Int = 0
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .onAppear {
                withAnimation(CheinMotion.push.delay(Double(min(order, 8)) * 0.04)) { shown = true }
            }
    }
}

extension View {
    func l08FmRise(_ order: Int = 0) -> some View { modifier(L08FmRise(order: order)) }
    func l08FmLeave(_ onLeave: @escaping () -> Void) -> some View { modifier(L08FmLeaveGuard(onLeave: onLeave)) }

    @ViewBuilder func l08FmNumeric(_ numeric: Bool) -> some View {
        #if os(iOS)
        if numeric {
            self.keyboardType(.numberPad)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// `.sk` skeleton blocks (`ui.skeleton('cards')`: three 180 pt blocks, 12 pt apart, 12 pt corners) that breathe.
struct L08FmSkeleton: View {
    @Environment(\.cheinLang) private var lang
    var rows: Int = 3
    var height: CGFloat = 180
    @State private var dim = false

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(CheinColor.textPrimary.opacity(0.07))
                    .frame(height: height)
            }
        }
        .opacity(dim ? 0.55 : 1)
        .padding(.horizontal, CheinSpace.side)
        .onAppear {
            withAnimation(CheinMotion.sheet.speed(0.35).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

/// `ui.skeleton('detail')`: a 260 pt full-bleed block, then a 70 % / 50 % title pair and two 120 pt cards.
struct L08FmDetailSkeleton: View {
    @Environment(\.cheinLang) private var lang
    @State private var dim = false

    var body: some View {
        let fill: Color = CheinColor.textPrimary.opacity(0.07)
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            Rectangle().fill(fill).frame(height: 260)
                .padding(.bottom, CheinRadius.xs / 2)
            GeometryReader { geo in
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(fill)
                        .frame(width: geo.size.width * 0.7, height: 28)
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(fill)
                        .frame(width: geo.size.width * 0.5, height: 16)
                }
            }
            .frame(height: 28 + 16 + CheinRadius.s)
            .padding(.horizontal, CheinSpace.side)
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(fill)
                    .frame(height: 120)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            withAnimation(CheinMotion.sheet.speed(0.35).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

/// The prototype's `.state-box`: a centered card with a hairline border and 22 pt corners, a 56 pt round glyph
/// (or a spinner), a 20 pt bold title, a 15 pt secondary line and auto-width 44 pt pills (white primary,
/// grey secondary). The primary pill can go busy in place (`data-busy`), the way 重新检查 / 重新读取 do.
struct L08FmStateBox: View {
    @Environment(\.cheinLang) private var lang
    var symbol: String = ""
    var spinner: Bool = false
    var tint: Color?
    let title: CheinCopy
    var detail: CheinCopy?
    var primary: CheinCopy?
    var primaryBusy: Bool = false
    var onPrimary: (() -> Void)?
    var secondary: CheinCopy?
    var onSecondary: (() -> Void)?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 14) {
            glyph
            L08Text(copy: title, style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                L08Text(copy: detail, style: .subhead, color: CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if primary != nil || secondary != nil {
                VStack(spacing: CheinRadius.s) {
                    if let primary {
                        pill(primary, primary: true, busy: primaryBusy) {
                            taps += 1
                            onPrimary?()
                        }
                    }
                    if let secondary {
                        pill(secondary, primary: false, busy: false) { onSecondary?() }
                    }
                }
                .padding(.top, CheinRadius.s - 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 22)
        .overlay(
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 28)
        .cheinHaptic(.light, trigger: taps)
    }

    @ViewBuilder private var glyph: some View {
        if spinner {
            ProgressView()
                .tint(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        } else {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(tint ?? CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background((tint ?? CheinColor.secondaryFill).opacity(tint == nil ? 1 : 0.16), in: Circle())
                .accessibilityHidden(true)
        }
    }

    private func pill(_ title: CheinCopy, primary: Bool, busy: Bool, action: @escaping () -> Void) -> some View {
        Button {
            guard !busy else { return }
            action()
        } label: {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, 22)
            .frame(minHeight: CheinHit.minimum)
            .background(primary ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
            .overlay(
                Capsule().strokeBorder(CheinColor.textPrimary.opacity(primary ? 0 : 0.14), lineWidth: 0.5)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .animation(CheinMotion.pop, value: busy)
    }
}

/// `A.inlineErr`: a red-tinted 12 pt card with the warn glyph, a bold red title, a secondary line and a grey pill
/// for the recovery action (never a blue text link).
struct L08FmInlineErr: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var onAction: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L08Text(copy: title, style: .footnote, weight: .bold, color: CheinColor.destructive)
                if let detail {
                    L08Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action, let onAction {
                Button(action: onAction) {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: 30)
                        .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08ClubFormsPressStyle())
                .padding(.vertical, -7)
            }
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, 14)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isStaticText)
    }
}

/// `.group-title` after the prototype's final pass: 15 pt semibold secondary, 20 pt inset, 30 pt above, 12 pt below.
struct L08FmGroupTitle: View {
    let copy: CheinCopy
    var body: some View {
        L08Text(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, 20)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The prototype's photos for cover, logo, credential thumbnails and picker tiles, picked by pool index
/// (`forms.js`: fe-night, city-camera, shanghai-slice, treasure-hunter, flavor-tour; the 拍摄 tile uses home-bg).
struct L08FmArt: View {
    var index: Int
    var symbolScale: CheinTextStyle = .title2
    var pool: [String] = L08FmArt.pickerPool

    static let pickerPool: [String] = L08Pic.pool + ["home-bg.jpg"]
    /// `cert-add` pool in `forms.js`.
    static let certPool: [String] = ["fe-night.jpg", "city-camera.jpg", "treasure-hunter.jpg", "flavor-tour.jpg"]

    static func index(of name: String) -> Int {
        if let found = L08ClubCopy.pictures.firstIndex(where: { $0.zh == name || $0.en == name }) { return found }
        if let found = pickerPool.firstIndex(of: name) { return found }
        return pickerPool.count - 1
    }

    var body: some View {
        let path: String = pool.isEmpty ? "" : pool[abs(index) % pool.count]
        return L08Photo(path: path)
            .accessibilityHidden(true)
    }
}

/// Full-bleed intro hero (`.clubs-a-introhero`: club_apply_hero.jpg, center/cover) that darkens into black.
struct L08FmHero: View {
    var body: some View {
        let ink: Color = CheinColor.primaryText
        return ZStack {
            L08Photo(path: "club_apply_hero.jpg")
            LinearGradient(
                stops: [
                    .init(color: ink.opacity(0.1), location: 0),
                    .init(color: ink.opacity(0.2), location: 0.4),
                    .init(color: ink, location: 0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Activity-direction chip (`.clubs-a-chips button`): line icon + label, white when on, shakes when over the limit.
struct L08FmDirChip: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let on: Bool
    var shakes: Int = 0
    let action: () -> Void
    @State private var taps = 0
    @State private var kick: CGFloat = 0

    static func symbol(_ zh: String) -> String {
        switch zh {
        case "轻社交": return "cup.and.saucer"
        case "深度社交": return "waveform"
        case "RPG体验": return "gamecontroller"
        case "城市定向": return "figure.walk"
        case "解谜路线": return "dice"
        case "沉浸式剧情": return "theatermasks"
        case "运动路线": return "figure.run"
        case "艺术体验": return "paintpalette"
        case "美食体验": return "fork.knife"
        case "主题聚会": return "music.note"
        default: return "tag"
        }
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: L08FmDirChip.symbol(title.zh))
                    .font(.chein(.subhead, weight: .medium))
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.06), in: Capsule())
            .overlay(
                Capsule().strokeBorder(CheinColor.textPrimary.opacity(on ? 0 : 0.16), lineWidth: 0.5)
            )
            .padding(.vertical, 2)
            .contentShape(Capsule())
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .offset(x: kick)
        .animation(CheinMotion.pop, value: on)
        .cheinHaptic(.selection, trigger: taps)
        .onChange(of: shakes) { _, _ in shake() }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// `.clubs-a-chips button.shake`: a short left-right jolt when the chip can't be added.
    private func shake() {
        Task { @MainActor in
            for step: CGFloat in [-4, 4, 0] {
                withAnimation(CheinMotion.press) { kick = step }
                try? await Task.sleep(for: .milliseconds(88))
            }
        }
    }
}

/// `.field` of the prototype forms: label (+ red asterisk), field with a red outline on error, counter, inline error.
struct L08FmLabeled: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    let label: CheinCopy
    @Binding var text: String
    let placeholder: CheinCopy
    var required: Bool = false
    var error: CheinCopy?
    var limit: Int = 30
    var numeric: Bool = false
    var area: Bool = false
    var insetLabel = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 2) {
                    L08Text(copy: label, style: insetLabel && !typeSize.isAccessibilitySize ? .caption : .footnote, weight: .medium, color: insetLabel ? CheinColor.textPrimary.opacity(0.67) : CheinColor.textTertiary)
                    if required {
                        L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, weight: .medium, color: CheinColor.destructive)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, insetLabel ? 18 : 4)
                .padding(.bottom, insetLabel ? 0 : CheinRadius.xs)
                Group {
                    if area {
                        L08Area(title: placeholder.text(lang), text: $text, limit: limit, error: error != nil, embedded: insetLabel)
                    } else {
                        L08Field(title: placeholder.text(lang), text: $text, limit: limit, error: error != nil, embedded: insetLabel)
                            .l08FmNumeric(numeric)
                    }
                }
                .accessibilityLabel(Text(required ? label.text(lang) + (lang == .en ? ", required" : "，必填") : label.text(lang)))
            }
            .padding(.top, insetLabel ? 10 : 0)
            .padding(.bottom, insetLabel && area ? 8 : 0)
            .background {
                if insetLabel {
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(error == nil ? CheinColor.surface : CheinColor.destructive.opacity(0.2))
                }
            }
            if area {
                Text("\(text.count)/\(limit)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(error == nil ? CheinColor.textTertiary : CheinColor.destructive)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 6)
                    .padding(.top, CheinRadius.xs)
                    .accessibilityLabel(Text(CheinCopy(zh: "已输入 \(text.count) 字，最多 \(limit) 字", en: "\(text.count) of \(limit) characters").text(lang)))
            }
            if let error {
                L08FieldError(copy: error)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(CheinMotion.pop, value: error)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// Sticky bottom bar (`.clubs-a-bottom`): the primary pill over a fade into the ground.
struct L08FmBottomBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.s)
        .background(
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground, location: 0.35)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// Horizontal picker of the prototype's photo tiles (`.hscroll`, 12 pt gaps, 90 pt tall, 12 pt corners) used by
/// the cover / logo / avatar sheets. Hands back the picked picture's own path (`fe-night.jpg` …).
struct L08FmPhotoStrip: View {
    @Environment(\.cheinLang) private var lang
    var tileWidth: CGFloat = 150
    var selected: String = ""
    let onPick: (String) -> Void
    @State private var picks = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s) {
                ForEach(Array(L08Pic.pool.enumerated()), id: \.offset) { index, path in
                    Button {
                        picks += 1
                        onPick(path)
                    } label: {
                        L08Photo(path: path)
                            .frame(width: tileWidth, height: 90)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .overlay(
                                CheinRadius.continuous(CheinRadius.s)
                                    .strokeBorder(CheinColor.primaryFill.opacity(selected == path ? 1 : 0), lineWidth: 2)
                            )
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(L08FmPhotoStrip.label(index).text(lang)))
                    .accessibilityAddTraits(selected == path ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
        }
        .scrollTargetBehavior(.viewAligned)
        .cheinHaptic(.selection, trigger: picks)
    }

    static func label(_ index: Int) -> CheinCopy {
        let all = L08ClubCopy.pictures
        return all.isEmpty ? CheinCopy(zh: "", en: "") : all[abs(index) % all.count]
    }
}

extension View {
    func l08EdgeBack() -> some View { modifier(L08EdgeBack()) }

    func l08Pop(_ dialog: Binding<L08Dialog?>, onConfirmStart: (() -> Void)? = nil) -> some View {
        overlay {
            if let value = dialog.wrappedValue {
                L08PopCard(dialog: value, onConfirmStart: onConfirmStart) { dialog.wrappedValue = nil }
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
    @State private var formHeight: CGFloat?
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
    @State private var certArt: [UUID: Int] = [:]
    @State private var certAdds = 0
    @State private var submitting: Bool
    @State private var submitError: CheinCopy?
    @State private var failOnce: Bool
    @State private var nameError: CheinCopy?
    @State private var phoneError: CheinCopy?
    @State private var expError: CheinCopy?
    @State private var recovered = false
    @State private var checking = false
    @State private var token = UUID()
    @State private var seededSubmit = false
    @State private var localized = false
    @State private var successTicks = 0
    @State private var failTicks = 0
    /// Live mode only: the page state the host status decided (overrides the prototype `state`).
    @State private var live: String?
    @State private var liveStarted = false
    @State private var allowance: Int?
    /// Live: the last submit's result is unconfirmed (`.unknown`), so the inline error offers 重新检查, never a resend.
    @State private var submitUnknown = false

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }
    private var shown: String { live ?? state }

    init(state: String) {
        self.state = state
        let filled = ["step2", "step3", "step4", "failed", "submitting", "success"].contains(state)
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "failed": 4, "submitting": 4][state] ?? 1
        let blocked = ["loading", "error", "signed-out", "merchant", "status-unconfirmed", "merchant-inactive"].contains(state)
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
            if !recovered && shown == "loading" {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    header(showsStep: false)
                    L08FmSkeleton(rows: 3)
                }
            } else if !recovered && shown == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    header(showsStep: false)
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "主理人资格未确认", en: "Club manager qualification unconfirmed"),
                        detail: CheinCopy(zh: "暂时无法确认当前账号的主理人资格，请重试", en: "Couldn't confirm this account can lead a club. Try again."),
                        primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                        primaryBusy: checking,
                        onPrimary: recheck
                    )
                }
            } else if shown == "signed-out" {
                VStack(alignment: .leading, spacing: 0) {
                    header(showsStep: false)
                    L08FmStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后申请成为主理人", en: "Log in to apply to be a club manager"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                }
            } else if shown == "merchant" {
                VStack(alignment: .leading, spacing: 0) {
                    header(showsStep: false)
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                        detail: CheinCopy(zh: "一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营", en: "One account can't be both a merchant and a club manager. Switch to the merchant side to continue."),
                        primary: CheinCopy(zh: "切换到商家端", en: "Switch to merchant view"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("merchant-intro")) },
                        secondary: L08Strings.back,
                        onSecondary: { session.leaveForm() }
                    )
                }
            } else if !recovered && shown == "status-unconfirmed" {
                VStack(alignment: .leading, spacing: 0) {
                    header(showsStep: false)
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "主理人状态未确认", en: "Leader status isn't confirmed"),
                        primary: CheinCopy(zh: "重新确认", en: "Reconfirm"),
                        onPrimary: {
                            withAnimation(CheinMotion.push) {
                                recovered = true
                                mode = "done"
                            }
                        }
                    )
                }
            } else if shown == "merchant-inactive" {
                VStack(alignment: .leading, spacing: 0) {
                    header(showsStep: false)
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                        detail: CheinCopy(zh: "这个账号有商家入驻记录，一个账号不能同时是商家和俱乐部主理人", en: "This account has a merchant record. One account can't be both a merchant and a club leader."),
                        primary: CheinCopy(zh: "查看商家入驻", en: "View merchant application"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("merchant-intro")) },
                        secondary: L08Strings.back,
                        onSecondary: { session.leaveForm() }
                    )
                }
            } else if mode == "intro" {
                intro
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if mode == "form" { CheinAmbientGround() } else { CheinColor.ground }
        }
        .onAppear {
            localize()
            if state == "submitting", !seededSubmit, data == nil {
                seededSubmit = true
                finishSubmit()
            }
        }
        .task {
            guard data != nil, !liveStarted else { return }
            liveStarted = true
            await loadStatus(first: true)
        }
        .l08FmLeave {
            token = UUID()
            submitting = false
            checking = false
        }
        .animation(CheinMotion.push, value: mode)
        .cheinHaptic(.success, trigger: successTicks)
        .cheinHaptic(.error, trigger: failTicks)
    }

    // MARK: chrome

    private func header(showsStep: Bool, overImage: Bool = false) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            if overImage || showsStep {
                CheinBackButton { goBack() }
                    .background(.ultraThinMaterial, in: Circle())
            } else {
                CheinBackButton { goBack() }
            }
            Spacer(minLength: CheinSpace.side)
            if showsStep {
                Text("\(step) / 4")
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
                    .padding(.trailing, 6)
                    .animation(CheinMotion.push, value: step)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, showsStep ? CheinSpace.side : CheinRadius.xs)
        .frame(minHeight: CheinHit.minimum)
    }

    private var intro: some View {
        ZStack(alignment: .bottomLeading) {
            L08FmHero()
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
                L08Text(copy: CheinCopy(zh: "把你带的人，\n变成你的俱乐部", en: "Turn your crew\ninto a club"), style: .largeTitle, weight: .heavy)
                    .l08FmRise()
                L08ReadyButton(title: CheinCopy(zh: "成为主理人", en: "Become a club host")) {
                    step = 1
                    withAnimation(CheinMotion.push) { mode = "form" }
                }
                .l08FmRise(2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
        }
        .overlay(alignment: .topLeading) {
            header(showsStep: false, overImage: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "主理人申请封面", en: "Host application cover").text(lang)))
    }

    private var wizard: some View {
        VStack(spacing: 0) {
            header(showsStep: mode == "form")
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: mode == "done" ? 0 : CheinSpace.side) {
                        Color.clear.frame(height: 0).id("l08fm-apply-top")
                        if mode == "done" {
                            done
                        } else {
                            progress
                            L08Text(copy: titles[step - 1], style: .largeTitle, weight: .bold)
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.bottom, 2)
                                .l08FmRise()
                                .id("title-\(step)")
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                stepBody
                            }
                            .frame(minHeight: 420, alignment: .topLeading)
                            .id("body-\(step)")
                            if let submitError {
                                L08FmInlineErr(
                                    title: CheinCopy(zh: "提交没有完成", en: "Submission didn't go through"),
                                    detail: submitError,
                                    action: submitUnknown ? CheinCopy(zh: "重新检查", en: "Recheck") : L08Strings.retry
                                ) {
                                    if submitUnknown {
                                        // The result is unconfirmed: re-read the host status instead of sending again.
                                        Task { @MainActor in
                                            await loadStatus(first: false)
                                            if mode == "done" {
                                                submitUnknown = false
                                                self.submitError = nil
                                            } else if live == "normal" {
                                                // Still not a host: the application did not land, so 重试 is safe again.
                                                submitUnknown = false
                                            }
                                        }
                                    } else {
                                        advance()
                                    }
                                }
                                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                                    .l08FmRise()
                            }
                        }
                    }
                    .padding(.bottom, mode == "done" ? 320 + CheinRadius.s : 0)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { formHeight = $0 }
                }
                .frame(maxHeight: formHeight)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: step) { _, _ in
                    withAnimation(CheinMotion.push) { proxy.scrollTo("l08fm-apply-top", anchor: .top) }
                }
                .onChange(of: mode) { _, _ in
                    proxy.scrollTo("l08fm-apply-top", anchor: .top)
                }
            }
            if mode == "form" {
                L08FmBottomBar {
                    L08ReadyButton(
                        title: step == 4
                            ? (submitting
                                ? CheinCopy(zh: "提交中…", en: "Submitting…")
                                : CheinCopy(zh: "成为俱乐部主理人", en: "Become a club host"))
                            : CheinCopy(zh: "下一步", en: "Next"),
                        ready: canNext && !submitting,
                        busy: submitting,
                        busyKeepsTitle: step == 4 && submitting
                    ) { advance() }
                }
            } else if mode == "done" {
                L08FmBottomBar {
                    L08ReadyButton(title: CheinCopy(zh: "创建我的俱乐部", en: "Create my club")) {
                        session.leaveForm(to: CheinLink.to("club-create"), state: "step1")
                    }
                }
            }
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "成为主理人", en: "Become a club host"), style: .largeTitle, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                    L08Text(copy: CheinCopy(zh: "已生效", en: "In effect"), style: .footnote, weight: .semibold, color: CheinColor.success)
                }
                .foregroundStyle(CheinColor.success)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.titleToContent)
                .background(CheinColor.success.opacity(0.16), in: Capsule())
                if data == nil || !leaderName.isEmpty {
                    kv(CheinCopy(zh: "主理人", en: "Host"), CheinCopy(zh: leaderName.isEmpty ? "阿柚" : leaderName, en: leaderName.isEmpty ? "A-You" : leaderName))
                }
                kv(CheinCopy(zh: "可建俱乐部", en: "Can create clubs"), CheinCopy(zh: "最多 \(allowance ?? 2) 个", en: "Up to \(allowance ?? 2)"))
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise()
        }
    }

    private func kv(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L08Text(copy: title, style: .subhead, color: CheinColor.textTertiary)
            Spacer(minLength: CheinSpace.side)
            L08Text(copy: value, style: .subhead, weight: .bold)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(1...4, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.14))
                    .frame(height: 4)
            }
        }
        .animation(CheinMotion.push, value: step)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, -4)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共4步", en: "Step \(step) of 4").text(lang)))
    }

    // MARK: steps

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            L08FmLabeled(label: CheinCopy(zh: "实名/昵称", en: "Real name/nickname"), text: $leaderName, placeholder: CheinCopy(zh: "你的称呼", en: "Your name"), required: true, error: nameError, insetLabel: true)
                .onChange(of: leaderName) { _, _ in nameError = nil }
                .l08FmRise(1)
            L08FmLabeled(label: CheinCopy(zh: "联系方式", en: "Contact info"), text: $phone, placeholder: CheinCopy(zh: "手机号或微信号", en: "Phone or WeChat ID"), required: true, error: phoneError, insetLabel: true)
                .onChange(of: phone) { _, _ in phoneError = nil }
                .l08FmRise(2)
            L08FmLabeled(label: CheinCopy(zh: "身份说明（选填）", en: "Identity note (optional)"), text: $identity, placeholder: CheinCopy(zh: "如 高校社团负责人 / 户外领队", en: "e.g. University club lead / Outdoor guide"), insetLabel: true)
                .l08FmRise(3)
            L08FmLabeled(label: CheinCopy(zh: "联合创始人（选填）", en: "Co-founder (optional)"), text: $coFounders, placeholder: CheinCopy(zh: "多人用逗号分隔", en: "Separate multiple with commas"), insetLabel: true)
                .l08FmRise(4)
            L08Text(copy: CheinCopy(zh: "联系方式不对外展示", en: "Contact info isn’t shown publicly"), style: .footnote, color: CheinColor.textTertiary)
                .padding(.horizontal, 32)
                .padding(.top, -CheinRadius.xs)
                .l08FmRise(5)
        } else if step == 2 {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(L08ClubCopy.experiences.enumerated()), id: \.offset) { index, item in
                    L08Choice(title: item, on: experience == item.zh) {
                        experience = item.zh
                        expError = nil
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .l08FmRise(index + 1)
                }
            }
            if let expError {
                L08FieldError(copy: expError)
                    .padding(.horizontal, CheinSpace.side)
                    .transition(.opacity)
            }
            L08FmLabeled(label: CheinCopy(zh: "最大带队人数（选填）", en: "Max team leader count (optional)"), text: $maxSize, placeholder: CheinCopy(zh: "如 50", en: "e.g. 50"), limit: 5, numeric: true, insetLabel: true)
                .padding(.top, 6)
                .l08FmRise(5)
            L08FmLabeled(label: CheinCopy(zh: "平均参与人数（选填）", en: "Average participants (optional)"), text: $avgSize, placeholder: CheinCopy(zh: "如 20", en: "e.g. 20"), limit: 5, numeric: true, insetLabel: true)
                .padding(.bottom, CheinSpace.titleToContent)
                .l08FmRise(6)
        } else if step == 3 {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(L08ClubCopy.capabilities.enumerated()), id: \.offset) { index, item in
                    L08Choice(title: item.1, on: caps.contains(item.0), checkbox: true) {
                        if caps.contains(item.0) { caps.remove(item.0) } else { caps.insert(item.0) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .l08FmRise(index + 1)
                }
            }
            Text(CheinCopy(zh: "已选 \(caps.count) 项", en: "Selected \(caps.count)").text(lang))
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: caps.count)
                .padding(.horizontal, 20)
                .padding(.top, -4)
        } else {
            certToggle
                .l08FmRise(1)
            if data == nil {
                certGrid
            }
        }
    }

    /// Credential photos. Live mode hides it: the native page has no photo picker / OSS upload yet,
    /// so the application is sent with `certImages` empty (as the old screen does with no photos).
    @ViewBuilder private var certGrid: some View {
        Group {
            L08Text(copy: CheinCopy(zh: "资质 / 案例图", en: "Credentials / case photos"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.bottom, -CheinRadius.xs)
                .l08FmRise(2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                ForEach(Array(certs.enumerated()), id: \.element.id) { index, cert in
                    certCell(cert, index: index)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                if certs.count < 9 {
                    Button(action: addCert) {
                        CheinColor.surface
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.chein(.title2, weight: .medium))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "添加资质图", en: "Add credential image").text(lang)))
                }
            }
            .animation(CheinMotion.pop, value: certs)
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise(3)
            .cheinHaptic(.light, trigger: certAdds)
        }
    }

    private var certToggle: some View {
        Toggle(isOn: $hasCert) {
            L08Text(copy: CheinCopy(zh: "持导游 / 旅游资质", en: "Licensed guide / tourism qualification"), style: .body, weight: .semibold)
        }
        .tint(CheinColor.success)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 56)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.primaryFill.opacity(hasCert ? 1 : 0), lineWidth: 1.5)
        )
        .animation(CheinMotion.pop, value: hasCert)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: hasCert)
    }

    private func certCell(_ cert: L08Cert, index: Int) -> some View {
        L08FmArt(index: certArt[cert.id] ?? 0, pool: L08FmArt.certPool)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if cert.uploading {
                    ZStack {
                        CheinColor.settingsGround.opacity(0.5)
                        ProgressView().tint(CheinColor.textPrimary)
                    }
                    .transition(.opacity)
                }
            }
            .overlay {
                if cert.failed {
                    Button {
                        retry(cert)
                    } label: {
                        ZStack {
                            CheinColor.destructive.opacity(0.45)
                            L08Text(copy: CheinCopy(zh: "上传失败 · 重试", en: "Upload failed · Retry"), style: .caption, weight: .semibold)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 4)
                        }
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .transition(.opacity)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay(alignment: .topTrailing) {
                Button {
                    deleteCert(cert)
                } label: {
                    Image(systemName: "xmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 22, height: 22)
                        .background(CheinColor.ground.opacity(0.6), in: Circle())
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08ClubFormsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "删除", en: "Delete").text(lang)))
            }
            .animation(CheinMotion.pop, value: cert)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "资质图 \(index + 1)", en: "Credential image \(index + 1)").text(lang)))
    }

    // MARK: actions

    private func say(_ copy: CheinCopy) { session.l08FmSay(copy) }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if leaderName == "阿柚" { leaderName = "A-You" }
        if identity == "户外领队" { identity = "Outdoor guide" }
    }

    /// `data-busy` 重新检查: the pill spins for 0.9 s, then the page re-renders in its normal (intro) state.
    private func recheck() {
        guard !checking else { return }
        checking = true
        if data != nil {
            Task { @MainActor in
                await loadStatus(first: false)
                checking = false
            }
            return
        }
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            successTicks += 1
            withAnimation(CheinMotion.push) {
                recovered = true
                checking = false
                mode = "intro"
            }
        }
    }

    private func goBack() {
        // Cancel a pending submit; uploads keep running when moving between steps.
        if submitting { token = UUID() }
        submitting = false
        if mode == "form" && step > 1 {
            withAnimation(CheinMotion.push) {
                step -= 1
                nameError = nil
                phoneError = nil
                expError = nil
                submitError = nil
            }
            return
        }
        if mode == "form" {
            withAnimation(CheinMotion.push) {
                mode = "intro"
                nameError = nil
                phoneError = nil
                expError = nil
                submitError = nil
            }
            return
        }
        session.leaveForm()
    }

    private func advance() {
        guard !submitting else { return }
        if !canNext {
            withAnimation(CheinMotion.pop) {
                if step == 1 {
                    nameError = leaderName.trimmingCharacters(in: .whitespaces).isEmpty ? CheinCopy(zh: "请填写称呼", en: "Enter a form of address") : nil
                    phoneError = phone.trimmingCharacters(in: .whitespaces).isEmpty ? CheinCopy(zh: "请填写联系方式", en: "Enter contact info") : nil
                }
                if step == 2 { expError = CheinCopy(zh: "请选择你带过多少场", en: "Choose how many sessions you've led") }
            }
            return
        }
        nameError = nil
        phoneError = nil
        expError = nil
        if leaderName.trimmingCharacters(in: .whitespaces) == "商家" {
            say(CheinCopy(zh: "商家账号不能申请主理人", en: "A merchant account can't apply to lead a club"))
            return
        }
        if step < 4 {
            withAnimation(CheinMotion.push) {
                step += 1
                submitError = nil
            }
            return
        }
        if certs.contains(where: \.uploading) {
            say(CheinCopy(zh: "图片还在上传", en: "Image is still uploading"))
            return
        }
        submitting = true
        withAnimation(CheinMotion.pop) { submitError = nil }
        finishSubmit()
    }

    private func finishSubmit() {
        let ticket = token
        if let data {
            let application = L08HostApplication(
                leaderName: leaderName.trimmingCharacters(in: .whitespacesAndNewlines),
                phone: phone.trimmingCharacters(in: .whitespacesAndNewlines),
                identity: identity.trimmingCharacters(in: .whitespacesAndNewlines),
                coFounders: coFounders.trimmingCharacters(in: .whitespacesAndNewlines),
                experience: experience,
                maxEventSize: maxSize.trimmingCharacters(in: .whitespacesAndNewlines),
                avgEventSize: avgSize.trimmingCharacters(in: .whitespacesAndNewlines),
                capabilities: L08ClubCopy.capabilities.map { $0.0 }.filter { caps.contains($0) },
                hasGuideCert: hasCert
            )
            Task { @MainActor in
                let result = await data.applyHost(application)
                guard ticket == token else { return }
                submitting = false
                applyResult(result)
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard ticket == token else { return }
            submitting = false
            if failOnce {
                failOnce = false
                failTicks += 1
                withAnimation(CheinMotion.pop) {
                    submitError = CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network error. Check your connection and try again")
                }
                return
            }
            successTicks += 1
            withAnimation(CheinMotion.push) { mode = "done" }
            say(CheinCopy(zh: "已成为俱乐部主理人", en: "Became a club manager"))
        }
    }

    // MARK: live data

    /// Reads the host status (`api/publisher/identity/status`) and picks the page state the prototype defines for it.
    private func loadStatus(first: Bool) async {
        guard let data else { return }
        guard data.isSignedIn else {
            live = "signed-out"
            return
        }
        if first { live = "loading" }
        let result = await data.hostStatus()
        switch result {
        case .loaded(let status):
            allowance = status.allowance
            switch status.role {
            case .player:
                withAnimation(CheinMotion.push) {
                    live = "normal"
                    if mode != "form" { mode = "intro" }
                }
            case .host:
                withAnimation(CheinMotion.push) {
                    live = "normal"
                    mode = "done"
                }
            case .merchant:
                live = "merchant"
            case .signedOut:
                live = "signed-out"
            }
            if !first { successTicks += 1 }
        case .loading:
            break
        case .empty, .failed:
            if !first { failTicks += 1 }
            live = "error"
        }
    }

    private func applyResult(_ result: L08HostApplyResult) {
        submitUnknown = false
        switch result {
        case .accepted(let granted):
            if let granted { allowance = granted }
            successTicks += 1
            withAnimation(CheinMotion.push) { mode = "done" }
            say(CheinCopy(zh: "已成为俱乐部主理人", en: "Became a club manager"))
        case .signedOut:
            failTicks += 1
            live = "signed-out"
        case .rejected(let message), .notSent(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) {
                submitError = message.map { CheinCopy(zh: $0, en: $0) }
                    ?? CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network error. Check your connection and try again")
            }
        case .unknown(let message):
            failTicks += 1
            submitUnknown = true
            withAnimation(CheinMotion.pop) {
                submitError = message.map { CheinCopy(zh: $0, en: $0) }
                    ?? CheinCopy(zh: "提交结果还没确认，请稍后回到这里查看", en: "We couldn't confirm the result yet. Check back here in a moment")
            }
        }
    }

    private func addCert() {
        guard certs.count < 9 else { return }
        // The prototype's third photo fails once; live mode never fakes an upload failure.
        let willFail = data == nil && certs.count == 2
        let cert = L08Cert(uploading: true, failed: false)
        certArt[cert.id] = certs.count % 4
        certAdds += 1
        withAnimation(CheinMotion.pop) { certs.append(cert) }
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

    /// Removing a credential photo is destructive, so it offers the 4 s undo.
    private func deleteCert(_ cert: L08Cert) {
        guard let index = certs.firstIndex(where: { $0.id == cert.id }) else { return }
        let removed = certs[index]
        withAnimation(CheinMotion.pop) { _ = certs.remove(at: index) }
        session.offerUndo(CheinCopy(zh: "已删除资质图", en: "Credential image deleted")) {
            withAnimation(CheinMotion.pop) {
                certs.insert(removed, at: min(index, certs.count))
            }
        }
    }
}

struct ClubCreatePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    @State private var formHeight: CGFloat?
    @Environment(\.dynamicTypeSize) private var typeSize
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
    @State private var checking = false
    @State private var token = UUID()
    @State private var localized = false
    @State private var shakes: [String: Int] = [:]
    @State private var limitTicks = 0
    @State private var cityTicks = 0
    @State private var successTicks = 0
    @State private var failTicks = 0
    @FocusState private var nameFocused: Bool
    /// Live mode only: the page state the create eligibility decided (overrides the prototype `state`).
    @State private var live: String?
    @State private var liveStarted = false
    @State private var createdClubID: String?
    /// Live: the last create is unconfirmed (`.unknown`); the inline error opens 我的俱乐部 instead of 重试.
    @State private var createUnknown = false

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }
    private var shown: String { live ?? state }

    init(state: String) {
        self.state = state
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "name-taken": 4, "submit-failed": 4][state] ?? 1
        let past1 = step > 1
        let past2 = step > 2 || state == "name-taken"
        let blocked = ["loading", "error", "signed-out", "no-permission", "limit", "redirecting"].contains(state)
        _mode = State(initialValue: state == "success" || state == "review" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _clubType = State(initialValue: past1 ? "兴趣社群" : "")
        _prefs = State(initialValue: past1 ? ["城市定向", "解谜路线"] : [])
        _name = State(initialValue: state == "name-taken" ? "外滩夜行俱乐部" : (past2 || state == "success" || state == "review" ? "北外滩夜走团" : ""))
        _about = State(initialValue: past2 ? "周末夜里一起走一条新路线" : "")
        _city = State(initialValue: state == "name-taken" || state == "success" || state == "review" || state == "submit-failed" ? "上海" : "")
        _keywords = State(initialValue: "")
        _style = State(initialValue: "")
        _cover = State(initialValue: past2 ? "fe-night.jpg" : "")
        _logo = State(initialValue: past2 ? "city-camera.jpg" : "")
        _submitError = State(initialValue: state == "submit-failed"
            ? CheinCopy(zh: "创建没有完成，请稍后重试", en: "The club wasn't created. Try again shortly.")
            : nil)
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
            if !recovered && shown == "loading" {
                blocked(L08FmStateBox(spinner: true, title: CheinCopy(zh: "正在确认创建资格", en: "Confirming creation eligibility")))
            } else if !recovered && shown == "error" {
                blocked(
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "创建资格未确认", en: "Creation eligibility not confirmed"),
                        detail: CheinCopy(zh: "暂时无法确认主理人资格，请重新检查", en: "Couldn't confirm you can create a club. Check again."),
                        primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                        primaryBusy: checking,
                        onPrimary: recheck,
                        secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onSecondary: { session.leaveForm() }
                    )
                )
            } else if shown == "signed-out" {
                blocked(
                    L08FmStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后创建俱乐部", en: "Log in to create a club"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                )
            } else if shown == "no-permission" {
                blocked(
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "请先成为俱乐部主理人", en: "Become a club host first"),
                        detail: CheinCopy(zh: "申请通过后即可创建与管理俱乐部", en: "Once approved, you can create and manage clubs"),
                        primary: CheinCopy(zh: "前往申请", en: "Go to apply"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("club-apply")) },
                        secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onSecondary: { session.leaveForm() }
                    )
                )
            } else if shown == "limit" {
                blocked(
                    L08FmStateBox(
                        symbol: "tray",
                        title: CheinCopy(zh: "已达创建上限", en: "Creation limit reached"),
                        detail: CheinCopy(zh: "每位主理人最多创建 2 个俱乐部", en: "Each club manager can create up to 2 clubs"),
                        primary: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("club-detail"), state: "owner") },
                        secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onSecondary: { session.leaveForm() }
                    )
                )
            } else if !recovered && shown == "redirecting" {
                blocked(
                    L08FmStateBox(
                        spinner: true,
                        title: CheinCopy(zh: "正在前往主理人申请", en: "Opening the leader application"),
                        detail: CheinCopy(zh: "即将打开申请页", en: "The application opens next")
                    )
                )
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if mode == "form" { CheinAmbientGround() } else { CheinColor.ground }
        }
        .onAppear {
            localize()
            guard state == "redirecting", data == nil else { return }
            let ticket = token
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                guard ticket == token else { return }
                session.leaveForm(to: CheinLink.to("club-apply"))
            }
        }
        .task {
            guard data != nil, !liveStarted else { return }
            liveStarted = true
            await loadEligibility(first: true)
        }
        .l08FmLeave {
            token = UUID()
            submitting = false
            checking = false
        }
        .l08Pop($pop)
        .animation(CheinMotion.push, value: mode)
        .cheinHaptic(.warning, trigger: limitTicks)
        .cheinHaptic(.success, trigger: successTicks)
        .cheinHaptic(.error, trigger: failTicks)
        .overlay {
            L08DragSheet(presented: sheet != nil, onDismiss: { sheet = nil }) {
                imageSheet(heldSheet)
            }
        }
    }

    private func blocked(_ box: L08FmStateBox) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(showsStep: false)
            box
        }
    }

    // MARK: chrome

    private func header(showsStep: Bool, overImage: Bool = false) -> some View {
        HStack {
            if overImage || showsStep {
                CheinBackButton { goBack() }
                    .background(.ultraThinMaterial, in: Circle())
            } else {
                CheinBackButton { goBack() }
            }
            Spacer(minLength: CheinSpace.side)
            if showsStep {
                Text("\(step) / 4")
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
                    .padding(.trailing, 6)
                    .animation(CheinMotion.push, value: step)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, showsStep ? CheinSpace.side : CheinRadius.xs)
        .frame(minHeight: CheinHit.minimum)
    }

    private var wizard: some View {
        VStack(spacing: 0) {
            if mode != "intro" {
                header(showsStep: mode == "form")
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: mode == "intro" ? 0 : CheinSpace.side) {
                        Color.clear.frame(height: 0).id("l08fm-create-top")
                        if mode == "intro" {
                            intro
                        } else if mode == "done" {
                            done
                        } else {
                            progress
                            L08Text(copy: questions[step - 1], style: .title1, weight: .bold)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 2)
                                .l08FmRise()
                                .id("q-\(step)")
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                stepBody
                            }
                            .frame(minHeight: 440, alignment: .topLeading)
                            .id("s-\(step)")
                            if let error = submitError {
                                L08FmInlineErr(
                                    title: CheinCopy(zh: "创建没有完成", en: "Couldn't finish creating"),
                                    detail: error,
                                    action: nameTaken
                                        ? CheinCopy(zh: "去改名称", en: "Change name")
                                        : (createUnknown ? CheinCopy(zh: "查看我的俱乐部", en: "View my clubs") : L08Strings.retry)
                                ) {
                                    if createUnknown && !nameTaken {
                                        // Unconfirmed create: never resend blindly; the club list shows whether it exists.
                                        session.leaveForm(to: CheinLink.to("club-mine"))
                                    } else if nameTaken {
                                        withAnimation(CheinMotion.push) {
                                            step = 3
                                            submitError = nil
                                            nameTaken = false
                                        }
                                        checkName()
                                    } else {
                                        submit()
                                    }
                                }
                                .padding(.horizontal, -CheinSpace.side)
                                .l08FmRise()
                            }
                        }
                    }
                    .padding(.horizontal, mode == "intro" ? 0 : CheinSpace.side)
                    .padding(.bottom, mode == "form" ? 0 : CheinSpace.cta + CheinSpace.sectionTop)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { formHeight = $0 }
                }
                .frame(maxHeight: mode == "form" ? formHeight : nil)
                .scrollDismissesKeyboard(.interactively)
                .ignoresSafeArea(.container, edges: mode == "intro" ? Edge.Set.top : Edge.Set())
                .onChange(of: step) { _, _ in
                    withAnimation(CheinMotion.push) { proxy.scrollTo("l08fm-create-top", anchor: .top) }
                }
                .onChange(of: mode) { _, _ in
                    proxy.scrollTo("l08fm-create-top", anchor: .top)
                }
            }
            if mode == "form" {
                L08FmBottomBar {
                    L08ReadyButton(
                        title: step < 4 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "创建俱乐部", en: "Create club"),
                        ready: canNext && !submitting,
                        busy: submitting
                    ) { advance() }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if mode == "intro" {
                header(showsStep: false, overImage: true)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            L08FmHero()
                .frame(height: 470)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CheinRadius.l, bottomTrailingRadius: CheinRadius.l, topTrailingRadius: 0, style: .continuous))
                .accessibilityLabel(Text(CheinCopy(zh: "创建俱乐部封面", en: "Create club cover").text(lang)))
            VStack(alignment: .leading, spacing: 6) {
                L08Text(copy: CheinCopy(zh: "召集同好，带大家去走城市主题", en: "Gather like-minded people and lead them through city themes"), style: .body, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "建一个俱乐部", en: "Create a club"), style: .title1, weight: .heavy)
                    .padding(.bottom, CheinSpace.titleToContent - 6)
                L08ReadyButton(title: CheinCopy(zh: "开始创建", en: "Start creating")) {
                    step = 1
                    withAnimation(CheinMotion.push) { mode = "form" }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop - 2)
            .l08FmRise()
        }
    }

    /// `.state-box` 120 pt down: green check in a green-tinted circle, the outcome, name · city, and the white
    /// 进入俱乐部管理 pill that pushes club-detail (id c1, owner).
    private var done: some View {
        L08FmStateBox(
            symbol: "checkmark",
            tint: CheinColor.success,
            title: review
                ? CheinCopy(zh: "已重新提交，等待审核", en: "Resubmitted, awaiting review")
                : CheinCopy(zh: "俱乐部已创建", en: "Club created"),
            detail: CheinCopy(zh: "\(name) · \(city)", en: "\(name) · \(city)"),
            primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"),
            onPrimary: {
                if data != nil {
                    session.toast = nil
                    session.open(CheinLink.to("club-detail"), state: "owner", clubID: createdClubID)
                } else {
                    session.leaveForm(to: CheinLink.to("club-detail"), state: "owner")
                }
            }
        )
        .padding(.horizontal, -CheinSpace.side)
        .padding(.top, 120 - 28 - CheinHit.minimum)
        .l08FmRise()
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(1...4, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.14))
                    .frame(height: 4)
            }
        }
        .animation(CheinMotion.push, value: step)
        .padding(.top, -4)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共4步", en: "Step \(step) of 4").text(lang)))
    }

    // MARK: steps

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(L08ClubCopy.types.enumerated()), id: \.offset) { index, type in
                    L08Choice(title: type, on: clubType == type.zh) {
                        clubType = clubType == type.zh ? "" : type.zh
                        withAnimation(CheinMotion.pop) { typeError = nil }
                    }
                    .l08FmRise(index + 1)
                }
            }
            if let typeError {
                L08FieldError(copy: typeError).transition(.opacity)
            }
        } else if step == 2 {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(L08WrapLayout(spacing: 10))
            layout {
                ForEach(L08ClubCopy.directions, id: \.zh) { item in
                    L08FmDirChip(title: item, on: prefs.contains(item.zh), shakes: shakes[item.zh] ?? 0) { togglePref(item) }
                }
            }
            .l08FmRise(1)
            Text(CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) / 3").text(lang))
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: prefs.count)
                .padding(.horizontal, 4)
                .padding(.top, -4)
                .accessibilityLabel(Text(CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) of 3").text(lang)))
        } else if step == 3 {
            // Live mode hides the cover / logo pickers: their pictures are prototype art and the native page has no
            // reviewed media upload yet (`ClubCreatePageModel.mediaUploadVisible == false`); set them later in 编辑资料.
            if data == nil {
                HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                    imageButton(CheinCopy(zh: "封面 · 16:9 横图", en: "Cover · 16:9 landscape"), access: CheinCopy(zh: "选择俱乐部封面", en: "Choose a club cover"), value: cover, square: false) { openSheet("cover") }
                    imageButton(CheinCopy(zh: "Logo 1:1", en: "Logo 1:1"), access: CheinCopy(zh: "选择俱乐部Logo", en: "Choose a club logo"), value: logo, square: true) { openSheet("logo") }
                }
                .l08FmRise(1)
            }
            L08FmLabeled(label: CheinCopy(zh: "俱乐部名称", en: "Club name"), text: $name, placeholder: CheinCopy(zh: "给你的俱乐部起个名字", en: "Name your club"), required: true, error: nameError, insetLabel: true)
                .padding(.horizontal, -CheinSpace.side)
                .focused($nameFocused)
                .accessibilityLabel(Text(CheinCopy(zh: "俱乐部名称，必填", en: "Club name, required").text(lang)))
                .onChange(of: name) { _, _ in
                    nameError = nil
                    nameTaken = false
                }
                .onChange(of: nameFocused) { _, focused in
                    if !focused { withAnimation(CheinMotion.pop) { checkName() } }
                }
                .l08FmRise(2)
            L08FmLabeled(label: CheinCopy(zh: "一句话介绍（选填）", en: "One-line intro (optional)"), text: $about, placeholder: CheinCopy(zh: "用一句话说清你的俱乐部是做什么的", en: "Describe what your club does in one sentence"), limit: 200, area: true, insetLabel: true)
                .padding(.horizontal, -CheinSpace.side)
                .l08FmRise(3)
        } else {
            L08FmLabeled(label: CheinCopy(zh: "城市", en: "City"), text: $city, placeholder: CheinCopy(zh: "如 上海", en: "e.g. Shanghai"), required: true, error: cityError, limit: 20, insetLabel: true)
                .padding(.horizontal, -CheinSpace.side)
                .onChange(of: city) { _, _ in cityError = nil }
                .l08FmRise(1)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(L08ClubCopy.cities, id: \.zh) { item in
                        let selected = city == item.zh || city == item.en
                        Button {
                            cityTicks += 1
                            city = item.text(lang)
                            cityError = nil
                        } label: {
                            Text(item.text(lang))
                                .font(.chein(.subhead, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: 36)
                                .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(selected ? 0.75 : 0.14), lineWidth: selected ? 1.5 : 0.5))
                                .frame(minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .animation(CheinMotion.pop, value: city)
            .cheinHaptic(.selection, trigger: cityTicks)
            .l08FmRise(2)
            L08FmLabeled(label: CheinCopy(zh: "核心关键词（选填）", en: "Core keywords (optional)"), text: $keywords, placeholder: CheinCopy(zh: "逗号分隔，如 徒步，摄影", en: "Separate with commas, e.g. hiking, photography"), limit: 60, insetLabel: true)
                .padding(.horizontal, -CheinSpace.side)
                .l08FmRise(3)
            L08FmLabeled(label: CheinCopy(zh: "风格/调性（选填）", en: "Style/tone (optional)"), text: $style, placeholder: CheinCopy(zh: "如 沉浸剧情", en: "e.g. Immersive story"), insetLabel: true)
                .padding(.horizontal, -CheinSpace.side)
                .l08FmRise(4)
        }
    }

    /// `.clubs-a-imgs` button: 139 pt tall (A.px(260)), 16 pt corners, a dashed 25 % hairline and a ＋ caption until
    /// a picture is chosen, then the picture itself (aspect-fill) with the border gone.
    private func imageButton(_ title: CheinCopy, access: CheinCopy, value: String, square: Bool, action: @escaping () -> Void) -> some View {
        let side: CGFloat = 139
        return Button(action: action) {
            ZStack {
                CheinColor.surface
                if value.isEmpty {
                    VStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.chein(square ? .body : .title3, weight: .regular))
                        L08Text(copy: title, style: .caption, color: CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinRadius.xs)
                    .transition(.opacity)
                } else {
                    L08Photo(path: value)
                        .id(value)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .frame(maxWidth: square ? side : .infinity)
            .frame(width: square ? side : nil, height: side)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .overlay(
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(CheinColor.textPrimary.opacity(value.isEmpty ? 0.25 : 0), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
            .contentShape(CheinRadius.continuous(CheinRadius.m))
            .animation(CheinMotion.pop, value: value)
        }
        .buttonStyle(L08FmImgPressStyle())
        .accessibilityLabel(Text(access.text(lang)))
    }

    /// `A.openSheet` 选择封面 / 选择 Logo: a centered 17 pt title, the photo strip (cover tiles 150 wide, logo 90),
    /// and a grey 拍摄 pill with the camera glyph (it hands back home-bg.jpg, as the prototype does).
    private func imageSheet(_ kind: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L08Text(copy: kind == "cover" ? CheinCopy(zh: "选择封面", en: "Choose a cover") : CheinCopy(zh: "选择 Logo", en: "Choose Logo"), style: .body, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, 18)
            L08FmPhotoStrip(tileWidth: kind == "cover" ? 150 : 90, selected: kind == "cover" ? cover : logo) { path in
                pick(path, kind: kind)
            }
            Button {
                pick("home-bg.jpg", kind: kind)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "camera")
                        .font(.chein(.body, weight: .semibold))
                    Text(CheinCopy(zh: "拍摄", en: "Shoot").text(lang))
                        .font(.chein(.body, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
                .contentShape(Capsule())
            }
            .buttonStyle(L08ClubFormsPressStyle())
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinSpace.side)
    }

    // MARK: actions

    private func say(_ copy: CheinCopy) { session.l08FmSay(copy) }

    private func openSheet(_ kind: String) {
        heldSheet = kind
        sheet = kind
    }

    private func pick(_ value: String, kind: String) {
        withAnimation(CheinMotion.pop) {
            if kind == "cover" { cover = value } else { logo = value }
        }
        sheet = nil
    }

    private func togglePref(_ item: CheinCopy) {
        if let index = prefs.firstIndex(of: item.zh) {
            withAnimation(CheinMotion.pop) { _ = prefs.remove(at: index) }
        } else if prefs.count >= 3 {
            shakes[item.zh, default: 0] += 1
            limitTicks += 1
            say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
        } else {
            withAnimation(CheinMotion.pop) { prefs.append(item.zh) }
        }
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if name == "北外滩夜走团" { name = "North Bund night walk group" }
        if name == "外滩夜行俱乐部" { name = "Bund Night Walk Club" }
        if about == "周末夜里一起走一条新路线" { about = "Walk a new route together on weekend nights" }
        if city == "上海" { city = "Shanghai" }
    }

    /// `data-busy` 重新检查 → `{state:'normal'}`: the pill spins 0.9 s, then the intro shows.
    private func recheck() {
        guard !checking else { return }
        checking = true
        if data != nil {
            Task { @MainActor in
                await loadEligibility(first: false)
                checking = false
            }
            return
        }
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            successTicks += 1
            withAnimation(CheinMotion.push) {
                recovered = true
                checking = false
                mode = "intro"
            }
        }
    }

    private func goBack() {
        token = UUID()
        submitting = false
        if mode == "form" && step > 1 {
            withAnimation(CheinMotion.push) { step -= 1 }
            return
        }
        if mode != "done" && dirty {
            pop = L08Dialog(
                title: CheinCopy(zh: "放弃创建俱乐部？", en: "Discard club creation?"),
                message: CheinCopy(zh: "已填写的信息和上传的图片不会保留。", en: "What you entered and the photos you uploaded won't be kept."),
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
        // Live mode asks the server (`api/club/name-check`) when the step advances; the sample list is prototype-only.
        if data != nil { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let taken = L08ClubCopy.taken.contains { $0.compare(trimmed, options: .caseInsensitive) == .orderedSame }
        nameError = taken ? CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another") : nil
    }

    private func advance() {
        guard !submitting else { return }
        if step == 3 { checkName() }
        if !canNext {
            withAnimation(CheinMotion.pop) {
                if step == 1 { typeError = CheinCopy(zh: "请选择俱乐部类型", en: "Choose a club type") }
                if step == 3 && name.trimmingCharacters(in: .whitespaces).isEmpty {
                    nameError = CheinCopy(zh: "请给俱乐部起个名字", en: "Give your club a name")
                }
                if step == 4 { cityError = CheinCopy(zh: "请填写所在城市", en: "Enter your city") }
            }
            return
        }
        if step == 3, let data {
            nameFocused = false
            submitting = true
            let ticket = token
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            Task { @MainActor in
                let result = await data.checkClubName(trimmed)
                guard ticket == token else { return }
                submitting = false
                if case .taken(let message) = result {
                    failTicks += 1
                    withAnimation(CheinMotion.pop) { nameError = CheinCopy(zh: message, en: message) }
                    return
                }
                withAnimation(CheinMotion.push) { step = 4 }
            }
            return
        }
        if step < 4 {
            nameFocused = false
            withAnimation(CheinMotion.push) { step += 1 }
            return
        }
        submit()
    }

    private func submit() {
        submitting = true
        withAnimation(CheinMotion.pop) { submitError = nil }
        let ticket = token
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data {
            let draft = L08ClubDraft(clubType: clubType, prefs: prefs, name: trimmed, about: about.trimmingCharacters(in: .whitespacesAndNewlines),
                                     city: city.trimmingCharacters(in: .whitespacesAndNewlines),
                                     keywords: keywords.trimmingCharacters(in: .whitespacesAndNewlines),
                                     style: style.trimmingCharacters(in: .whitespacesAndNewlines))
            Task { @MainActor in
                let result = await data.createClub(draft)
                guard ticket == token else { return }
                submitting = false
                createResult(result)
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1100))
            guard ticket == token else { return }
            submitting = false
            let taken = L08ClubCopy.taken.contains { $0.compare(trimmed, options: .caseInsensitive) == .orderedSame }
            if taken {
                failTicks += 1
                withAnimation(CheinMotion.pop) {
                    nameError = CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another")
                    submitError = nameError
                    nameTaken = true
                }
                return
            }
            successTicks += 1
            withAnimation(CheinMotion.push) { mode = "done" }
        }
    }

    // MARK: live data

    /// `ClubOperationsSnapshot` for `.create`: host role and owned clubs decide intro / 前往申请 / 上限.
    private func loadEligibility(first: Bool) async {
        guard let data else { return }
        guard data.isSignedIn else {
            live = "signed-out"
            return
        }
        if first { live = "loading" }
        let result = await data.createEligibility()
        switch result {
        case .loaded(let eligibility):
            switch eligibility {
            case .allowed:
                withAnimation(CheinMotion.push) {
                    live = "normal"
                    if mode != "form" { mode = "intro" }
                }
                if !first { successTicks += 1 }
            case .notHost:
                live = "no-permission"
            case .limit:
                live = "limit"
            case .signedOut:
                live = "signed-out"
            case .closed:
                if !first { failTicks += 1 }
                live = "error"
            }
        case .loading:
            break
        case .empty, .failed:
            if !first { failTicks += 1 }
            live = "error"
        }
    }

    private func createResult(_ result: L08CreateResult) {
        let taken = CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another")
        createUnknown = false
        switch result {
        case .created(let clubID), .pendingReview(let clubID):
            createdClubID = clubID
            if case .pendingReview = result { review = true }
            successTicks += 1
            withAnimation(CheinMotion.push) { mode = "done" }
        case .nameTaken(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) {
                nameError = message.map { CheinCopy(zh: $0, en: $0) } ?? taken
                submitError = nameError
                nameTaken = true
            }
        case .signedOut:
            failTicks += 1
            live = "signed-out"
        case .rejected(let message), .notSent(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) {
                submitError = message.map { CheinCopy(zh: $0, en: $0) } ?? L08ClubCopy.hiccup
            }
        case .unknown(let message):
            failTicks += 1
            createUnknown = true
            withAnimation(CheinMotion.pop) {
                submitError = message.map { CheinCopy(zh: $0, en: $0) }
                    ?? CheinCopy(zh: "创建结果还没确认，请稍后在我的俱乐部查看", en: "We couldn't confirm the result yet. Check My clubs in a moment")
            }
        }
    }
}

/// Everything the edit form can change; the page is dirty when this differs from what was last loaded or saved.
struct L08FmEditSnap: Equatable {
    var name: String
    var city: String
    var keywords: String
    var style: String
    var intro: String
    var type: String
    var prefs: [String]
    var memberFirst: Bool
    var needsReview: Bool
    var quota: Int
    var logo: String
    var cover: String
}

struct ClubEditPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinRootTab) private var rootTab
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
    @State private var forcedDirty: Bool
    @State private var baseline: L08FmEditSnap?
    @State private var saving = false
    @State private var discard: L08Dialog?
    @State private var handling: Set<Int> = []
    @State private var showDraft: Bool
    @State private var saveError: Bool
    @State private var failOnce: Bool
    @State private var fieldError: CheinCopy?
    @State private var sheet: L08EditSheet?
    @State private var heldSheet: L08EditSheet = .dissolve
    @State private var pop: L08Dialog?
    @State private var handled: Set<Int> = []
    @State private var dissolving = false
    @State private var prefDraft: [String] = []
    @State private var prefShakes: [String: Int] = [:]
    @State private var recovered = false
    @State private var checking = false
    @State private var token = UUID()
    @State private var localized = false
    @State private var logo = ""
    @State private var cover = ""
    @State private var savedTicks = 0
    @State private var failTicks = 0
    @State private var limitTicks = 0
    @State private var handledTicks = 0
    @State private var quotaTicks = 0
    /// Live data (L08ClubAdminData): the club's profile, uploads, save and dissolve. Nil → prototype samples.
    private let live: L08EditLive?
    /// Live read failed: 重新读取 asks the host to read again.
    private let onReload: (() -> Void)?
    @State private var uploading: String?
    @State private var liveBlockers: [L08DissolveBlocker]?
    @State private var blockersLoading = false
    @State private var blockersFailed = false

    init(state: String, live: L08EditLive? = nil, onReload: (() -> Void)? = nil) {
        self.state = state
        self.live = live
        self.onReload = onReload
        let club = L08Data.bund
        if let profile = live?.profile {
            _name = State(initialValue: profile.name)
            _city = State(initialValue: profile.city)
            _keywords = State(initialValue: profile.keywords)
            _styleName = State(initialValue: profile.style)
            _intro = State(initialValue: profile.intro)
            _clubType = State(initialValue: profile.clubType)
            _prefs = State(initialValue: profile.prefs)
            _needsReview = State(initialValue: profile.needsReview)
            _memberFirst = State(initialValue: profile.memberFirst)
            _quota = State(initialValue: profile.quota)
            _logo = State(initialValue: profile.logoURL)
            _cover = State(initialValue: profile.coverURL)
        } else {
            _name = State(initialValue: club.name.zh)
            _city = State(initialValue: club.city.zh)
            _keywords = State(initialValue: "城市探索、解谜")
            _styleName = State(initialValue: "轻松")
            _intro = State(initialValue: L08ClubCopy.profileIntro.zh)
            _clubType = State(initialValue: club.type.zh)
            _prefs = State(initialValue: ["城市定向", "解谜路线"])
            _needsReview = State(initialValue: club.joinPolicy == 1)
        }
        _forcedDirty = State(initialValue: state == "save-failed")
        _showDraft = State(initialValue: state == "draft")
        _saveError = State(initialValue: state == "save-failed")
        _failOnce = State(initialValue: state == "save-failed")
    }

    /// Live: only the owner may change 会员经营配置 (an admin edits display fields only).
    private var operationsLocked: Bool { live != nil && live?.profile.owner != true }

    private var snapshot: L08FmEditSnap {
        L08FmEditSnap(
            name: name, city: city, keywords: keywords, style: styleName, intro: intro, type: clubType,
            prefs: prefs, memberFirst: memberFirst, needsReview: needsReview, quota: quota, logo: logo, cover: cover
        )
    }

    private var dirty: Bool {
        guard let baseline else { return forcedDirty }
        return forcedDirty || snapshot != baseline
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

    private var clubName: CheinCopy {
        if let profile = live?.profile { return CheinCopy(zh: profile.name, en: profile.name) }
        return L08Data.bund.name
    }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                        .padding(.bottom, CheinRadius.xs)
                    L08FmDetailSkeleton()
                }
            } else if !recovered && state == "no-permission" {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂无编辑权限", en: "No edit permission"),
                        detail: CheinCopy(zh: "只有该俱乐部主理人或管理员可以编辑资料，请返回俱乐部页", en: "Only this club's leader or an admin can edit it. Go back to the club."),
                        primary: CheinCopy(zh: "返回俱乐部", en: "Back to club"),
                        onPrimary: { session.leaveForm() }
                    )
                }
            } else if !recovered && (state == "error" || state == "offline") {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                    L08FmStateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline"
                            ? CheinCopy(zh: "网络连接失败", en: "Network connection failed")
                            : CheinCopy(zh: "编辑资料没能打开", en: "Couldn’t open Edit profile"),
                        detail: state == "offline"
                            ? CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again")
                            : CheinCopy(zh: "资料加载失败，请重试", en: "Couldn't load the profile. Try again."),
                        primary: L08Strings.reload,
                        primaryBusy: checking,
                        onPrimary: reload
                    )
                }
            } else if !recovered && state == "missing-param" {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                        primary: L08Strings.back,
                        onPrimary: { session.leaveForm() }
                    )
                }
            } else if !recovered && state == "gate-login" {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                    L08FmStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Log in to view"),
                        detail: CheinCopy(zh: "请登录后查看俱乐部信息", en: "Sign in to view this club"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                }
            } else if !recovered && state == "gate-deny" {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    pageTitle
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂时不能查看", en: "Can't view right now"),
                        detail: CheinCopy(zh: "当前身份不能进入该俱乐部", en: "This role can't open this club")
                    )
                }
            } else {
                form
                    .accessibilityElement(children: .contain)
                    .accessibilityHidden(sheet?.id == "dissolve")
                    .allowsHitTesting(sheet?.id != "dissolve")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onAppear {
            localize()
            if baseline == nil { baseline = snapshot }
            if state == "dissolve" {
                let ticket = token
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    guard ticket == token else { return }
                    open(.dissolve)
                }
            }
            if state == "gate-deny" {
                let ticket = token
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(2000))
                    guard ticket == token else { return }
                    session.leaveForm()
                }
            }
            if live == nil && state == "save-failed" { showSaveFailure() }
        }
        .l08FmLeave {
            token = UUID()
            saving = false
            dissolving = false
            checking = false
        }
        .l08Pop($pop)
        // Invalidate the pending save before the discard dialog animates out.
        .l08Pop($discard) { token = UUID() }
        .cheinHaptic(.success, trigger: savedTicks)
        .cheinHaptic(.error, trigger: failTicks)
        .cheinHaptic(.warning, trigger: limitTicks)
        .cheinHaptic(.success, trigger: handledTicks)
        .cheinHaptic(.selection, trigger: quotaTicks)
        .overlay {
            L08DragSheet(
                presented: sheet != nil,
                dismissTitle: heldSheet.id == "dissolve" ? CheinCopy(zh: "解散前待处理", en: "To do before disbanding") : nil,
                onDismiss: { sheet = nil }
            ) {
                editSheet(heldSheet)
            }
        }
    }

    // MARK: chrome

    private var header: some View {
        HStack {
            CheinBackButton { goBack() }
            Spacer(minLength: CheinSpace.side)
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(minHeight: CheinHit.minimum)
    }

    /// `A.pageTitle('编辑资料')`: 34 pt bold large title; its 24 pt bottom margin collapses into the 30 pt group title.
    private var pageTitle: some View {
        L08Text(copy: CheinCopy(zh: "编辑资料", en: "Edit profile"), style: .largeTitle, weight: .bold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private var form: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    profileSections
                    settingsSections
                }
                .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop)
                .animation(CheinMotion.pop, value: showDraft)
                .animation(CheinMotion.pop, value: saveError)
                .animation(CheinMotion.pop, value: fieldError)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            L08FmBottomBar {
                L08ReadyButton(title: CheinCopy(zh: "保存修改", en: "Save changes"), ready: dirty, busy: saving) { save() }
            }
        }
    }

    @ViewBuilder private var profileSections: some View {
        pageTitle
        if showDraft {
            draftBanner
                .padding(.top, CheinSpace.side)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
        L08FmGroupTitle(copy: CheinCopy(zh: "俱乐部形象", en: "Club image"))
        HStack(alignment: .top, spacing: 10) {
            pictureButton(CheinCopy(zh: "头像", en: "Avatar"), label: CheinCopy(zh: "更换俱乐部头像", en: "Change club avatar"), value: logo, square: true) { open(.image("logo")) }
            pictureButton(CheinCopy(zh: "封面", en: "Cover"), label: CheinCopy(zh: "更换俱乐部封面", en: "Change club cover"), value: cover, square: false) { open(.image("cover")) }
        }
        .padding(.horizontal, CheinSpace.side)
        L08FmGroupTitle(copy: CheinCopy(zh: "基础信息", en: "Basic info"))
        L08Group {
            VStack(alignment: .leading, spacing: 0) {
                editRow(CheinCopy(zh: "名称", en: "Name"), text: $name, placeholder: CheinCopy(zh: "俱乐部名称", en: "Club name"), required: true)
                divider
                editRow(CheinCopy(zh: "城市", en: "City"), text: $city, placeholder: CheinCopy(zh: "所在城市", en: "City"), required: true)
                divider
                editRow(CheinCopy(zh: "关键词", en: "Keyword"), text: $keywords, placeholder: CheinCopy(zh: "如：城市探索、解谜（选填）", en: "e.g. City exploration, puzzles (optional)"), required: false)
                divider
                editRow(CheinCopy(zh: "风格", en: "Style"), text: $styleName, placeholder: CheinCopy(zh: "如：轻松、沉浸、硬核（选填）", en: "e.g. Casual, immersive, hardcore (optional)"), required: false)
            }
            .padding(.vertical, 6)
        }
        if let fieldError {
            L08FieldError(copy: fieldError)
                .padding(.horizontal, 20)
                .transition(.opacity)
        }
        L08FmLabeled(
            label: CheinCopy(zh: "俱乐部介绍", en: "Club intro"),
            text: $intro,
            placeholder: CheinCopy(zh: "简单介绍你的俱乐部，以及你希望创造怎样的活动体验。", en: "Briefly introduce your club and the kind of event experience you hope to create."),
            limit: 200,
            area: true
        )
        .accessibilityLabel(Text(CheinCopy(zh: "俱乐部介绍，最多 200 字", en: "Club intro, up to 200 characters").text(lang)))
        .padding(.top, CheinSpace.cardGap)
    }

    @ViewBuilder private var settingsSections: some View {
        L08FmGroupTitle(copy: CheinCopy(zh: "定位", en: "Location"))
        L08Group {
            VStack(alignment: .leading, spacing: 0) {
                CheinRow(CheinCopy(zh: "俱乐部类型", en: "Club type").text(lang), value: typeLabel.text(lang)) { open(.type) }
                divider
                CheinRow(CheinCopy(zh: "活动倾向", en: "Event preferences").text(lang), value: prefsLabel.text(lang)) {
                    prefDraft = prefs
                    open(.prefs)
                }
            }
            .padding(.vertical, 6)
        }
        L08FmGroupTitle(copy: CheinCopy(zh: "会员经营配置", en: "Membership operations settings"))
        L08Group {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    L08Text(copy: currentOperations, style: .body, weight: .medium)
                    L08Text(copy: CheinCopy(zh: "仅主理人可设置", en: "Only the club manager can set this"), style: .footnote, color: CheinColor.textTertiary)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .accessibilityElement(children: .combine)
                divider
                toggleRow(CheinCopy(zh: "成员优先报名", en: "Member priority sign-up"), isOn: $memberFirst)
                    .disabled(operationsLocked)
                divider
                toggleRow(CheinCopy(zh: "入会需要审批", en: "Joining requires approval"), isOn: $needsReview)
                    .disabled(operationsLocked || (live != nil && live?.profile.joinPolicySupported != true))
                divider
                quotaRow
                    .disabled(operationsLocked)
                    .opacity(operationsLocked ? 0.5 : 1)
            }
            .padding(.vertical, 6)
        }
        L08Text(copy: CheinCopy(zh: "只有主理人能改经营配置", en: "Only the club manager can change business settings"), style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, 20)
            .padding(.top, CheinSpace.cardGap)
        // Live: dissolve is owner-only and needs the governance context (ClubEditDissolveAccess).
        if live == nil || live?.profile.canDissolve == true {
        L08FmGroupTitle(copy: CheinCopy(zh: "危险操作", en: "Dangerous action"))
        L08Group {
            Button(action: askDissolve) {
                VStack(alignment: .leading, spacing: 2) {
                    L08Text(copy: CheinCopy(zh: "解散俱乐部", en: "Disband club"), style: .body, weight: .medium, color: CheinColor.destructive)
                    L08Text(copy: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。", en: "Members will lose access to the club and group chat; existing sign-ups won't be refunded automatically."), style: .footnote, color: CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
            .padding(.vertical, 6)
        }
        }
        if saveError && live != nil {
            L08FmInlineErr(
                title: CheinCopy(zh: "保存失败", en: "Save failed"),
                detail: CheinCopy(zh: "网络异常，修改仍保留在本页，请重试", en: "Network error; your changes are kept on this page. Please retry"),
                action: L08Strings.retry,
                onAction: save
            )
            .padding(.top, CheinSpace.cardGap + CheinRadius.xs)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .l08FmRise()
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(height: 0.5)
            .padding(.leading, 18)
    }

    /// 当前：… — the saved operation settings (live: the server's values, not the unsaved toggles).
    private var currentOperations: CheinCopy {
        guard let profile = live?.profile else {
            return CheinCopy(zh: "当前：公开加入 · 成员保留 4 个名额", en: "Current: Open to join · 4 spots reserved for members")
        }
        let join: CheinCopy = profile.needsReview
            ? CheinCopy(zh: "审批加入", en: "Approval to join")
            : CheinCopy(zh: "公开加入", en: "Open to join")
        return CheinCopy(zh: "当前：\(join.zh) · 成员保留 \(profile.quota) 个名额",
                         en: "Current: \(join.en) · \(profile.quota) spots reserved for members")
    }

    /// `.banner.info` (blue-tinted note with the info glyph) and the two small grey pills under it.
    private var draftBanner: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                Image(systemName: "info.circle")
                    .font(.chein(.subhead, weight: .semibold))
                L08Text(copy: CheinCopy(zh: "本机有一份未保存的草稿（12月10日 22:41）", en: "There's an unsaved draft on this device (Dec 10, 22:41)"), style: .footnote, color: CheinColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(CheinColor.accent)
            .padding(.horizontal, 14)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.xs) { draftActions }
                VStack(alignment: .leading, spacing: CheinRadius.xs) { draftActions }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder private var draftActions: some View {
        draftButton(CheinCopy(zh: "恢复草稿", en: "Restore draft")) {
            withAnimation(CheinMotion.pop) { showDraft = false }
            name = lang == .en ? "Bund Night Walk Club · Winter" : "外滩夜行俱乐部 · 冬季"
            say(CheinCopy(zh: "已恢复草稿", en: "Draft restored"))
        }
        draftButton(CheinCopy(zh: "放弃本机草稿，读取当前资料", en: "Discard draft and reload profile")) {
            withAnimation(CheinMotion.pop) { showDraft = false }
            say(CheinCopy(zh: "已读取当前资料", en: "Current profile loaded"))
        }
        .accessibilityHint(Text(CheinCopy(zh: "放弃本机草稿，读取当前资料", en: "Discard this device's draft and load current data").text(lang)))
    }

    /// `.btn.secondary.small`: 36 pt grey pill (44 pt hit), hairline edge.
    private func draftButton(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, 4)
                .frame(minHeight: 36)
                .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08ClubFormsPressStyle())
    }

    /// `.clubs-a-imgs .lg / .cv.has`: the club's own logo (fe-night.jpg) and cover (club_apply_hero.jpg), or the
    /// prototype's d_logo.png / club_cover_default.jpg when the club has none; the caption sits 8 pt under.
    private func pictureButton(_ title: CheinCopy, label: CheinCopy, value: String, square: Bool, action: @escaping () -> Void) -> some View {
        let side: CGFloat = 139
        let club = L08Data.bund
        let fallback: String = square
            ? (club.logo.isEmpty ? "clubs-a/d_logo.png" : club.logo)
            : (club.cover.isEmpty ? "clubs-a/club_cover_default.jpg" : club.cover)
        let path: String = value.isEmpty ? fallback : value
        return VStack(spacing: CheinRadius.xs) {
            Button(action: action) {
                ZStack {
                    CheinColor.surface
                    L08Photo(path: path)
                        .id(path)
                        .transition(.opacity)
                }
                .frame(maxWidth: square ? side : .infinity)
                .frame(width: square ? side : nil, height: side)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
                .animation(CheinMotion.pop, value: path)
            }
            .buttonStyle(L08FmImgPressStyle())
            .accessibilityLabel(Text(label.text(lang)))
            L08Text(copy: title, style: .caption, color: CheinColor.textTertiary)
                .frame(maxWidth: square ? side : .infinity)
                .accessibilityHidden(true)
        }
    }

    /// Inline-edit cell: 72 pt label (17 pt medium + red asterisk), right-aligned 15 pt input.
    private func editRow(_ label: CheinCopy, text: Binding<String>, placeholder: CheinCopy, required: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            HStack(spacing: 2) {
                L08Text(copy: label, style: .body, weight: .medium)
                if required {
                    L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .body, weight: .medium, color: CheinColor.destructive)
                        .accessibilityHidden(true)
                }
            }
            .frame(minWidth: 72, alignment: .leading)
            TextField(placeholder.text(lang), text: text, axis: .vertical)
                .lineLimit(1...4)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .trailing)
                .accessibilityLabel(Text(label.text(lang)))
                .onChange(of: text.wrappedValue) { _, _ in
                    if fieldError != nil { withAnimation(CheinMotion.pop) { fieldError = nil } }
                }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func toggleRow(_ title: CheinCopy, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            L08Text(copy: title, style: .body, weight: .medium)
        }
        .tint(CheinColor.success)
        .padding(.horizontal, 18)
        .frame(minHeight: CheinSpace.rowHeight)
        .cheinHaptic(.selection, trigger: isOn.wrappedValue)
    }

    /// 成员保留名额: value + the prototype's `.stepper` (8 pt-corner grey segment, two 44 × 32 halves, hairline split).
    private var quotaRow: some View {
        HStack(spacing: CheinRadius.xs) {
            L08Text(copy: CheinCopy(zh: "成员保留名额", en: "Member reserved spots"), style: .body, weight: .medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(CheinCopy(zh: "\(quota) 个", en: "\(quota)").text(lang))
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: quota)
            HStack(spacing: 0) {
                stepperButton("minus", enabled: quota > 0, label: CheinCopy(zh: "减少", en: "Reduce")) { quota = max(0, quota - 1) }
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(0.1))
                    .frame(width: 0.5, height: 32)
                stepperButton("plus", enabled: quota < 20, label: CheinCopy(zh: "增加", en: "Increase")) { quota = min(20, quota + 1) }
            }
            .background(CheinColor.secondaryFill, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
            .padding(.leading, CheinRadius.xs)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, 18)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .contain)
    }

    private func stepperButton(_ symbol: String, enabled: Bool, label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button {
            guard enabled else { return }
            quotaTicks += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .frame(width: CheinHit.minimum, height: 32)
                .opacity(enabled ? 1 : 0.35)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .frame(minHeight: CheinHit.minimum)
        .accessibilityLabel(Text(label.text(lang)))
    }

    // MARK: actions

    private func say(_ copy: CheinCopy) { session.l08FmSay(copy) }

    private func open(_ next: L08EditSheet) {
        heldSheet = next
        sheet = next
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if name == L08Data.bund.name.zh { name = L08Data.bund.name.en }
        if city == L08Data.bund.city.zh { city = L08Data.bund.city.en }
        if keywords == "城市探索、解谜" { keywords = "City exploration, puzzles" }
        if styleName == "轻松" { styleName = "Easy" }
        if intro == L08ClubCopy.profileIntro.zh { intro = L08ClubCopy.profileIntro.en }
    }

    /// `data-busy` 重新读取 → `{state:'normal'}`: the pill spins 0.9 s, then the form loads.
    private func reload() {
        if let onReload {
            checking = true
            onReload()
            return
        }
        guard !checking else { return }
        checking = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            savedTicks += 1
            withAnimation(CheinMotion.push) {
                recovered = true
                checking = false
            }
        }
    }

    private func goBack() {
        if dirty && (recovered || !["loading", "no-permission", "error", "offline", "missing-param", "gate-login", "gate-deny"].contains(state)) {
            discard = L08Dialog(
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
            say(CheinCopy(zh: "还没有修改", en: "No changes yet"))
            return
        }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            withAnimation(CheinMotion.pop) { fieldError = CheinCopy(zh: "请填写俱乐部名称", en: "Enter a club name") }
            failTicks += 1
            return
        }
        if city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            withAnimation(CheinMotion.pop) { fieldError = CheinCopy(zh: "请填写所在城市", en: "Enter your city") }
            failTicks += 1
            return
        }
        saving = true
        let ticket = token
        if let live {
            Task { @MainActor in await liveSave(live, ticket: ticket) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            saving = false
            if failOnce {
                failOnce = false
                failTicks += 1
                withAnimation(CheinMotion.pop) { saveError = true }
                showSaveFailure()
                return
            }
            withAnimation(CheinMotion.pop) { saveError = false }
            forcedDirty = false
            baseline = snapshot
            savedTicks += 1
            say(CheinCopy(zh: "已保存", en: "Saved"))
        }
    }

    // MARK: live (L08ClubAdminData)

    /// 保存修改 through the operations coordinator; the page re-reads the club afterwards (new baseline).
    private func liveSave(_ live: L08EditLive, ticket: UUID) async {
        let form = L08EditForm(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            city: city.trimmingCharacters(in: .whitespacesAndNewlines),
            keywords: keywords, style: styleName, intro: intro, clubType: clubType, prefs: prefs,
            memberFirst: memberFirst, quota: quota, needsReview: needsReview
        )
        let result: L08WriteResult = await live.data.saveProfile(clubID: live.profile.clubID, form: form)
        guard ticket == token else { return }
        saving = false
        switch result {
        case .done:
            withAnimation(CheinMotion.pop) { saveError = false }
            forcedDirty = false
            baseline = snapshot
            savedTicks += 1
            say(CheinCopy(zh: "已保存", en: "Saved"))
            live.reload()
        case .signedOut:
            failTicks += 1
            say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
        case .rejected(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) { saveError = true }
            if let message, !message.isEmpty { say(CheinCopy(zh: message, en: message)) }
        case .notSent:
            failTicks += 1
            withAnimation(CheinMotion.pop) { saveError = true }
            say(CheinCopy(zh: "资料已被更新或暂时无法保存，请重新读取后再改", en: "The profile changed or can't be saved right now. Reload and try again"))
        case .unknown:
            // It may have been saved: never offer a blind resend; re-read the club instead.
            failTicks += 1
            say(CheinCopy(zh: "保存结果未确认，正在重新读取", en: "Save not confirmed — reloading"))
            live.reload()
        }
    }

    /// A picked photo → cropped upload → staged for the next save (the preview switches to the uploaded image).
    private func liveUpload(_ live: L08EditLive, kind: String, bytes: Data?) async {
        guard uploading == nil else { return }
        guard let bytes, !bytes.isEmpty else {
            failTicks += 1
            say(CheinCopy(zh: "这张照片读取失败，请换一张", en: "Couldn't read that photo. Try another one."))
            return
        }
        uploading = kind
        let field: L08ImageField = kind == "cover" ? .cover : .logo
        let result: L08ImageUploadResult = await live.data.uploadClubImage(clubID: live.profile.clubID, field: field, image: bytes)
        uploading = nil
        switch result {
        case .staged(let url):
            withAnimation(CheinMotion.pop) {
                if kind == "cover" { cover = url } else { logo = url }
            }
            sheet = nil
            say(CheinCopy(zh: "已上传，保存后生效", en: "Uploaded — takes effect after you save"))
        case .underReview:
            sheet = nil
            say(CheinCopy(zh: "图片审核中，通过后才能使用", en: "The image is under review and can be used once approved"))
        case .signedOut:
            failTicks += 1
            say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
        case .unreadable:
            failTicks += 1
            say(CheinCopy(zh: "这张照片无法使用，请换一张", en: "This photo can't be used. Try another one."))
        case .rejected:
            failTicks += 1
            say(CheinCopy(zh: "图片未通过检查，请换一张", en: "The image didn't pass the check. Try another one."))
        case .notSent:
            failTicks += 1
            say(CheinCopy(zh: "没有上传成功，请重试", en: "Upload didn't go through. Please retry"))
        case .unknown:
            failTicks += 1
            say(CheinCopy(zh: "上传结果未确认，请稍后重新打开编辑资料", en: "Upload not confirmed — reopen Edit profile later"))
        }
    }

    /// 解散前待处理: the server's open deposits and settlements.
    private func liveLoadBlockers(_ live: L08EditLive) async {
        blockersLoading = true
        blockersFailed = false
        let load: CheinLoad<[L08DissolveBlocker]> = await live.data.dissolveBlockers(clubID: live.profile.clubID)
        blockersLoading = false
        switch load {
        case .loaded(let rows): liveBlockers = rows
        case .empty: liveBlockers = []
        case .loading: liveBlockers = nil
        case .failed:
            liveBlockers = nil
            blockersFailed = true
        }
    }

    /// 去退款 / 去处理: the existing club pages that own the money (no money action happens here).
    private func liveHandle(_ row: L08DissolveBlocker) {
        guard let live else { return }
        sheet = nil
        let page: String = row.settlement ? "club-settlement" : "club-workbench"
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard ticket == token else { return }
            session.open(CheinLink.to(page), clubID: live.profile.clubID)
        }
    }

    private func askDissolve() {
        pop = L08Dialog(
            title: CheinCopy(zh: "解散「\(clubName.zh)」？", en: "Disband “\(clubName.en)”?"),
            message: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。解散前需要先处理完所有资金。", en: "Members will lose access to the club and group chat; existing sign-ups won't be refunded automatically. All funds must be settled before disbanding."),
            confirmTitle: CheinCopy(zh: "检查解散条件", en: "Check disband conditions"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                let ticket = token
                if let live {
                    liveBlockers = nil
                    Task { @MainActor in await liveLoadBlockers(live) }
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(320))
                    guard ticket == token else { return }
                    open(.dissolve)
                }
            }
        )
    }

    @ViewBuilder private func editSheet(_ item: L08EditSheet) -> some View {
        switch item {
        case .image(let kind):
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: kind == "cover" ? CheinCopy(zh: "更换封面", en: "Change cover") : CheinCopy(zh: "更换头像", en: "Change avatar"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs / 2)
                if let live {
                    // Live: the owner's own photo, cropped to 1:1 / 16:9 and uploaded (the sample pool is prototype art).
                    if live.profile.canUpload {
                        L08AdminPhotoPick(title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"), busy: uploading == kind) { bytes in
                            Task { @MainActor in await liveUpload(live, kind: kind, bytes: bytes) }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        L08Text(copy: kind == "cover"
                                    ? CheinCopy(zh: "封面会裁成 16:9，保存修改后生效", en: "The cover is cropped to 16:9 and takes effect after you save")
                                    : CheinCopy(zh: "头像会裁成正方形，保存修改后生效", en: "The avatar is cropped square and takes effect after you save"),
                                style: .footnote, color: CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                    } else {
                        L08Text(copy: CheinCopy(zh: "当前账号暂不能上传图片", en: "Image upload isn't available for this account yet"),
                                style: .footnote, color: CheinColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, CheinSpace.side)
                    }
                } else {
                L08FmPhotoStrip(tileWidth: 110, selected: kind == "cover" ? cover : logo) { path in
                    withAnimation(CheinMotion.pop) {
                        if kind == "cover" { cover = path } else { logo = path }
                    }
                    sheet = nil
                }
                }
            }
            .padding(.vertical, CheinSpace.side)
        case .type:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "俱乐部类型", en: "Club type"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs / 2)
                L08Group {
                    ForEach(Array(L08ClubCopy.types.enumerated()), id: \.offset) { index, type in
                        if index > 0 { divider }
                        Button {
                            clubType = type.zh
                            sheet = nil
                        } label: {
                            HStack {
                                L08Text(copy: type, style: .body)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if clubType == type.zh {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight - 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L08PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "俱乐部类型：\(type.zh)", en: "Club type: \(type.en)").text(lang)))
                        .accessibilityAddTraits(clubType == type.zh ? .isSelected : [])
                    }
                }
            }
            .padding(.vertical, CheinSpace.side)
        case .prefs:
            prefSheet
                .padding(.vertical, CheinSpace.side)
        case .dissolve:
            ScrollView {
                dissolveSheet
                    .padding(.bottom, CheinSpace.cta)
            }
        }
    }

    private var prefSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "活动倾向", en: "Event preferences"), style: .body, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs / 2)
            L08WrapLayout(spacing: CheinRadius.s - 2) {
                ForEach(L08ClubCopy.directions, id: \.zh) { item in
                    L08FmDirChip(title: item, on: prefDraft.contains(item.zh), shakes: prefShakes[item.zh] ?? 0) {
                        if let index = prefDraft.firstIndex(of: item.zh) {
                            withAnimation(CheinMotion.pop) { _ = prefDraft.remove(at: index) }
                        } else if prefDraft.count >= 3 {
                            prefShakes[item.zh, default: 0] += 1
                            limitTicks += 1
                            say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
                        } else {
                            withAnimation(CheinMotion.pop) { prefDraft.append(item.zh) }
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "已选 \(prefDraft.count) 个", en: "Selected \(prefDraft.count)").text(lang))
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: prefDraft.count)
                .padding(.horizontal, CheinSpace.side + 4)
            L08ReadyButton(title: CheinCopy(zh: "应用", en: "Use")) {
                prefs = L08ClubCopy.directions.map(\.zh).filter { prefDraft.contains($0) }
                sheet = nil
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var dissolveSheet: some View {
        let fixtureItems: [(CheinCopy, CheinCopy, CheinCopy)] = [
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
        // Live: the server's blockers; dissolving is offered only once the read says nothing is open.
        let liveRows: [L08DissolveBlocker] = liveBlockers ?? []
        let items: [(CheinCopy, CheinCopy, CheinCopy)] = live == nil ? fixtureItems : liveRows.map { (row: L08DissolveBlocker) -> (CheinCopy, CheinCopy, CheinCopy) in
            (
                CheinCopy(zh: row.title, en: row.title),
                CheinCopy(zh: row.detail, en: row.detail),
                row.settlement ? CheinCopy(zh: "去处理", en: "Handle") : CheinCopy(zh: "去退款", en: "Request refund")
            )
        }
        let ready: Bool = live == nil
            ? handled.count == items.count
            : (liveBlockers != nil && liveRows.isEmpty && !blockersLoading)
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinSpace.side))
        return VStack(alignment: .leading, spacing: 0) {
            L08Text(copy: CheinCopy(zh: "这些资金事实即使原合作或主题已隐藏也会保留。逐笔处理、系统确认终态后才能解散。", en: "These fund records are kept even if the original partnership or theme is hidden. You can only disband after each item is handled and the system confirms the final status."), style: .footnote, color: CheinColor.textPrimary.opacity(0.82))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side + 10)
                .padding(.bottom, CheinRadius.s + 1)
            VStack(spacing: 0) {
                if live != nil && items.isEmpty {
                    liveBlockerStatus
                }
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            L08Text(copy: item.0, style: .body, weight: .semibold)
                                .lineSpacing(4)
                                .padding(.vertical, 2)
                                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : CheinSpace.sectionTop)
                            L08Text(copy: item.1, style: .subhead, color: CheinColor.textPrimary.opacity(0.7))
                                .lineSpacing(2)
                                .padding(.vertical, 1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if handled.contains(index) {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark")
                                    .font(.chein(.caption, weight: .bold))
                                L08Text(copy: CheinCopy(zh: "已处理", en: "Handled"), style: .caption, weight: .semibold, color: CheinColor.success)
                            }
                            .foregroundStyle(CheinColor.success)
                            .padding(.horizontal, CheinRadius.s - 2)
                            .frame(minHeight: CheinSpace.hit - CheinRadius.s)
                            .background(CheinColor.success.opacity(0.16), in: Capsule())
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                        } else {
                            handleButton(index: index, title: item.2, row: item.0)
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 19)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .animation(CheinMotion.pop, value: handled)
                }
            }
            .padding(.vertical, 6)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
            VStack(spacing: CheinRadius.xs) {
                Button {
                    guard ready else {
                        limitTicks += 1
                        if live == nil {
                            pop = L08Dialog(
                                title: CheinCopy(zh: "暂时不能解散", en: "Can't dissolve yet"),
                                message: CheinCopy(zh: "解散条件未通过", en: "Dissolve checks didn't pass"),
                                confirmTitle: CheinCopy(zh: "返回检查", en: "Back to the checks"),
                                cancelTitle: nil,
                                destructive: false,
                                onConfirm: {}
                            )
                        } else if blockersFailed || blockersLoading {
                            say(CheinCopy(zh: "还没确认待处理的资金，请稍后再试", en: "Pending funds aren't confirmed yet. Try again shortly"))
                        } else {
                            say(CheinCopy(zh: "暂时不能解散：还有待处理的资金", en: "Can't disband yet: funds are still pending"))
                        }
                        return
                    }
                    dissolve()
                } label: {
                    ZStack {
                        if dissolving {
                            ProgressView().tint(CheinColor.destructive)
                        } else {
                            Text(CheinCopy(zh: "解散俱乐部", en: "Disband club").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                    .opacity(ready ? 1 : 0.4)
                    .animation(CheinMotion.pop, value: ready)
                }
                .buttonStyle(L08ClubFormsPressStyle())
                .accessibilityHint(Text(ready ? "" : CheinCopy(zh: "还有待处理的资金", en: "Funds are still pending").text(lang)))
                L08ReadyButton(title: CheinCopy(zh: "改为转让主理人", en: "Transfer club host instead"), kind: .secondary) {
                    transfer()
                }
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16)).allowsHitTesting(false))
            }
            .padding(.horizontal, 19)
        }
    }

    /// Live 解散前待处理 while reading / after a failed read / when nothing blocks.
    @ViewBuilder private var liveBlockerStatus: some View {
        HStack(spacing: CheinRadius.s) {
            if blockersLoading {
                ProgressView().controlSize(.small)
                L08Text(copy: CheinCopy(zh: "正在读取待处理的资金…", en: "Reading pending funds…"), style: .subhead, color: CheinColor.textSecondary)
            } else if blockersFailed {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "没能读取待处理的资金", en: "Couldn't read pending funds"), style: .subhead, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let live {
                    Button {
                        Task { @MainActor in await liveLoadBlockers(live) }
                    } label: {
                        Text(L08Strings.retry.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
            } else {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(CheinColor.success)
                L08Text(copy: CheinCopy(zh: "没有待处理的资金", en: "No pending funds"), style: .subhead, color: CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .padding(.horizontal, 19)
        .accessibilityElement(children: .combine)
    }

    private func handleButton(index: Int, title: CheinCopy, row: CheinCopy) -> some View {
        Button {
            if live != nil {
                if let rows = liveBlockers, index < rows.count { liveHandle(rows[index]) }
                return
            }
            guard !handling.contains(index) else { return }
            handling.insert(index)
            let ticket = token
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                guard ticket == token else { return }
                handling.remove(index)
                handledTicks += 1
                withAnimation(CheinMotion.pop) { _ = handled.insert(index) }
            }
        } label: {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.primaryText)
                    .lineLimit(1)
                    .fixedSize()
                    .opacity(handling.contains(index) ? 0 : 1)
                if handling.contains(index) {
                    ProgressView().controlSize(.small).tint(CheinColor.primaryText)
                }
            }
            .padding(.horizontal, 11.5)
            .frame(minWidth: CheinHit.minimum, minHeight: 30)
            .opacity(handling.contains(index) ? 0.6 : 1)
            .background(CheinColor.primaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "\(title.zh)：\(row.zh)", en: "\(title.en): \(row.en)").text(lang)))
    }

    /// 改为转让主理人: the sheet closes, then club-governance is pushed (prototype params clubId c1 · tab transfer).
    private func transfer() {
        sheet = nil
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard ticket == token else { return }
            session.leaveForm(to: CheinLink.to("club-governance"))
        }
    }

    /// 解散: busy for a beat, then the 俱乐部已解散 card. 完成 replaces the stack with the 俱乐部 tab.
    private func dissolve() {
        guard !dissolving else { return }
        dissolving = true
        let ticket = token
        Task { @MainActor in
            if let live {
                // api/club/dissolve through the governance review + confirm (blockers re-read before the write).
                let result: L08WriteResult = await live.data.dissolveClub(clubID: live.profile.clubID)
                guard ticket == token else { return }
                switch result {
                case .done:
                    break
                case .signedOut:
                    dissolving = false
                    failTicks += 1
                    say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
                    return
                case .unknown:
                    dissolving = false
                    failTicks += 1
                    say(CheinCopy(zh: "解散结果未确认，请稍后刷新俱乐部", en: "Disband not confirmed — refresh the club later"))
                    return
                case .rejected(let message):
                    dissolving = false
                    failTicks += 1
                    let text: String = (message == nil || message == L08LiveFail.forbidden || message?.isEmpty == true) ? "暂时不能解散" : (message ?? "")
                    say(CheinCopy(zh: text, en: message == nil || message == L08LiveFail.forbidden ? "Can't disband right now" : text))
                    await liveLoadBlockers(live)
                    return
                case .notSent:
                    dissolving = false
                    failTicks += 1
                    say(CheinCopy(zh: "暂时不能解散：还有待处理的资金或资料已变化", en: "Can't disband yet: funds are pending or the club changed"))
                    await liveLoadBlockers(live)
                    return
                }
            } else {
                try? await Task.sleep(for: .milliseconds(1000))
            }
            guard ticket == token else { return }
            dissolving = false
            sheet = nil
            savedTicks += 1
            say(CheinCopy(zh: "俱乐部已解散", en: "Club disbanded"))
            pop = L08Dialog(
                title: CheinCopy(zh: "俱乐部已解散", en: "Club disbanded"),
                message: CheinCopy(zh: "成员已收到通知。未结事项仍需在合作中心逐笔处理。", en: "Members were notified. Open items still need to be settled one by one."),
                confirmTitle: CheinCopy(zh: "完成", en: "Done"),
                cancelTitle: nil,
                destructive: false,
                onConfirm: { leaveDissolved() }
            )
        }
    }

    /// Fixture save-failed is a dialog. Live keeps the inline error and its own toasts.
    private func showSaveFailure() {
        guard live == nil else { return }
        pop = L08Dialog(
            title: CheinCopy(zh: "保存失败", en: "Save failed"),
            message: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
            confirmTitle: CheinCopy(zh: "重新保存", en: "Save again"),
            cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
            destructive: false,
            onConfirm: { save() }
        )
    }

    /// 完成 on 俱乐部已解散 replaces the stack with the 俱乐部 tab, same as the old delayed leave.
    private func leaveDissolved() {
        session.toast = nil
        if let rootTab {
            rootTab("clubs", nil, nil)
        } else {
            let tab = CheinRoute.canOpen("clubs") ? "clubs" : "club-mine"
            session.path = [L08Route(pageID: CheinLink.to(tab))]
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

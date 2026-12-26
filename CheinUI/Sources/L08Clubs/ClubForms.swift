import SwiftUI
import PhotosUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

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
    /// forms-1219g club-create name errors (taken after the name check / too short after the first blur).
    static let nameTaken = CheinCopy(zh: "这个名字已被使用，换一个试试", en: "This name is taken. Try another one")
    static let minTwo = CheinCopy(zh: "至少 2 个字", en: "At least 2 characters")
    static let taken = ["外滩夜行俱乐部", "苏州河摄影社", "Bund Night Walk Club", "Suzhou Creek Photo Club"]
    static let pictures: [CheinCopy] = [
        CheinCopy(zh: "夜色", en: "Dusk"),
        CheinCopy(zh: "相机", en: "Camera"),
        CheinCopy(zh: "河岸", en: "Riverbank"),
        CheinCopy(zh: "寻宝", en: "Treasure"),
        CheinCopy(zh: "寻味", en: "Flavor")
    ]
    /// forms-1219g club-edit 俱乐部介绍 (first sentence of the profile intro).
    static let profileIntroShort = CheinCopy(
        zh: "每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。",
        en: "Every Friday night, walk a night route between the Bund, the North Bund, and Old Dock: solve puzzles, take photos, and eat a bowl of noodles by the river."
    )
    static let profileIntro = CheinCopy(
        zh: "每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。新人跟着走一次就熟了。",
        en: "Every Friday night, walk a night route between the Bund, the North Bund, and Old Dock: solve puzzles, take photos, and eat a bowl of noodles by the river. Newcomers get the hang of it after one walk."
    )
    static let hiccup = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
    static let logIn = CheinCopy(zh: "登录", en: "Sign in")
}

struct L08Cert: Identifiable, Equatable {
    let id = UUID()
    var uploading: Bool
    var failed: Bool
    /// Live: the address the server returned, and the picked photo kept for 重试.
    var url: String? = nil
    var bytes: Data? = nil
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
                    .tint(kind == .primary ? CheinPaper.onPrimary : CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(kind == .primary ? CheinPaper.primary : CheinColor.secondaryFill, in: Capsule())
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
        // The placeholder in the same grey as `L08Area`'s (the system's own is much darker on this fill).
        TextField(text: $text, prompt: Text(title).foregroundStyle(CheinPaper.ink3), axis: .vertical) { Text(title) }
            .lineLimit(1...4)
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .frame(minHeight: embedded ? CheinHit.minimum : CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, 18)
            .background(embedded ? Color.clear : (error ? CheinColor.destructive.opacity(0.2) : CheinPaper.card), in: CheinRadius.continuous(CheinRadius.card))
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
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
                    .padding(.vertical, embedded ? 8 : 18)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .scrollContentBackground(.hidden)
                .frame(minHeight: embedded ? 64 : 110 - 26)
                .padding(.horizontal, 13)
                .padding(.vertical, embedded ? 0 : 10)
        }
        .background(embedded ? Color.clear : (error ? CheinColor.destructive.opacity(0.2) : CheinPaper.card), in: CheinRadius.continuous(CheinRadius.card))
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
            Image(systemName: "info.circle.fill")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.destructive)
            L08Text(copy: copy, style: .footnote, color: CheinColor.destructive)
        }
        .padding(.top, CheinFormMetrics.helperGap)
        .padding(.horizontal, CheinFormMetrics.fieldInset)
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
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(CheinPaper.primary.opacity(on ? 1 : 0), lineWidth: 1.5)
            )
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08FmOptPressStyle())
        .foregroundStyle(CheinPaper.ink)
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

/// Selection glyph of the R3 selection list (`zz-r3-1219f`: `.clubs-a-radio` / `.clubs-a-check`): single choice is a
/// trailing accent tick on the picked row only; multiple choice is an outlined circle that fills with the accent and
/// a tick. Both pop in on the spring.
struct L08FmMark: View {
    let on: Bool
    var checkbox: Bool = false

    var body: some View {
        ZStack {
            if checkbox {
                Circle()
                    .strokeBorder(CheinPaper.ink3, lineWidth: 1.5)
                    .opacity(on ? 0 : 1)
                Circle()
                    .fill(CheinColor.accent)
                    .opacity(on ? 1 : 0)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinPaper.onAccent)
                    .scaleEffect(on ? 1 : 0.3)
                    .opacity(on ? 1 : 0)
            } else {
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .scaleEffect(on ? 1 : 0.3)
                    .opacity(on ? 1 : 0)
            }
        }
        .frame(width: 22, height: 22)
        .animation(CheinMotion.pop, value: on)
        .accessibilityHidden(true)
    }
}

/// The R3 selection list: one inset card (20 pt corners) of 56 pt rows with hairline separators inset 16 pt and the
/// trailing `L08FmMark` (`zz-r3-1219f`: "single-choice / multi-choice lists read as one inset-grouped list").
struct L08FmChoiceList: View {
    let items: [(id: String, title: CheinCopy)]
    var checkbox: Bool = false
    let isOn: (String) -> Bool
    let onTap: (String) -> Void
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(CheinPaper.line)
                        .frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                }
                let on = isOn(item.id)
                Button {
                    taps += 1
                    onTap(item.id)
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        L08Text(copy: item.title, style: .body, weight: .medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L08FmMark(on: on, checkbox: checkbox)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 14)
                    .frame(minHeight: CheinFormMetrics.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `P.fk.media` tile: equal columns at 1.45 : 1, 20 pt corners. Empty: ＋ and the caption centred on the card fill;
/// filled: the picture with the caption in a small dark pill bottom-left.
struct L08FmMediaTile: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let path: String
    let label: CheinCopy
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear
                .aspectRatio(1.45, contentMode: .fit)
                .overlay {
                    ZStack(alignment: .bottomLeading) {
                        CheinPaper.card
                        if path.isEmpty {
                            VStack(spacing: 6) {
                                Image(systemName: "plus")
                                    .font(.chein(.title3))
                                L08Text(copy: title, style: .footnote, color: CheinPaper.ink2)
                                    .multilineTextAlignment(.center)
                            }
                            .foregroundStyle(CheinPaper.ink2)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.opacity)
                        } else {
                            L08Photo(path: path)
                                .id(path)
                                .transition(.opacity)
                            L08Text(copy: title, style: .footnote, weight: .medium, color: CheinPaper.ink)
                                .padding(.horizontal, CheinRadius.xs)
                                .padding(.vertical, 3)
                                .background(CheinPaper.ground.opacity(0.6), in: Capsule())
                                .padding(10)
                        }
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
                .animation(CheinMotion.pop, value: path)
        }
        .buttonStyle(L08FmImgPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// The wizard's step progress (`.clubs-a-prog`): one 3 pt track on the fill, the done steps in the accent.
struct L08FmProgress: View {
    @Environment(\.cheinLang) private var lang
    let step: Int
    var count: Int = 4

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...max(count, 1), id: \.self) { index in
                Rectangle()
                    .fill(index <= step ? CheinColor.accent : Color.clear)
                    .frame(height: 3)
            }
        }
        .background(CheinPaper.fill)
        .clipShape(Capsule())
        .animation(CheinMotion.push, value: step)
        .padding(.top, 2)
        .padding(.bottom, CheinRadius.s)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共\(count)步", en: "Step \(step) of \(count)").text(lang)))
    }
}

/// `1 / 4` in the bar's trailing slot (prototype nav `right: stepCount`), plain text without the iOS 26 glass capsule.
struct L08FmStepCount: ToolbarContent {
    let step: Int

    var body: some ToolbarContent {
        ToolbarItem(placement: .l08Trail) {
            Text(verbatim: "\(step) / 4")
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: step)
                .accessibilityHidden(true)
        }
        .l08FmBare()
    }
}

extension ToolbarContent {
    /// iOS 26 wraps a bar item in a shared glass capsule; the step counter is plain text in the prototype.
    @ToolbarContentBuilder
    func l08FmBare() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension View {
    /// Intro heroes run under a clear bar (prototype `nav.clear`): no bar background and no top scroll-edge band.
    @ViewBuilder
    func l08FmClearBar(_ active: Bool) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            self.toolbarBackground(active ? .hidden : .automatic, for: .navigationBar)
                .scrollEdgeEffectHidden(active, for: .top)
        } else {
            self.toolbarBackground(active ? .hidden : .automatic, for: .navigationBar)
        }
        #else
        self
        #endif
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

/// A pop-up sheet on the CheinDesign kit, hosted from an overlay: C (medium ↔ large), or D when `full`, `cover`
/// or titled (`dismissTitle`: large title and the round × top right). A sheet opened from this one is placed in its
/// content so it stacks as the iOS card stack.
struct L08DragSheet<Content: View>: View {
    var presented: Bool
    var full: Bool = false
    var cover: Bool = false
    var dismissTitle: CheinCopy? = nil
    /// An untitled sheet whose body scrolls when large text makes it taller than the sheet (and sizes a medium sheet
    /// to its content). No ✕: the approved sheets start with their own title (`<h4>`), so they close by the grabber.
    var scrolls: Bool = false
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .sheet(isPresented: Binding(get: { presented }, set: { if !$0 { onDismiss() } })) {
                sheet
                    .cheinPresentation(full || cover || dismissTitle != nil ? .tall : .medium)
            }
    }

    @ViewBuilder private var sheet: some View {
        if let dismissTitle {
            L08TitledSheet(title: dismissTitle, onClose: onDismiss, content: content)
        } else if scrolls {
            content()
                .cheinSheetBody()
        } else {
            content()
        }
    }
}

/// Kit D titled sheet: the system Close in `.cancellationAction` (leading, owner 12-19), then the large title.
private struct L08TitledSheet<Content: View>: View {
    let title: CheinCopy
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                L08Text(copy: title, style: .title1, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                content()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .l08InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { close }
            }
        }
        .cheinOwnsNavigation()
    }

    @ViewBuilder private var close: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { onClose() }
        } else {
            Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { onClose() }
                .foregroundStyle(CheinPaper.ink)
        }
    }
}

/// A form's chrome: the title on the system bar (inline), and while leaving needs a step back or a discard check,
/// the form's own back replaces the system one so a swipe or the bar cannot skip it.
struct L08FormChrome: ViewModifier {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed
    let title: CheinCopy
    let guarded: Bool
    /// The prototype draws these forms with `nav.title: ''` (the page carries its own large title): the title stays
    /// the page's navigation title (back menu, VoiceOver) but the bar shows none.
    var hidesTitle: Bool = false
    let back: () -> Void

    func body(content: Content) -> some View {
        content
            .navigationTitle(title.text(lang))
            .l08InlineTitle()
            .navigationBarBackButtonHidden(guarded)
            .toolbar {
                if guarded || !pushed {
                    ToolbarItem(placement: .l08Lead) { CheinBackButton(action: back) }
                }
                if hidesTitle {
                    ToolbarItem(placement: .principal) {
                        Color.clear
                            .frame(width: 1, height: 1)
                            .accessibilityHidden(true)
                    }
                }
            }
    }
}

extension View {
    func l08FormChrome(_ title: CheinCopy, guarded: Bool, hidesTitle: Bool = false, back: @escaping () -> Void) -> some View {
        modifier(L08FormChrome(title: title, guarded: guarded, hidesTitle: hidesTitle, back: back))
    }

    func l08InlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

/// Every L08 page is a real navigation push, so the system edge swipe pops it. Kept as a no-op so existing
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
        L08CardsSkeleton(rows: rows, height: height)
    }
}

/// `ui.skeleton('detail')`: a 260 pt full-bleed block, then a 70 % / 50 % title pair and two 120 pt cards.
struct L08FmDetailSkeleton: View {
    @Environment(\.cheinLang) private var lang
    @State private var dim = false

    var body: some View {
        L08DetailSkeleton()
    }
}

/// c7 `.state-box` (L08StateKit): icon tile on rings (or a spinner for 正在确认…), title, detail, ONE pill.
/// The primary pill can go busy in place (`data-busy`), the way 重新检查 / 重新读取 do; with no primary the
/// secondary is drawn as the one pill.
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
        L08StateTile(title: title, detail: detail) {
            glyph
        } action: {
            if let primary {
                L08StatePill(title: primary, busy: primaryBusy) { onPrimary?() }
            } else if let secondary {
                L08StatePill(title: secondary) { onSecondary?() }
            }
        }
    }

    @ViewBuilder private var glyph: some View {
        if spinner {
            ProgressView()
                .tint(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        } else if let tint {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: L08StateMetric.tile, height: L08StateMetric.tile)
                .background(tint.opacity(0.16), in: CheinRadius.continuous(L08StateMetric.tileRadius))
                .padding(.bottom, L08StateMetric.tileBottom - L08StateMetric.titleGap)
                .accessibilityHidden(true)
        } else {
            L08StateIcon(symbol: symbol)
        }
    }
}

/// `A.inlineErr`: a red-tinted 12 pt card with the warn glyph, a bold red title, a secondary line and a grey pill
/// for the recovery action (never a blue text link).
struct L08FmInlineErr: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    /// The action is reading: shown dimmed and not tappable.
    var busy: Bool = false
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
                    L08Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action, let onAction {
                Button(action: onAction) {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: 30)
                        .background(CheinPaper.ink.opacity(0.12), in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08ClubFormsPressStyle())
                .padding(.vertical, -7)
                .disabled(busy)
                .opacity(busy ? 0.4 : 1)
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
        L08Text(copy: copy, style: .subhead, weight: .semibold, color: CheinPaper.ink2)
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
        let ink: Color = CheinPaper.onPrimary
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
            .foregroundStyle(on ? CheinPaper.onPrimary : CheinPaper.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(on ? CheinPaper.primary : CheinPaper.ink.opacity(0.06), in: Capsule())
            .overlay(
                Capsule().strokeBorder(CheinPaper.ink.opacity(on ? 0 : 0.16), lineWidth: 0.5)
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
                    L08Text(copy: label, style: insetLabel && !typeSize.isAccessibilitySize ? .caption : .footnote, weight: .medium, color: insetLabel ? CheinPaper.ink.opacity(0.67) : CheinPaper.ink3)
                    if required {
                        L08Text(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, weight: .medium, color: CheinColor.destructive)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, insetLabel ? CheinFormMetrics.fieldInset : 4)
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
                // FORMS-REVOLUT: single-line fields are capsules, text areas the kit's 24 pt field-area corners;
                // the error fill is the kit's red-tinted field token.
                if insetLabel {
                    if area {
                        CheinRadius.continuous(CheinRadius.fieldArea)
                            .fill(error == nil ? CheinPaper.card : CheinColor.fieldError)
                    } else {
                        Capsule(style: .continuous)
                            .fill(error == nil ? CheinPaper.card : CheinColor.fieldError)
                    }
                }
            }
            if area {
                Text("\(text.count)/\(limit)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(error == nil ? CheinPaper.ink3 : CheinColor.destructive)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, CheinFormMetrics.fieldInset)
                    .padding(.top, CheinFormMetrics.helperGap)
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
                    .init(color: CheinPaper.ground.opacity(0), location: 0),
                    .init(color: CheinPaper.ground, location: 0.35)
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
                                    .strokeBorder(CheinPaper.primary.opacity(selected == path ? 1 : 0), lineWidth: 2)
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

    /// A — the system alert for an `L08Dialog`.
    func l08Pop(_ dialog: Binding<L08Dialog?>, onConfirmStart: (() -> Void)? = nil) -> some View {
        modifier(L08Alert(dialog: dialog, onConfirmStart: onConfirmStart))
    }
}

struct L08Alert: ViewModifier {
    @Binding var dialog: L08Dialog?
    var onConfirmStart: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        let value = dialog
        content.cheinAlert(
            value?.title.text(lang) ?? "",
            message: value?.message?.text(lang),
            isPresented: Binding(get: { value != nil }, set: { if !$0, dialog?.id == value?.id { dialog = nil } }),
            actions: value.map { value in
                [CheinPopupAction(value.confirmTitle.text(lang), role: value.destructive ? .destructive : .standard) {
                    dialog = nil
                    onConfirmStart?()
                    value.onConfirm()
                }]
            } ?? [],
            cancel: value?.cancelTitle?.text(lang),
            showsCancel: value?.cancelTitle != nil
        )
    }
}

struct ClubApplyPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    /// Live: creating a club is open in this market (`createEligibility()`); 创建我的俱乐部 only then.
    @State private var createOpen = false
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
    /// What the fields held when the page opened: leaving asks 放弃修改？ only once they differ.
    @State private var seed: String = ""
    @State private var leaveAsk: L08Dialog?
    @State private var localized = false
    @State private var successTicks = 0
    @State private var failTicks = 0
    /// Live mode only: the page state the host status decided (overrides the prototype `state`).
    @State private var live: String?
    @State private var signInResume: String?
    @State private var liveStarted = false
    @State private var allowance: Int?
    /// Live: the last submit's result is unconfirmed (`.unknown`), so the inline error offers 重新检查, never a resend.
    @State private var submitUnknown = false
    /// 查看结果 is reading the status; `submitNoResult` when the last read still had no result.
    @State private var submitChecking = false
    @State private var submitNoResult = false
    /// Live: the application is out; stepping back keeps waiting for its answer instead of dropping it.
    @State private var writing = false
    /// Live 资质 / 案例图: the system picker's selection, and the `certImages` the last application carried (for 查看结果).
    @State private var certPicks: [PhotosPickerItem] = []
    @State private var sentCertImages: String?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }
    private var admin: L08ClubAdminData? { CheinData.resolve(L08ClubAdminData.self) }
    /// Live: credential photos upload on this account and build (hidden otherwise).
    private var livePhotos: Bool { data != nil && admin?.offersHostCertPhotos == true }
    private var shown: String { live ?? state }

    #if DEBUG
    private static let samplePhone = "138 0000 0000"
    #else
    private static let samplePhone = ""
    #endif

    init(state: String) {
        self.state = state
        // Prefilled sample applicant only in previews / CheinHost; a live form starts empty.
        let filled = CheinData.samplesAllowed && ["step2", "step3", "step4", "failed", "submitting", "success"].contains(state)
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "failed": 4, "submitting": 4][state] ?? 1
        let blocked = ["loading", "error", "signed-out", "merchant", "status-unconfirmed", "merchant-inactive"].contains(state)
        _mode = State(initialValue: state == "success" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _leaderName = State(initialValue: filled ? "阿柚" : "")
        _phone = State(initialValue: filled ? Self.samplePhone : "")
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
        _seed = State(initialValue: Self.signature(
            leaderName: filled ? "阿柚" : "", phone: filled ? Self.samplePhone : "", identity: filled ? "户外领队" : "",
            coFounders: "", experience: filled ? "5-20场" : "", maxSize: "", avgSize: "",
            caps: filled ? ["canDesignRoute", "canMerchantCoop"] : [], hasCert: false, certs: filled ? 1 : 0
        ))
    }

    /// The typed fields as one value, to tell an untouched form from one with something entered.
    private static func signature(leaderName: String, phone: String, identity: String, coFounders: String, experience: String,
                                  maxSize: String, avgSize: String, caps: Set<String>, hasCert: Bool, certs: Int) -> String {
        [leaderName, phone, identity, coFounders, experience, maxSize, avgSize, caps.sorted().joined(separator: ","),
         hasCert ? "1" : "0", String(certs)].joined(separator: "\u{1F}")
    }

    /// Something was entered and not sent: leaving asks first.
    private var dirty: Bool {
        mode != "done" && Self.signature(
            leaderName: leaderName, phone: phone, identity: identity, coFounders: coFounders, experience: experience,
            maxSize: maxSize, avgSize: avgSize, caps: caps, hasCert: hasCert, certs: certs.count
        ) != seed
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
            // Live: step 4 has no upload grid, so its title does not ask for an upload.
            data == nil
                ? CheinCopy(zh: "有资质就传一份", en: "Upload one if you have credentials")
                : CheinCopy(zh: "资质情况", en: "Credentials")
        ]
    }

    var body: some View {
        Group {
            if !recovered && shown == "loading" {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L08FmSkeleton(rows: 3)
                }
            } else if !recovered && shown == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "暂时无法确认当前账号的主理人资格，请重试", en: "Couldn't confirm this account's host status. Try again."),
                        primary: L08Strings.retry,
                        primaryBusy: checking,
                        onPrimary: recheck
                    )
                }
            } else if shown == "signed-out" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后申请成为主理人", en: "Sign in to apply to be a host"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                }
            } else if shown == "merchant" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                        detail: CheinCopy(zh: "一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营", en: "One account can't be both a merchant and a club host. Switch to the merchant side to continue."),
                        primary: CheinCopy(zh: "切换到商家端", en: "Switch to merchant view"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("merchant-intro")) },
                        secondary: L08Strings.back,
                        onSecondary: { session.leaveForm() }
                    )
                }
            } else if !recovered && shown == "status-unconfirmed" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "主理人状态未确认", en: "Host status isn't confirmed"),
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
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                        detail: CheinCopy(zh: "这个账号有商家入驻记录，一个账号不能同时是商家和俱乐部主理人", en: "This account has a merchant record. One account can't be both a merchant and a club host."),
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
        // 介绍 with nothing entered leaves at once with the system back and the swipe; with fields filled the back asks.
        .l08FormChrome(CheinCopy(zh: "成为主理人", en: "Become a club host"), guarded: mode == "form" || submitting || dirty, hidesTitle: true, back: goBack)
        .l08Pop($leaveAsk)
        .toolbar {
            if mode == "form" { L08FmStepCount(step: step) }
        }
        .l08FmClearBar(mode == "intro")
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The ground runs under the bars: without it the safe areas showed black bands (club-apply/create states).
        .background { CheinPaper.ground.ignoresSafeArea() }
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
        .cheinResumesAfterSignIn($signInResume) { live = $0 }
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
            // Reference: the pill sits ~40 pt above the screen bottom (just above the home indicator).
            .padding(.bottom, CheinRadius.xs)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "主理人申请封面", en: "Host application cover").text(lang)))
    }

    private var wizard: some View {
        VStack(spacing: 0) {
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
                                    title: submitUnknown ? CheinCopy(zh: "未确认", en: "Not confirmed") : CheinCopy(zh: "提交没有完成", en: "Submission didn't go through"),
                                    detail: submitUnknown
                                        ? (submitNoResult ? CheinCopy(zh: "暂未收到结果，请稍后再查看", en: "No result yet. Check again later.") : nil)
                                        : submitError,
                                    action: submitUnknown ? CheinCopy(zh: "查看结果", en: "Check result") : L08Strings.retry,
                                    busy: submitUnknown && submitChecking
                                ) {
                                    if submitUnknown {
                                        // The result is unconfirmed: the status is read, nothing is sent again.
                                        guard !submitChecking, let data else { return }
                                        submitChecking = true
                                        Task { @MainActor in
                                            let settled: Bool
                                            if let photos = sentCertImages, let admin {
                                                settled = await admin.checkHostApply(hostApplication, certImages: photos)
                                            } else {
                                                settled = await data.checkHostApply(hostApplication)
                                            }
                                            submitChecking = false
                                            guard settled else {
                                                withAnimation(CheinMotion.pop) { submitNoResult = true }
                                                return
                                            }
                                            submitUnknown = false
                                            submitNoResult = false
                                            self.submitError = nil
                                            await loadStatus(first: false)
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
            } else if mode == "done" && (data == nil || createOpen) {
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
                // Live: only the server's own allowance, never the sample's 2.
                if data == nil || allowance != nil {
                    kv(CheinCopy(zh: "可建俱乐部", en: "Can create clubs"), CheinCopy(zh: "最多 \(allowance ?? 2) 个", en: "Up to \(allowance ?? 2)"))
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise()
        }
    }

    private func kv(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L08Text(copy: title, style: .subhead, color: CheinPaper.ink3)
            Spacer(minLength: CheinSpace.side)
            L08Text(copy: value, style: .subhead, weight: .bold)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    private var progress: some View {
        L08FmProgress(step: step)
            .padding(.horizontal, CheinSpace.side)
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
            L08Text(copy: CheinCopy(zh: "联系方式不对外展示", en: "Contact info isn’t shown publicly"), style: .footnote, color: CheinPaper.ink3)
                .padding(.horizontal, 32)
                .padding(.top, -CheinRadius.xs)
                .l08FmRise(5)
        } else if step == 2 {
            L08FmChoiceList(
                items: L08ClubCopy.experiences.map { (id: $0.zh, title: $0) },
                isOn: { experience == $0 },
                onTap: { picked in
                    experience = picked
                    expError = nil
                }
            )
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise(1)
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
            L08FmChoiceList(
                items: L08ClubCopy.capabilities.map { (id: $0.0, title: $0.1) },
                checkbox: true,
                isOn: { caps.contains($0) },
                onTap: { key in
                    if caps.contains(key) { caps.remove(key) } else { caps.insert(key) }
                }
            )
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise(1)
            Text(CheinCopy(zh: "已选 \(caps.count) 项", en: "Selected \(caps.count)").text(lang))
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink3)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: caps.count)
                .padding(.horizontal, 20)
                .padding(.top, -4)
        } else {
            certToggle
                .l08FmRise(1)
            if data == nil || livePhotos {
                certGrid
            }
        }
    }

    /// Credential / case photos (up to 9). Live: the system photo picker, each photo uploaded and sent as `certImages`;
    /// where this account cannot upload the grid stays hidden and the application goes without photos.
    @ViewBuilder private var certGrid: some View {
        Group {
            L08Text(copy: CheinCopy(zh: "资质 / 案例图", en: "Credentials / case photos"), style: .footnote, weight: .medium, color: CheinPaper.ink2)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.bottom, -CheinRadius.xs)
                .l08FmRise(2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                ForEach(Array(certs.enumerated()), id: \.element.id) { index, cert in
                    certCell(cert, index: index)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                if certs.count < L08CertRules.maximum {
                    if data != nil {
                        PhotosPicker(selection: $certPicks, maxSelectionCount: L08CertRules.remaining(certs.count), matching: .images) {
                            certAddTile
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .disabled(submitting)
                        .accessibilityLabel(Text(CheinCopy(zh: "添加资质图", en: "Add credential image").text(lang)))
                    } else {
                        Button(action: addCert) {
                            certAddTile
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "添加资质图", en: "Add credential image").text(lang)))
                    }
                }
            }
            .onChange(of: certPicks) { _, items in
                guard !items.isEmpty else { return }
                let picked: [PhotosPickerItem] = items
                certPicks = []
                Task { @MainActor in await addLiveCerts(picked) }
            }
            .animation(CheinMotion.pop, value: certs)
            .padding(.horizontal, CheinSpace.side)
            .l08FmRise(3)
            .cheinHaptic(.light, trigger: certAdds)
        }
    }

    private var certAddTile: some View {
        CheinPaper.card
            .aspectRatio(1, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay {
                Image(systemName: "plus")
                    .font(.chein(.title2, weight: .medium))
                    .foregroundStyle(CheinPaper.ink3)
            }
    }

    /// The tile's picture: the sample art, or (live) the uploaded photo / the picked one while it uploads.
    @ViewBuilder private func certPicture(_ cert: L08Cert) -> some View {
        if data == nil {
            L08FmArt(index: certArt[cert.id] ?? 0, pool: L08FmArt.certPool)
        } else if let url = cert.url.flatMap({ (text: String) -> URL? in URL(string: text) }) {
            CheinRemotePicture(url: url, mode: .fill) { (state: CheinPictureState) in
                CheinPicturePlaceholder(state, fill: CheinPaper.card, ink: CheinPaper.ink3)
            }
        } else {
            certLocal(cert)
        }
    }

    @ViewBuilder private func certLocal(_ cert: L08Cert) -> some View {
        #if canImport(UIKit)
        if let bytes = cert.bytes, let image = UIImage(data: bytes) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            CheinPaper.card
        }
        #else
        CheinPaper.card
        #endif
    }

    private var certToggle: some View {
        Toggle(isOn: $hasCert) {
            L08Text(copy: CheinCopy(zh: "持导游 / 旅游资质", en: "Licensed guide / tourism qualification"), style: .body, weight: .semibold)
        }
        .toggleStyle(CheinToggleStyle())
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 56)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinPaper.primary.opacity(hasCert ? 1 : 0), lineWidth: 1.5)
        )
        .animation(CheinMotion.pop, value: hasCert)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: hasCert)
    }

    private func certCell(_ cert: L08Cert, index: Int) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { certPicture(cert) }
            .clipped()
            .overlay {
                if cert.uploading {
                    ZStack {
                        CheinPaper.ground.opacity(0.5)
                        ProgressView().tint(CheinPaper.ink)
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
                        .foregroundStyle(CheinPaper.ink)
                        .frame(width: 22, height: 22)
                        .background(CheinPaper.ground.opacity(0.6), in: Circle())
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
        // Live: a sent application is not cancelled by a step back; its answer still lands (no second send meanwhile).
        if !writing {
            if submitting { token = UUID() }
            submitting = false
        }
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
        if dirty {
            leaveAsk = L08Dialog(
                title: CheinCopy(zh: "放弃修改？", en: "Discard changes?"),
                message: nil,
                confirmTitle: CheinCopy(zh: "放弃", en: "Discard"),
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Keep editing"),
                destructive: true,
                onConfirm: { session.leaveForm() }
            )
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
        // Prototype rule (a sample name); a live merchant account is told by the host status read.
        if data == nil && leaderName.trimmingCharacters(in: .whitespaces) == "商家" {
            say(CheinCopy(zh: "商家账号不能申请主理人", en: "A merchant account can't apply to be a host"))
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
        if data != nil, certs.contains(where: \.failed) {
            failTicks += 1
            say(CheinCopy(zh: "有图片没有上传，请重试或删除", en: "A photo didn't upload. Retry or delete it"))
            return
        }
        submitting = true
        withAnimation(CheinMotion.pop) { submitError = nil }
        finishSubmit()
    }

    /// What the form holds, as sent to `api/club/become-leader`.
    private var hostApplication: L08HostApplication {
        L08HostApplication(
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
    }

    private func finishSubmit() {
        let ticket = token
        if let data {
            let application = hostApplication
            let photos: String = livePhotos ? L08CertRules.joined(certs.map(\.url)) : ""
            let photoSender: L08ClubAdminData? = photos.isEmpty ? nil : admin
            sentCertImages = photoSender == nil ? nil : photos
            writing = true
            Task { @MainActor in
                let result: L08HostApplyResult
                if let photoSender {
                    result = await photoSender.applyHost(application, certImages: photos)
                } else {
                    result = await data.applyHost(application)
                }
                writing = false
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
            say(CheinCopy(zh: "已成为俱乐部主理人", en: "You're now a club host"))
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
        // As club-mine: a market where clubs cannot be created gets no 创建我的俱乐部 (a closed page otherwise).
        if case .loaded(.closed) = await data.createEligibility() { createOpen = false } else { createOpen = true }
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
        submitNoResult = false
        switch result {
        case .accepted(let granted):
            if let granted { allowance = granted }
            successTicks += 1
            withAnimation(CheinMotion.push) { mode = "done" }
            say(CheinCopy(zh: "已成为俱乐部主理人", en: "You're now a club host"))
        case .signedOut:
            failTicks += 1
            signInResume = "normal"
            live = "signed-out"
        case .rejected(let message), .notSent(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) {
                submitError = message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Not submitted") }
                    ?? CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network error. Check your connection and try again")
            }
        case .unknown(let message):
            failTicks += 1
            submitUnknown = true
            withAnimation(CheinMotion.pop) {
                submitError = message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Result not confirmed. Check again later.") }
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

    /// Live: each picked photo gets a tile at once and uploads in order; a failed one offers 重试.
    private func addLiveCerts(_ items: [PhotosPickerItem]) async {
        let ticket = token
        let room: Int = L08CertRules.remaining(certs.count)
        var added: [L08Cert] = []
        for _ in items.prefix(room) {
            added.append(L08Cert(uploading: true, failed: false))
        }
        guard !added.isEmpty else { return }
        certAdds += 1
        withAnimation(CheinMotion.pop) { certs.append(contentsOf: added) }
        for (item, cert) in zip(items.prefix(room), added) {
            let bytes: Data? = try? await item.loadTransferable(type: Data.self)
            guard ticket == token else { return }
            guard let index = certs.firstIndex(where: { (row: L08Cert) -> Bool in row.id == cert.id }) else { continue }
            certs[index].bytes = bytes
            await uploadCert(cert.id, bytes: bytes, ticket: ticket)
        }
    }

    private func uploadCert(_ id: UUID, bytes: Data?, ticket: UUID) async {
        guard let admin else { return }
        guard let bytes, !bytes.isEmpty else {
            markCert(id, url: nil)
            say(CheinCopy(zh: "这张照片读取失败，请换一张", en: "Couldn't read that photo. Try another one"))
            return
        }
        let result: L08CertUploadResult = await admin.uploadHostCert(image: bytes)
        guard ticket == token else { return }
        switch result {
        case .uploaded(let url):
            markCert(id, url: url)
        case .signedOut:
            markCert(id, url: nil)
            say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
        case .rejected(let message):
            markCert(id, url: nil)
            if let message, !message.isEmpty {
                say(L08LiveMap.server(message, english: "This photo can't be used. Try another one"))
            } else {
                say(CheinCopy(zh: "这张照片无法使用，请换一张", en: "This photo can't be used. Try another one"))
            }
        case .failed:
            markCert(id, url: nil)
        }
    }

    /// The answer for one tile: its address, or 上传失败 · 重试.
    private func markCert(_ id: UUID, url: String?) {
        guard let index = certs.firstIndex(where: { (row: L08Cert) -> Bool in row.id == id }) else { return }
        certs[index].uploading = false
        certs[index].url = url
        certs[index].failed = url == nil
        if url == nil { failTicks += 1 }
    }

    private func retry(_ cert: L08Cert) {
        if data != nil {
            guard let index = certs.firstIndex(where: { (row: L08Cert) -> Bool in row.id == cert.id }), !certs[index].uploading else { return }
            certs[index].failed = false
            certs[index].uploading = true
            let ticket = token
            let bytes: Data? = certs[index].bytes
            Task { @MainActor in await uploadCert(cert.id, bytes: bytes, ticket: ticket) }
            return
        }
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
    @State private var submitting: Bool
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
    @State private var signInResume: String?
    @State private var liveStarted = false
    @State private var createdClubID: String?
    /// Live: the last create is unconfirmed (`.unknown`); the inline error opens 我的俱乐部 instead of 重试.
    @State private var createUnknown = false
    /// Live: the create is out; stepping back keeps waiting for its answer instead of dropping it (and a second club).
    @State private var writing = false
    /// Live: the cover / logo this account may upload while creating (nil: the tiles stay hidden), and the upload out.
    @State private var pictures: L08CreatePictures?
    @State private var uploading: String?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }
    private var admin: L08ClubAdminData? { CheinData.resolve(L08ClubAdminData.self) }
    private var shown: String { live ?? state }

    init(state: String) {
        self.state = state
        // forms-1219g kit states (f-empty … f-loading) seed step 3 资料; the live form reaches each by typing.
        let kit = ["f-empty", "f-focused", "f-filled", "f-error", "f-loading"].contains(state)
        let kitFilled = ["f-filled", "f-error", "f-loading"].contains(state)
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "name-taken": 4, "submit-failed": 4][state] ?? (kit ? 3 : 1)
        let past1 = step > 1
        let past2 = (step > 2 || state == "name-taken") && !kit
        let blocked = ["loading", "error", "signed-out", "no-permission", "limit", "redirecting"].contains(state)
        _mode = State(initialValue: state == "success" || state == "review" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _clubType = State(initialValue: past1 ? "兴趣社群" : "")
        _prefs = State(initialValue: past1 ? ["城市定向", "解谜路线"] : [])
        if kit {
            _name = State(initialValue: kitFilled ? "外滩夜行俱乐部" : (state == "f-focused" ? "外滩夜行" : ""))
            _about = State(initialValue: kitFilled ? "每周五晚，从外滩走到老码头" : "")
            _city = State(initialValue: kitFilled ? "上海" : "")
            _cover = State(initialValue: kitFilled ? "fe-night.jpg" : "")
            _logo = State(initialValue: kitFilled ? "club_apply_hero.jpg" : "")
        } else {
            _name = State(initialValue: state == "name-taken" ? "外滩夜行俱乐部" : (past2 || state == "success" || state == "review" ? "北外滩夜走团" : ""))
            _about = State(initialValue: past2 ? "周末夜里一起走一条新路线" : "")
            _city = State(initialValue: state == "name-taken" || state == "success" || state == "review" || state == "submit-failed" ? "上海" : "")
            _cover = State(initialValue: past2 ? "fe-night.jpg" : "")
            _logo = State(initialValue: past2 ? "city-camera.jpg" : "")
        }
        _keywords = State(initialValue: "")
        _style = State(initialValue: "")
        _nameError = State(initialValue: state == "f-error" ? L08ClubCopy.nameTaken : nil)
        _submitting = State(initialValue: state == "f-loading")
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
        case 3:
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            return trimmed.count >= 2 && trimmed.count <= 20 && about.count <= 200 && nameError == nil
        case 4: return !city.trimmingCharacters(in: .whitespaces).isEmpty
        default: return true
        }
    }

    /// Step 3 draws as the kit form (forms-1219g club-create): bottom-docked primary, no progress bar or step count.
    private var kitStep: Bool { mode == "form" && step == 3 }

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
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        primary: L08Strings.retry,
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
                        title: CheinCopy(zh: "登录后创建俱乐部", en: "Sign in to create a club"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                )
            } else if shown == "no-permission" {
                blocked(
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "请先成为俱乐部主理人", en: "Become a club host first"),
                        primary: CheinCopy(zh: "前往申请", en: "Go to apply"),
                        onPrimary: { session.leaveForm(to: CheinLink.to("club-apply")) },
                        secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onSecondary: { session.leaveForm() }
                    )
                )
            } else if shown == "closed" {
                blocked(
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂不能创建俱乐部", en: "Clubs can't be created right now"),
                        primary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onPrimary: { session.leaveForm() }
                    )
                )
            } else if shown == "limit" {
                blocked(
                    L08FmStateBox(
                        symbol: "tray",
                        title: CheinCopy(zh: "已达创建上限", en: "Creation limit reached"),
                        detail: CheinCopy(zh: "每位主理人最多创建 2 个俱乐部", en: "Each host can create up to 2 clubs"),
                        primary: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs"),
                        // Live: no club id here, so the list of the owner's clubs (club-detail without an id is 已失效).
                        onPrimary: { session.leaveForm(to: CheinLink.to(data == nil ? "club-detail" : "club-mine"), state: data == nil ? "owner" : "normal") },
                        secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                        onSecondary: { session.leaveForm() }
                    )
                )
            } else if !recovered && shown == "redirecting" {
                blocked(
                    L08FmStateBox(
                        spinner: true,
                        title: CheinCopy(zh: "正在前往主理人申请", en: "Opening the host application"),
                        detail: CheinCopy(zh: "即将打开申请页", en: "The application opens next")
                    )
                )
            } else {
                wizard
            }
        }
        .l08FormChrome(CheinCopy(zh: "创建俱乐部", en: "Create a club"), guarded: (mode == "form" && step > 1) || (mode != "done" && dirty) || submitting, hidesTitle: true, back: goBack)
        .toolbar {
            if mode == "form" && !kitStep { L08FmStepCount(step: step) }
        }
        .l08FmClearBar(mode == "intro")
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The ground runs under the bars: without it the safe areas showed black bands (club-apply/create states).
        .background { CheinPaper.ground.ignoresSafeArea() }
        .onAppear {
            localize()
            if state == "f-focused" {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    nameFocused = true
                }
            }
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
        .cheinResumesAfterSignIn($signInResume) { live = $0 }
        .l08FmLeave {
            token = UUID()
            submitting = false
            checking = false
            uploading = nil
            // A create that is out keeps its pictures until its answer.
            if !writing { admin?.discardCreateImages() }
        }
        .l08Pop($pop)
        .animation(CheinMotion.push, value: mode)
        .cheinHaptic(.warning, trigger: limitTicks)
        .cheinHaptic(.success, trigger: successTicks)
        .cheinHaptic(.error, trigger: failTicks)
        .overlay {
            L08DragSheet(presented: sheet != nil, scrolls: true, onDismiss: { sheet = nil }) {
                imageSheet(heldSheet)
            }
        }
    }

    private func blocked(_ box: L08FmStateBox) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            box
        }
    }

    // MARK: chrome

    private var wizard: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: mode == "intro" ? 0 : CheinSpace.side) {
                        Color.clear.frame(height: 0).id("l08fm-create-top")
                        if mode == "intro" {
                            intro
                        } else if mode == "done" {
                            done
                        } else {
                            if kitStep {
                                // Step 3 资料 is the forms-1219g kit form: large title + "3 / 4 · …" subtitle, no progress.
                                CheinFormHeader(
                                    questions[2].text(lang),
                                    subtitle: CheinCopy(zh: "3 / 4 · 之后可以在「编辑资料」里修改", en: "3 / 4 · You can change this later in Edit profile").text(lang)
                                )
                                .padding(.bottom, CheinFormMetrics.titleToFirstField - CheinSpace.side)
                                .l08FmRise()
                                .id("q-\(step)")
                            } else {
                                progress
                                L08Text(copy: questions[step - 1], style: .title1, weight: .bold)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.bottom, 2)
                                    .l08FmRise()
                                    .id("q-\(step)")
                            }
                            VStack(alignment: .leading, spacing: kitStep ? CheinFormMetrics.fieldGap : CheinSpace.side) {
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
                .frame(maxHeight: mode == "form" && !kitStep ? formHeight : nil)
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
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            L08FmHero()
                .frame(height: 470)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CheinRadius.l, bottomTrailingRadius: CheinRadius.l, topTrailingRadius: 0, style: .continuous))
                .accessibilityLabel(Text(CheinCopy(zh: "创建俱乐部封面", en: "Create club cover").text(lang)))
            VStack(alignment: .leading, spacing: 6) {
                L08Text(copy: CheinCopy(zh: "召集同好，带大家去走城市主题", en: "Gather like-minded people and lead them through city themes"), style: .body, color: CheinPaper.ink2)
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
                ? (data == nil
                    ? CheinCopy(zh: "已重新提交，等待审核", en: "Resubmitted, awaiting review")
                    : CheinCopy(zh: "已提交，等待审核", en: "Submitted, awaiting review"))
                : CheinCopy(zh: "俱乐部已创建", en: "Club created"),
            detail: CheinCopy(zh: "\(name) · \(city)", en: "\(name) · \(city)"),
            primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"),
            onPrimary: {
                if data != nil {
                    session.toast = nil
                    if let createdClubID {
                        session.open(CheinLink.to("club-detail"), state: "owner", clubID: createdClubID)
                    } else {
                        session.open(CheinLink.to("club-mine"))
                    }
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
        L08FmProgress(step: step)
    }

    // MARK: steps

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            L08FmChoiceList(
                items: L08ClubCopy.types.map { (id: $0.zh, title: $0) },
                isOn: { clubType == $0 },
                onTap: { picked in
                    clubType = clubType == picked ? "" : picked
                    withAnimation(CheinMotion.pop) { typeError = nil }
                }
            )
            .l08FmRise(1)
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
                .foregroundStyle(CheinPaper.ink3)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: prefs.count)
                .padding(.horizontal, 4)
                .padding(.top, -4)
                .accessibilityLabel(Text(CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) of 3").text(lang)))
        } else if step == 3 {
            // Live: the tiles show only where this account may upload (the reviewed club-edit upload, create scope);
            // otherwise they stay hidden and the pictures are set later in 编辑资料.
            if data == nil {
                HStack(alignment: .top, spacing: CheinFormMetrics.fieldGap) {
                    L08FmMediaTile(title: CheinCopy(zh: "封面 · 16:9", en: "Cover · 16:9"), path: cover, label: CheinCopy(zh: "选择俱乐部封面", en: "Choose a club cover")) { openSheet("cover") }
                    L08FmMediaTile(title: CheinCopy(zh: "Logo · 1:1", en: "Logo · 1:1"), path: logo, label: CheinCopy(zh: "选择俱乐部Logo", en: "Choose a club logo")) { openSheet("logo") }
                }
                .l08FmRise(1)
            } else if let pictures, pictures.cover || pictures.logo {
                HStack(alignment: .top, spacing: CheinFormMetrics.fieldGap) {
                    if pictures.cover {
                        L08FmMediaTile(title: CheinCopy(zh: "封面 · 16:9", en: "Cover · 16:9"), path: cover, label: CheinCopy(zh: "选择俱乐部封面", en: "Choose a club cover")) { openSheet("cover") }
                    }
                    if pictures.logo {
                        L08FmMediaTile(title: CheinCopy(zh: "Logo · 1:1", en: "Logo · 1:1"), path: logo, label: CheinCopy(zh: "选择俱乐部Logo", en: "Choose a club logo")) { openSheet("logo") }
                    }
                }
                .l08FmRise(1)
            }
            // FORMS-REVOLUT capsule field: floating label, ⓧ clear, counter, inline error after the first blur.
            CheinTextField(
                CheinCopy(zh: "俱乐部名称", en: "Club name").text(lang),
                text: $name,
                limit: 20,
                rule: CheinFieldRule(required: true, minLength: 2, maxLength: 20, message: L08ClubCopy.minTwo),
                error: nameError?.text(lang),
                focus: $nameFocused
            )
            .onChange(of: name) { _, _ in
                nameError = nil
                nameTaken = false
            }
            .onChange(of: nameFocused) { _, focused in
                if !focused { withAnimation(CheinMotion.pop) { checkName() } }
            }
            .l08FmRise(2)
            CheinTextField(
                CheinCopy(zh: "一句话介绍（选填）", en: "One-line intro (optional)").text(lang),
                text: $about,
                limit: 200,
                multiline: true,
                submitLabel: .done
            )
            .l08FmRise(3)
            // The city is asked once, in step 4 (forms.js): free text like the mini-program, so any city anywhere works.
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
                                .foregroundStyle(CheinPaper.ink)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: 36)
                                .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                                .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(selected ? 0.75 : 0.14), lineWidth: selected ? 1.5 : 0.5))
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

    /// `A.openSheet` 选择封面 / 选择 Logo: a centered 17 pt title, the photo strip (cover tiles 150 wide, logo 90),
    /// and a grey 拍摄 pill with the camera glyph (it hands back home-bg.jpg, as the prototype does).
    @ViewBuilder private func imageSheet(_ kind: String) -> some View {
        if data != nil {
            liveImageSheet(kind)
        } else {
            sampleImageSheet(kind)
        }
    }

    /// Live: the owner's own photo, cropped to 16:9 / 1:1 and uploaded; it is attached when the club is created.
    private func liveImageSheet(_ kind: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: kind == "cover" ? CheinCopy(zh: "选择封面", en: "Choose a cover") : CheinCopy(zh: "选择 Logo", en: "Choose logo"), style: .body, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs / 2)
            L08AdminPhotoPick(title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"), busy: uploading == kind) { (bytes: Data?) in
                Task { @MainActor in await upload(kind: kind, bytes: bytes) }
            }
            .disabled(uploading != nil && uploading != kind)
            .padding(.horizontal, CheinSpace.side)
            L08Text(copy: kind == "cover"
                        ? CheinCopy(zh: "封面会裁成 16:9", en: "The cover is cropped to 16:9")
                        : CheinCopy(zh: "Logo 会裁成正方形", en: "The logo is cropped square"),
                    style: .footnote, color: CheinPaper.ink3)
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.vertical, CheinSpace.side)
    }

    /// A picked photo → cropped upload; the tile shows it once the server took it.
    private func upload(kind: String, bytes: Data?) async {
        guard let admin, uploading == nil else { return }
        guard let bytes, !bytes.isEmpty else {
            failTicks += 1
            say(CheinCopy(zh: "这张照片读取失败，请换一张", en: "Couldn't read that photo. Try another one"))
            return
        }
        let ticket = token
        uploading = kind
        let field: L08ImageField = kind == "cover" ? .cover : .logo
        let result: L08ImageUploadResult = await admin.uploadCreateImage(field: field, image: bytes)
        guard ticket == token else { return }
        uploading = nil
        switch result {
        case .staged(let url):
            withAnimation(CheinMotion.pop) {
                if kind == "cover" { cover = url } else { logo = url }
            }
            sheet = nil
            say(CheinCopy(zh: "已上传", en: "Uploaded"))
        case .underReview:
            sheet = nil
            say(CheinCopy(zh: "图片审核中，通过后才能使用", en: "The image is under review and can be used once approved"))
        case .signedOut:
            failTicks += 1
            say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
        case .unreadable:
            failTicks += 1
            say(CheinCopy(zh: "这张照片无法使用，请换一张", en: "This photo can't be used. Try another one"))
        case .rejected:
            failTicks += 1
            say(CheinCopy(zh: "图片未通过检查，请换一张", en: "The image didn't pass the check. Try another one"))
        case .notSent:
            failTicks += 1
            say(CheinCopy(zh: "没有上传成功，请重试", en: "Upload didn't go through. Please retry"))
        case .unknown:
            failTicks += 1
            sheet = nil
            say(CheinCopy(zh: "上传结果未确认，请稍后再选这张图", en: "Upload not confirmed — pick this picture again later"))
        }
    }

    private func sampleImageSheet(_ kind: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L08Text(copy: kind == "cover" ? CheinCopy(zh: "选择封面", en: "Choose a cover") : CheinCopy(zh: "选择 Logo", en: "Choose logo"), style: .body, weight: .semibold)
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
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(0.14), lineWidth: 0.5))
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
        if name == "外滩夜行" { name = "Bund Night" }
        if about == "每周五晚，从外滩走到老码头" { about = "Every Friday night, from the Bund to Old Dock" }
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
        if !writing {
            token = UUID()
            submitting = false
        }
        if mode == "form" && step > 1 {
            withAnimation(CheinMotion.push) { step -= 1 }
            return
        }
        if mode != "done" && dirty {
            pop = L08Dialog(
                title: CheinCopy(zh: "放弃创建俱乐部？", en: "Discard club creation?"),
                message: CheinCopy(zh: "已填写的信息和上传的图片不会保留。", en: "What you entered and the photos you uploaded won't be kept."),
                confirmTitle: CheinCopy(zh: "放弃", en: "Leave"),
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
        nameError = taken ? L08ClubCopy.nameTaken : nil
    }

    private func advance() {
        guard !submitting else { return }
        if step == 3 { checkName() }
        if !canNext {
            withAnimation(CheinMotion.pop) {
                if step == 1 { typeError = CheinCopy(zh: "请选择俱乐部类型", en: "Choose a club type") }
                if step == 3 && nameError == nil {
                    let trimmed = name.trimmingCharacters(in: .whitespaces)
                    if trimmed.isEmpty {
                        nameError = CheinCopy(zh: "请给俱乐部起个名字", en: "Give your club a name")
                    } else if trimmed.count < 2 {
                        nameError = CheinCopy(zh: "至少 2 个字", en: "At least 2 characters")
                    } else if trimmed.count > 20 {
                        nameError = CheinCopy(zh: "最多 20 个字", en: "At most 20 characters")
                    }
                }
                if step == 3 && city.trimmingCharacters(in: .whitespaces).isEmpty { cityError = CheinCopy(zh: "请选择所在城市", en: "Choose your city") }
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
                    withAnimation(CheinMotion.pop) { nameError = L08LiveMap.server(message, english: "That name is already taken.") }
                    return
                }
                withAnimation(CheinMotion.push) { step = 4 }
            }
            return
        }
        if step == 3 {
            // Fixture: the kit's 1.1 s busy pill (f-loading) before step 4, like the live name check.
            nameFocused = false
            submitting = true
            let ticket = token
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1100))
                guard ticket == token else { return }
                submitting = false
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
            writing = true
            let pictured: L08ClubAdminData? = (cover.isEmpty && logo.isEmpty) ? nil : admin
            Task { @MainActor in
                // With an uploaded cover / logo the create carries them; otherwise the usual create.
                let result: L08CreateResult
                if let pictured {
                    guard let sent: L08CreateResult = await pictured.createClubWithPictures(draft) else {
                        writing = false
                        guard ticket == token else { return }
                        submitting = false
                        picturesGone()
                        return
                    }
                    result = sent
                } else {
                    result = await data.createClub(draft)
                }
                writing = false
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

    /// The uploaded pictures can't be used any more: nothing was sent. The tiles empty, so what the form shows is what goes out.
    private func picturesGone() {
        failTicks += 1
        withAnimation(CheinMotion.pop) {
            cover = ""
            logo = ""
        }
        say(CheinCopy(zh: "图片已失效，请重新添加", en: "The pictures expired. Please add them again"))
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
                let ticket = token
                let offered: L08CreatePictures? = await admin?.createPictures()
                guard ticket == token else { return }
                pictures = offered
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
                // Creation is closed for this build: no 重新检查 that can never pass, only the way back.
                live = "closed"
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
                nameError = message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "That name is already taken.") } ?? taken
                submitError = nameError
                nameTaken = true
            }
        case .signedOut:
            failTicks += 1
            signInResume = "normal"
            live = "signed-out"
        case .rejected(let message), .notSent(let message):
            failTicks += 1
            withAnimation(CheinMotion.pop) {
                submitError = message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Couldn't create the club. Try again.") } ?? L08ClubCopy.hiccup
            }
        case .unknown(let message):
            failTicks += 1
            createUnknown = true
            withAnimation(CheinMotion.pop) {
                submitError = message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Result not confirmed. Check again later.") }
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
    /// 选择城市 is open.
    @State private var cityPicking = false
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
    @State private var nameError: CheinCopy?
    @State private var cityError: CheinCopy?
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
    /// forms-1219g f-empty: the media tiles show their empty ＋ instead of the default club art.
    @State private var blankMedia = false
    /// Live 开放设置 / 入会欢迎语 as last read or confirmed by the server.
    @State private var openSettings: L08OpenSettings
    /// The switch being saved and the value it shows until the answer (it goes back on a failed save).
    @State private var settingBusy: L08OpenSetting?
    @State private var settingDraft: [L08OpenSetting: Bool] = [:]
    /// An unclear answer is being read again / that read failed (the switches wait for 重新读取).
    @State private var settingsReading = false
    @State private var settingsStale = false
    @State private var noteEditing = false
    @State private var noteDraft = ""
    @State private var noteSaving = false
    @State private var noteClearAsk = false
    @State private var noteError: CheinCopy?
    /// 重试退款: the blocker asked about, and the one whose request is out.
    @State private var refundAsk: L08DissolveBlocker?
    @State private var refunding: String?
    @FocusState private var nameFocused: Bool

    init(state: String, live: L08EditLive? = nil, onReload: (() -> Void)? = nil) {
        self.state = state
        self.live = live
        self.onReload = onReload
        _openSettings = State(initialValue: live?.profile.openSettings ?? L08OpenSettings())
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
            // forms-1219g kit states seed the values only; validation, focus and the busy pill are the live form's.
            if ["f-empty", "f-focused", "f-filled", "f-error", "f-loading"].contains(state) {
                let empty = state == "f-empty"
                _name = State(initialValue: empty ? "" : (state == "f-error" ? "外" : club.name.zh))
                _city = State(initialValue: empty ? "" : club.city.zh)
                _keywords = State(initialValue: empty ? "" : "城市探索")
                _styleName = State(initialValue: empty ? "" : "轻松")
                _intro = State(initialValue: empty ? "" : L08ClubCopy.profileIntroShort.zh)
                _logo = State(initialValue: empty ? "" : "club_apply_hero.jpg")
                _cover = State(initialValue: empty ? "" : "fe-night.jpg")
                _blankMedia = State(initialValue: empty)
                _nameError = State(initialValue: state == "f-error" ? L08ClubCopy.minTwo : nil)
            }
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

    /// Revolut rule: 保存修改 is enabled while the fields are valid (an unchanged form still answers 还没有修改).
    private var formValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 2 && trimmed.count <= 20 && nameError == nil && cityError == nil
            && !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

    /// The form (not a state box) is on screen: it carries its own large title, so the bar shows none.
    private var showsForm: Bool {
        recovered || !["loading", "no-permission", "error", "offline", "missing-param", "gate-login", "gate-deny"].contains(state)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
        if !showsForm {
            // Reference club-edit@loading / @error / @no-permission / @offline: the large 编辑资料 title stays.
            L08Text(copy: CheinCopy(zh: "编辑资料", en: "Edit profile"), style: .largeTitle, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                .accessibilityAddTraits(.isHeader)
        }
        Group {
            if !recovered && state == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmDetailSkeleton()
                }
            } else if !recovered && state == "no-permission" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂无编辑权限", en: "No edit permission"),
                        detail: L08RsCopy.membersOnly,
                        primary: CheinCopy(zh: "返回俱乐部", en: "Back to club"),
                        onPrimary: { session.leaveForm() }
                    )
                }
            } else if !recovered && (state == "error" || state == "offline") {
                VStack(alignment: .leading, spacing: 0) {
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
                    L08FmStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                        primary: L08Strings.back,
                        onPrimary: { session.leaveForm() }
                    )
                }
            } else if !recovered && state == "gate-login" {
                VStack(alignment: .leading, spacing: 0) {
                    L08FmStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "请登录后查看俱乐部信息", en: "Sign in to view this club"),
                        primary: L08ClubCopy.logIn,
                        onPrimary: { session.leaveForm(to: CheinLink.to("login")) }
                    )
                }
            } else if !recovered && state == "gate-deny" {
                VStack(alignment: .leading, spacing: 0) {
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
        }
        .l08FormChrome(CheinCopy(zh: "编辑资料", en: "Edit profile"), guarded: dirty && (recovered || !["loading", "no-permission", "error", "offline", "missing-param", "gate-login", "gate-deny"].contains(state)), hidesTitle: true, back: goBack)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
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
            if live == nil && state == "f-loading" {
                // Seed the busy pill once the push-in has settled, so the page fade is never caught mid-way.
                let ticket = token
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    guard ticket == token else { return }
                    saving = true
                }
            }
            if live == nil && state == "f-focused" {
                let ticket = token
                Task { @MainActor in
                    // Parity club-edit@f-focused showed no keyboard: a single 350 ms request could land before the
                    // pushed page finished settling. Ask again once the transition is over.
                    for delay in [350, 550] {
                        try? await Task.sleep(for: .milliseconds(delay))
                        guard ticket == token else { return }
                        nameFocused = true
                    }
                }
            }
        }
        .l08FmLeave {
            token = UUID()
            saving = false
            dissolving = false
            checking = false
            settingBusy = nil
            settingDraft = [:]
            settingsReading = false
            noteSaving = false
            refunding = nil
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
                scrolls: true,
                onDismiss: { sheet = nil }
            ) {
                editSheet(heldSheet)
            }
        }
    }

    // MARK: chrome


    /// `zzzzz-forms-1219g` club-edit on the form kit (FORMS-REVOLUT): large title + club name, two equal media tiles,
    /// capsule fields with floating labels, picker fields, split 关键词 / 风格, kit toggles, dissolve as a red capsule,
    /// and the white 保存修改 docked at the bottom (above the keyboard).
    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                CheinFormHeader(CheinCopy(zh: "编辑资料", en: "Edit profile").text(lang), subtitle: clubName.text(lang))
                    .padding(.bottom, CheinFormMetrics.titleToFirstField - CheinFormMetrics.fieldGap)
                profileSections
                settingsSections
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 2)
            .padding(.bottom, CheinSpace.side)
            .animation(CheinMotion.pop, value: showDraft)
            .animation(CheinMotion.pop, value: saveError)
            .animation(CheinMotion.pop, value: nameError)
            .animation(CheinMotion.pop, value: cityError)
        }
        .scrollDismissesKeyboard(.interactively)
        // While saving the form stays at full brightness but takes no edits (kit f-loading).
        .allowsHitTesting(!saving)
        .cheinFormDock {
            L08ReadyButton(title: CheinCopy(zh: "保存修改", en: "Save changes"), ready: formValid, busy: saving) { save() }
        }
    }

    @ViewBuilder private var profileSections: some View {
        if showDraft {
            draftBanner
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
        HStack(alignment: .top, spacing: CheinFormMetrics.fieldGap) {
            L08FmMediaTile(title: CheinCopy(zh: "头像", en: "Avatar"), path: picturePath(logo, square: true), label: CheinCopy(zh: "更换俱乐部头像", en: "Change club avatar")) { open(.image("logo")) }
            L08FmMediaTile(title: CheinCopy(zh: "封面", en: "Cover"), path: picturePath(cover, square: false), label: CheinCopy(zh: "更换俱乐部封面", en: "Change club cover")) { open(.image("cover")) }
        }
        CheinFormGroupTitle(CheinCopy(zh: "基础信息", en: "Basic info").text(lang))
        CheinTextField(
            CheinCopy(zh: "名称", en: "Name").text(lang),
            text: $name,
            limit: 20,
            rule: CheinFieldRule(required: true, minLength: 2, maxLength: 20, message: L08ClubCopy.minTwo),
            error: nameError?.text(lang),
            focus: $nameFocused
        )
        .onChange(of: name) { _, _ in
            if nameError != nil { withAnimation(CheinMotion.pop) { nameError = nil } }
        }
        // `zzzzz-forms-1219g` club-edit: a picker row 城市 › with the sheet 选择城市 (club-create keeps its own field).
        CheinPickerField(CheinCopy(zh: "城市", en: "City").text(lang), value: L08ClubCities.label(city, lang: lang),
                         error: cityError?.text(lang)) { cityPicking = true }
        .sheet(isPresented: $cityPicking) {
            CheinSearchSheet(title: CheinCopy(zh: "选择城市", en: "Choose a city").text(lang),
                             options: L08ClubCities.options(saved: city, lang: lang),
                             selectedID: city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : city) { option in
                city = option.id
            }
        }
        .onChange(of: city) { _, _ in
            if cityError != nil { withAnimation(CheinMotion.pop) { cityError = nil } }
        }
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            CheinSplitFields {
                CheinTextField(CheinCopy(zh: "关键词", en: "Keyword").text(lang), text: $keywords, compact: true)
                CheinTextField(CheinCopy(zh: "风格", en: "Style").text(lang), text: $styleName, compact: true)
            }
            CheinFieldFooter(helper: CheinCopy(zh: "选填 · 用于俱乐部搜索", en: "Optional · used in club search").text(lang))
        }
        CheinTextField(
            CheinCopy(zh: "俱乐部介绍", en: "Club intro").text(lang),
            text: $intro,
            limit: 200,
            multiline: true,
            submitLabel: .done
        )
    }

    @ViewBuilder private var settingsSections: some View {
        CheinFormGroupTitle(CheinCopy(zh: "定位", en: "Positioning").text(lang))
        CheinPickerField(CheinCopy(zh: "俱乐部类型", en: "Club type").text(lang), value: typeLabel.text(lang)) { open(.type) }
        CheinPickerField(CheinCopy(zh: "活动倾向", en: "Event preferences").text(lang), value: prefsLabel.text(lang)) {
            prefDraft = prefs
            open(.prefs)
        }
        CheinFormGroupTitle(CheinCopy(zh: "会员经营配置", en: "Membership operations settings").text(lang))
        CheinToggleField(CheinCopy(zh: "成员优先报名", en: "Member priority sign-up").text(lang), isOn: $memberFirst)
            .disabled(operationsLocked)
        CheinToggleField(CheinCopy(zh: "入会需要审批", en: "Joining requires approval").text(lang), isOn: $needsReview)
            .disabled(operationsLocked || (live != nil && live?.profile.joinPolicySupported != true))
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            quotaRow
                .disabled(operationsLocked)
                .opacity(operationsLocked ? 0.5 : 1)
            CheinFieldFooter(helper: operationsLocked
                ? "\(currentOperations.text(lang)) · \(CheinCopy(zh: "仅主理人可设置", en: "Only the host can set this").text(lang))"
                : currentOperations.text(lang))
        }
        if live != nil {
            openSettingsSection
        }
        // Live: dissolve is owner-only and needs the governance context (ClubEditDissolveAccess).
        if live == nil || live?.profile.canDissolve == true {
            CheinCapsuleButton(CheinCopy(zh: "解散俱乐部", en: "Disband club").text(lang), kind: .destructive, haptic: .light, action: askDissolve)
                .padding(.top, CheinFormMetrics.fieldGap)
        }
        if saveError && live != nil {
            L08FmInlineErr(
                title: CheinCopy(zh: "保存失败", en: "Save failed"),
                detail: CheinCopy(zh: "网络异常，修改仍保留在本页，请重试", en: "Network error; your changes are kept on this page. Please retry"),
                action: L08Strings.retry,
                onAction: save
            )
            .padding(.horizontal, -CheinSpace.side)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .l08FmRise()
        }
    }

    // MARK: 开放设置 / 入会欢迎语 (live, owner)

    /// The switches the server sent and the welcome note; left out where the owner cannot change them.
    @ViewBuilder private var openSettingsSection: some View {
        let shown: [L08OpenSetting] = openSettings.shownSwitches
        if !shown.isEmpty || openSettings.showsNote {
            CheinFormGroupTitle(CheinCopy(zh: "开放设置", en: "Open settings").text(lang))
            ForEach(shown, id: \.rawValue) { (setting: L08OpenSetting) in
                CheinToggleField(settingTitle(setting).text(lang),
                                 subtitle: settingBusy == setting ? CheinCopy(zh: "保存中…", en: "Saving…").text(lang) : nil,
                                 isOn: settingBinding(setting))
                    .disabled(settingBusy != nil || saving || settingsReading || settingsStale)
            }
            if openSettings.showsNote {
                CheinPickerField(CheinCopy(zh: "入会欢迎语", en: "Welcome note").text(lang), value: noteLabel.text(lang),
                                 helper: openSettings.notePending ? CheinCopy(zh: "保存结果未确认", en: "Save not confirmed").text(lang) : nil) {
                    openNote()
                }
                .disabled(!openSettings.noteWritable || noteSaving || settingsReading || settingsStale)
                .sheet(isPresented: $noteEditing) { noteSheet }
            }
            if settingsStale {
                L08FmInlineErr(
                    title: CheinCopy(zh: "开放设置未读取", en: "Open settings not loaded"),
                    detail: nil,
                    action: L08Strings.reload,
                    busy: settingsReading,
                    onAction: { if let live { Task { @MainActor in await rereadSettings(live) } } }
                )
                .padding(.horizontal, -CheinSpace.side)
            }
        }
    }

    private func settingTitle(_ setting: L08OpenSetting) -> CheinCopy {
        switch setting {
        case .publicVisible: return CheinCopy(zh: "俱乐部公开可见", en: "Club visible to everyone")
        case .memberPost: return CheinCopy(zh: "允许成员发帖", en: "Members can post")
        }
    }

    private var noteLabel: CheinCopy {
        if let note = openSettings.shownNote { return CheinCopy(zh: note, en: note) }
        return CheinCopy(zh: "未设置", en: "Not set")
    }

    private func settingBinding(_ setting: L08OpenSetting) -> Binding<Bool> {
        Binding<Bool>(
            get: { () -> Bool in settingDraft[setting] ?? openSettings.value(setting) ?? false },
            set: { (next: Bool) in changeSetting(setting, to: next) }
        )
    }

    /// One request per tap; the switch shows the new value while saving and goes back unless the server confirmed it.
    private func changeSetting(_ setting: L08OpenSetting, to next: Bool) {
        guard let live, settingBusy == nil, !saving, !settingsReading, !settingsStale,
              let previous = openSettings.value(setting), next != previous else { return }
        settingBusy = setting
        settingDraft[setting] = next
        let ticket = token
        Task { @MainActor in
            let result: L08WriteResult = await live.data.saveOpenSetting(clubID: live.profile.clubID, setting: setting, on: next, previous: previous)
            guard ticket == token else { return }
            settingBusy = nil
            if case .done = result {
                openSettings = openSettings.setting(setting, to: next)
                settingDraft[setting] = nil
                savedTicks += 1
                say(CheinCopy(zh: "已保存", en: "Saved"))
                return
            }
            withAnimation(CheinMotion.pop) { settingDraft[setting] = nil }
            failTicks += 1
            switch result {
            case .done:
                break
            case .signedOut:
                say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
            case .rejected(let message):
                if let message, !message.isEmpty, message != L08LiveFail.forbidden {
                    say(L08LiveMap.server(message, english: "The switch wasn't saved"))
                } else {
                    say(CheinCopy(zh: "开关没有保存成功", en: "The switch wasn't saved"))
                }
            case .notSent:
                say(CheinCopy(zh: "开关没有保存成功，请重试", en: "The switch wasn't saved. Please retry"))
            case .unknown:
                say(CheinCopy(zh: "保存结果未确认，正在重新读取", en: "Save not confirmed — reloading"))
                await rereadSettings(live)
            }
        }
    }

    /// Reads the switches and the note again (after an unclear answer); a failed read keeps them waiting for 重新读取.
    private func rereadSettings(_ live: L08EditLive) async {
        guard !settingsReading else { return }
        let ticket = token
        settingsReading = true
        let load: CheinLoad<L08OpenSettings> = await live.data.openSettings(clubID: live.profile.clubID)
        guard ticket == token else { return }
        settingsReading = false
        if case .loaded(let fresh) = load {
            withAnimation(CheinMotion.pop) {
                openSettings = fresh
                settingsStale = false
            }
        } else {
            withAnimation(CheinMotion.pop) { settingsStale = true }
        }
    }

    private func openNote() {
        guard openSettings.noteWritable, !noteSaving else { return }
        noteDraft = openSettings.welcomeNote ?? ""
        noteError = nil
        noteEditing = true
    }

    /// 入会欢迎语: the system sheet with the text and 保存; clearing a note asks first.
    private var noteSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                CheinFormHeader(CheinCopy(zh: "入会欢迎语", en: "Welcome note").text(lang), subtitle: clubName.text(lang))
                CheinTextField(
                    CheinCopy(zh: "欢迎语", en: "Note").text(lang),
                    text: $noteDraft,
                    limit: L08OpenSettings.noteLimit,
                    error: noteError?.text(lang),
                    multiline: true,
                    submitLabel: .done
                )
                .disabled(noteSaving)
                .onChange(of: noteDraft) { _, _ in
                    if noteError != nil { withAnimation(CheinMotion.pop) { noteError = nil } }
                }
                L08ReadyButton(title: CheinCopy(zh: "保存", en: "Save"),
                               ready: openSettings.noteChanged(noteDraft) && L08OpenSettings.noteFits(noteDraft),
                               busy: noteSaving) { askNoteSave() }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinPaper.ground)
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(noteSaving)
        .confirmationDialog(CheinCopy(zh: "清空入会欢迎语？", en: "Clear the welcome note?").text(lang), isPresented: $noteClearAsk, titleVisibility: .visible) {
            Button(CheinCopy(zh: "清空", en: "Clear").text(lang), role: .destructive) { saveNote() }
            Button(L08Strings.cancel.text(lang), role: .cancel) {}
        }
    }

    private func askNoteSave() {
        guard !noteSaving else { return }
        guard openSettings.noteChanged(noteDraft) else {
            say(CheinCopy(zh: "还没有修改", en: "No changes yet"))
            return
        }
        guard L08OpenSettings.noteFits(noteDraft) else {
            withAnimation(CheinMotion.pop) { noteError = CheinCopy(zh: "最多 200 字", en: "At most 200 characters") }
            failTicks += 1
            return
        }
        if openSettings.clears(noteDraft) {
            noteClearAsk = true
            return
        }
        saveNote()
    }

    private func saveNote() {
        guard let live, !noteSaving, openSettings.noteWritable else { return }
        let text: String = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let previous: String? = openSettings.welcomeNote
        noteSaving = true
        let ticket = token
        Task { @MainActor in
            let result: L08NoteResult = await live.data.saveWelcomeNote(clubID: live.profile.clubID, note: text, previous: previous)
            guard ticket == token else { return }
            noteSaving = false
            switch result {
            case .saved(let saved):
                openSettings = openSettings.note(saved)
                noteEditing = false
                savedTicks += 1
                say(CheinCopy(zh: "已保存", en: "Saved"))
            case .signedOut:
                failTicks += 1
                withAnimation(CheinMotion.pop) { noteError = CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again") }
            case .rejected:
                failTicks += 1
                withAnimation(CheinMotion.pop) { noteError = CheinCopy(zh: "欢迎语没有更新", en: "The welcome note wasn't updated") }
            case .notSent:
                failTicks += 1
                withAnimation(CheinMotion.pop) { noteError = CheinCopy(zh: "没有保存成功，请重试", en: "Not saved. Please retry") }
            case .unknown:
                failTicks += 1
                noteEditing = false
                say(CheinCopy(zh: "保存结果未确认，正在重新读取", en: "Save not confirmed — reloading"))
                await rereadSettings(live)
            }
        }
    }

    /// The club's own logo / cover, or the prototype's d_logo.png / club_cover_default.jpg when it has none.
    private func picturePath(_ value: String, square: Bool) -> String {
        guard value.isEmpty else { return value }
        if blankMedia { return "" }
        // A live club without its own picture gets the default art, never the sample club's photos.
        if live != nil { return square ? "clubs-a/d_logo.png" : "clubs-a/club_cover_default.jpg" }
        let club = L08Data.bund
        return square
            ? (club.logo.isEmpty ? "clubs-a/d_logo.png" : club.logo)
            : (club.cover.isEmpty ? "clubs-a/club_cover_default.jpg" : club.cover)
    }

    private var divider: some View {
        Rectangle()
            .fill(CheinPaper.ink.opacity(0.1))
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
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.xs) { draftActions }
                VStack(alignment: .leading, spacing: CheinRadius.xs) { draftActions }
            }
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
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, 4)
                .frame(minHeight: 36)
                .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(0.14), lineWidth: 0.5))
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08ClubFormsPressStyle())
    }

    /// 成员保留名额: value + the prototype's `.stepper` (8 pt-corner grey segment, two 44 × 32 halves, hairline split).
    /// Title, count and stepper in one capsule; at accessibility sizes the title takes its own line above them.
    private var quotaRow: some View {
        let ax: Bool = typeSize.isAccessibilitySize
        return Group {
            if ax {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    quotaTitle
                    HStack(spacing: CheinRadius.xs) {
                        quotaValue
                        Spacer(minLength: CheinRadius.xs)
                        quotaStepper
                    }
                }
                .padding(.vertical, CheinRadius.s)
            } else {
                HStack(spacing: CheinRadius.xs) {
                    quotaTitle
                        .frame(maxWidth: .infinity, alignment: .leading)
                    quotaValue
                    quotaStepper
                        .padding(.leading, CheinRadius.xs)
                }
            }
        }
        .foregroundStyle(CheinPaper.ink)
        .padding(.leading, CheinFormMetrics.fieldInset)
        .padding(.trailing, 12)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .background(CheinPaper.card, in: ax ? AnyShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)) : AnyShape(Capsule(style: .continuous)))
        .accessibilityElement(children: .contain)
    }

    private var quotaTitle: some View {
        L08Text(copy: CheinCopy(zh: "成员保留名额", en: "Member reserved spots"), style: .body)
    }

    private var quotaValue: some View {
        Text(CheinCopy(zh: "\(quota) 个", en: "\(quota)").text(lang))
            .font(.chein(.subhead))
            .monospacedDigit()
            .foregroundStyle(CheinPaper.ink3)
            .contentTransition(.numericText())
            .animation(CheinMotion.push, value: quota)
    }

    private var quotaStepper: some View {
        HStack(spacing: 0) {
            stepperButton("minus", enabled: quota > 0, label: CheinCopy(zh: "减少", en: "Reduce")) { quota = max(0, quota - 1) }
            Rectangle()
                .fill(CheinPaper.ink.opacity(0.1))
                .frame(width: 0.5, height: 32)
            stepperButton("plus", enabled: quota < 20, label: CheinCopy(zh: "增加", en: "Increase")) { quota = min(20, quota + 1) }
        }
        .background(CheinColor.secondaryFill, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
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
        // Sample texts only: a live club's own values are never replaced (they would be saved in English). The city
        // keeps its Chinese value; `L08ClubCities.label` shows it in the player's language.
        guard lang == .en, live == nil, !localized else { return }
        localized = true
        if name == L08Data.bund.name.zh { name = L08Data.bund.name.en }
        if keywords == "城市探索、解谜" { keywords = "City exploration, puzzles" }
        if keywords == "城市探索" { keywords = "City exploration" }
        if intro == L08ClubCopy.profileIntroShort.zh { intro = L08ClubCopy.profileIntroShort.en }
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
        if saving || settingBusy != nil || noteSaving { return }
        if !dirty {
            say(CheinCopy(zh: "还没有修改", en: "No changes yet"))
            return
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            withAnimation(CheinMotion.pop) { nameError = CheinCopy(zh: "请填写俱乐部名称", en: "Enter a club name") }
            failTicks += 1
            return
        }
        if trimmedName.count < 2 || trimmedName.count > 20 {
            withAnimation(CheinMotion.pop) {
                nameError = trimmedName.count < 2
                    ? CheinCopy(zh: "至少 2 个字", en: "At least 2 characters")
                    : CheinCopy(zh: "最多 20 个字", en: "At most 20 characters")
            }
            failTicks += 1
            return
        }
        if city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            withAnimation(CheinMotion.pop) { cityError = CheinCopy(zh: "请选择所在城市", en: "Choose your city") }
            failTicks += 1
            return
        }
        if intro.count > 200 {
            failTicks += 1
            say(CheinCopy(zh: "俱乐部介绍最多 200 字", en: "The intro can be up to 200 characters"))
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
        // Saved or not confirmed: the form takes no edit and no second save until the fresh read rebuilds it.
        switch result {
        case .done, .unknown: break
        case .signedOut, .rejected, .notSent: saving = false
        }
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
            if let message, !message.isEmpty { say(L08LiveMap.server(message, english: "Couldn't save. Try again")) }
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
            say(CheinCopy(zh: "这张照片读取失败，请换一张", en: "Couldn't read that photo. Try another one"))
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
            say(CheinCopy(zh: "这张照片无法使用，请换一张", en: "This photo can't be used. Try another one"))
        case .rejected:
            failTicks += 1
            say(CheinCopy(zh: "图片未通过检查，请换一张", en: "The image didn't pass the check. Try another one"))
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
        let ticket = token
        blockersLoading = true
        blockersFailed = false
        let load: CheinLoad<[L08DissolveBlocker]> = await live.data.dissolveBlockers(clubID: live.profile.clubID)
        guard ticket == token else { return }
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
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard ticket == token else { return }
            session.open(CheinLink.to(L08DissolveBlocker.handlePage), clubID: live.profile.clubID)
        }
    }

    /// 重试退款 after the system confirmation: one request; the blockers are read again whatever the answer.
    private func retryRefund(_ row: L08DissolveBlocker) {
        guard let live, refunding == nil, let invite = row.refundInviteID else { return }
        refunding = row.id
        let ticket = token
        Task { @MainActor in
            let result: L08RefundRetryResult = await live.data.retryDepositRefund(clubID: live.profile.clubID, inviteID: invite)
            guard ticket == token else { return }
            refunding = nil
            switch result {
            case .sent:
                handledTicks += 1
                say(CheinCopy(zh: "已重新发起退款", en: "Refund requested again"))
            case .signedOut:
                failTicks += 1
                say(CheinCopy(zh: "登录状态已变化，请重新登录", en: "Your sign-in changed. Please sign in again"))
                return
            case .rejected(let message):
                failTicks += 1
                if let message, !message.isEmpty {
                    say(L08LiveMap.server(message, english: "The refund couldn't be retried"))
                } else {
                    say(CheinCopy(zh: "暂时不能重试退款", en: "The refund couldn't be retried"))
                }
            case .notSent:
                failTicks += 1
                say(CheinCopy(zh: "没有发出，请重试", en: "Not sent. Please retry"))
                return
            case .unknown:
                failTicks += 1
                say(CheinCopy(zh: "退款结果未确认，正在重新读取", en: "Refund not confirmed — reloading"))
            }
            await liveLoadBlockers(live)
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
                                style: .footnote, color: CheinPaper.ink3)
                            .padding(.horizontal, CheinSpace.side)
                    } else {
                        L08Text(copy: CheinCopy(zh: "当前账号暂不能上传图片", en: "Image upload isn't available for this account yet"),
                                style: .footnote, color: CheinPaper.ink2)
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
                                        .foregroundStyle(CheinPaper.ink)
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
            .confirmationDialog(
                CheinCopy(zh: "重试退款？", en: "Retry the refund?").text(lang),
                isPresented: Binding<Bool>(get: { () -> Bool in refundAsk != nil }, set: { (shown: Bool) in if !shown { refundAsk = nil } }),
                titleVisibility: .visible,
                presenting: refundAsk
            ) { (row: L08DissolveBlocker) in
                Button(CheinCopy(zh: "重试退款", en: "Retry refund").text(lang)) { retryRefund(row) }
                Button(L08Strings.cancel.text(lang), role: .cancel) {}
            } message: { (row: L08DissolveBlocker) in
                Text(row.title)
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
                .foregroundStyle(CheinPaper.ink3)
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
            // Prototype `dissolve`: one short line under the sheet title (labels, not sentences).
            L08Text(copy: CheinCopy(zh: "逐笔处理后才能解散", en: "Settle each item before dissolving"), style: .footnote, color: CheinPaper.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, -CheinRadius.s)
                .padding(.bottom, CheinSpace.side)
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
                            L08Text(copy: item.1, style: .subhead, color: CheinPaper.ink.opacity(0.7))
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
                            HStack(spacing: CheinRadius.xs) {
                                if live != nil, index < liveRows.count, liveRows[index].refundInviteID != nil {
                                    refundButton(liveRows[index])
                                }
                                handleButton(index: index, title: item.2, row: item.0)
                            }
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
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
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
                .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(0.16)).allowsHitTesting(false))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// Live 解散前待处理 while reading / after a failed read / when nothing blocks.
    @ViewBuilder private var liveBlockerStatus: some View {
        HStack(spacing: CheinRadius.s) {
            if blockersLoading {
                ProgressView().controlSize(.small)
                L08Text(copy: CheinCopy(zh: "正在读取待处理的资金…", en: "Reading pending funds…"), style: .subhead, color: CheinPaper.ink2)
            } else if blockersFailed {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(CheinPaper.ink2)
                L08Text(copy: CheinCopy(zh: "加载失败", en: "Couldn't load"), style: .subhead, color: CheinPaper.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let live {
                    Button {
                        Task { @MainActor in await liveLoadBlockers(live) }
                    } label: {
                        Text(L08Strings.retry.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
            } else {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(CheinColor.success)
                L08Text(copy: CheinCopy(zh: "没有待处理的资金", en: "No pending funds"), style: .subhead, color: CheinPaper.ink2)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .padding(.horizontal, 19)
        .accessibilityElement(children: .combine)
    }

    /// 重试退款 on a deposit blocker: a grey pill that asks first (a money request).
    private func refundButton(_ row: L08DissolveBlocker) -> some View {
        Button {
            guard refunding == nil else { return }
            refundAsk = row
        } label: {
            ZStack {
                Text(CheinCopy(zh: "重试退款", en: "Retry refund").text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(1)
                    .fixedSize()
                    .opacity(refunding == row.id ? 0 : 1)
                if refunding == row.id {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 11.5)
            .frame(minWidth: CheinHit.minimum, minHeight: 30)
            .background(CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08ClubFormsPressStyle())
        .disabled(refunding != nil || blockersLoading)
        .accessibilityLabel(Text(CheinCopy(zh: "重试退款：\(row.title)", en: "Retry refund: \(row.title)").text(lang)))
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
                    .foregroundStyle(CheinPaper.onPrimary)
                    .lineLimit(1)
                    .fixedSize()
                    .opacity(handling.contains(index) ? 0 : 1)
                if handling.contains(index) {
                    ProgressView().controlSize(.small).tint(CheinPaper.onPrimary)
                }
            }
            .padding(.horizontal, 11.5)
            .frame(minWidth: CheinHit.minimum, minHeight: 30)
            .opacity(handling.contains(index) ? 0.6 : 1)
            .background(CheinPaper.primary, in: Capsule())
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
            if let live {
                // The governance page reads the club from `clubId`; without it an owner of several clubs gets another club.
                session.toast = nil
                session.open(CheinLink.to("club-governance"), params: ["clubId": live.profile.clubID])
            } else {
                session.leaveForm(to: CheinLink.to("club-governance"))
            }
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

// MARK: forms-1219g kit states (review host and #Preview)

#Preview("club-create f-empty") { L08Screen(pageID: "club-create", state: "f-empty") }
#Preview("club-create f-focused") { L08Screen(pageID: "club-create", state: "f-focused") }
#Preview("club-create f-filled") { L08Screen(pageID: "club-create", state: "f-filled") }
#Preview("club-create f-error") { L08Screen(pageID: "club-create", state: "f-error") }
#Preview("club-create f-loading") { L08Screen(pageID: "club-create", state: "f-loading") }
#Preview("club-edit f-empty") { L08Screen(pageID: "club-edit", state: "f-empty") }
#Preview("club-edit f-focused") { L08Screen(pageID: "club-edit", state: "f-focused") }
#Preview("club-edit f-filled") { L08Screen(pageID: "club-edit", state: "f-filled") }
#Preview("club-edit f-error") { L08Screen(pageID: "club-edit", state: "f-error") }
#Preview("club-edit f-loading") { L08Screen(pageID: "club-edit", state: "f-loading") }

/// club-edit 城市: the approved form's city list (the same 12 cities as the theme editor, with their short codes).
/// A saved city outside the list stays: it is the first option, selected, until the player picks another one.
enum L08ClubCities {
    static let list: [(CheinCopy, String)] = [
        (CheinCopy(zh: "上海", en: "Shanghai"), "沪"), (CheinCopy(zh: "北京", en: "Beijing"), "京"),
        (CheinCopy(zh: "杭州", en: "Hangzhou"), "浙"), (CheinCopy(zh: "苏州", en: "Suzhou"), "苏"),
        (CheinCopy(zh: "成都", en: "Chengdu"), "川"), (CheinCopy(zh: "广州", en: "Guangzhou"), "粤"),
        (CheinCopy(zh: "深圳", en: "Shenzhen"), "粤"), (CheinCopy(zh: "南京", en: "Nanjing"), "苏"),
        (CheinCopy(zh: "武汉", en: "Wuhan"), "鄂"), (CheinCopy(zh: "西安", en: "Xi’an"), "陕"),
        (CheinCopy(zh: "重庆", en: "Chongqing"), "渝"), (CheinCopy(zh: "厦门", en: "Xiamen"), "闽")
    ]

    /// The options of 选择城市: the list, with a saved city that is not in it first.
    static func options(saved: String, lang: CheinLang) -> [CheinPickerOption] {
        var out: [CheinPickerOption] = list.map { (item: (CheinCopy, String)) -> CheinPickerOption in
            CheinPickerOption(id: item.0.zh, title: item.0.text(lang), code: item.1)
        }
        let own: String = saved.trimmingCharacters(in: .whitespacesAndNewlines)
        if !own.isEmpty, !list.contains(where: { (item: (CheinCopy, String)) -> Bool in item.0.zh == own }) {
            out.insert(CheinPickerOption(id: own, title: own), at: 0)
        }
        return out
    }

    /// The row's value: the city's name in the player's language, a city outside the list as saved, nil when none.
    static func label(_ saved: String, lang: CheinLang) -> String? {
        let own: String = saved.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !own.isEmpty else { return nil }
        return list.first { (item: (CheinCopy, String)) -> Bool in item.0.zh == own }?.0.text(lang) ?? own
    }
}

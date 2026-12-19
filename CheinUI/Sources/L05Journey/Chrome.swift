import SwiftUI
import CheinDesign
import CheinRoute

enum L05Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

struct L05Bridge {
    var open: (String) -> Void
    var back: () -> Void
    var swap: (String) -> Void
    var cityID: String
    var badgeIndex: Int
    var chooseCity: (String) -> Void
    var chooseBadge: (Int) -> Void
    var notice: (CheinCopy) -> Void
    var isRoot: Bool
    /// A frame this lane pushed onto the navigation stack: the system back pops it, so the lane's own back is not drawn.
    var pushed = false
    var canGoBack: Bool { !isRoot || CheinRoute.hasExit }

    static let inactive = L05Bridge(
        open: { _ in },
        back: {},
        swap: { _ in },
        cityID: "sh",
        badgeIndex: 0,
        chooseCity: { _ in },
        chooseBadge: { _ in },
        notice: { _ in },
        isRoot: true
    )
}

private struct L05BridgeKey: EnvironmentKey {
    static let defaultValue = L05Bridge.inactive
}

extension EnvironmentValues {
    var l05: L05Bridge {
        get { self[L05BridgeKey.self] }
        set { self[L05BridgeKey.self] = newValue }
    }
}

struct L05PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L05HitButton<Label: View>: View {
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L05PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L05Text: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L05Back: View {
    var overImage: Bool = false
    var action: () -> Void
    @Environment(\.l05) private var l05

    var body: some View {
        if !l05.pushed {
            CheinBackButton(action: action)
                .background {
                    if overImage {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
        }
    }
}

struct L05Screen<Content: View>: View {
    var title: CheinCopy
    var showsLargeTitle: Bool = true
    var overImage: Bool = false
    var hidesNav: Bool = false
    @ViewBuilder var content: () -> Content
    @Environment(\.l05) private var l05

    private var showsChrome: Bool {
        !hidesNav && (l05.canGoBack || (!showsLargeTitle && !overImage))
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsChrome {
                ZStack {
                    if !showsLargeTitle && !overImage {
                        L05Text(copy: title, style: .title3, weight: .semibold, align: .center)
                            .padding(.horizontal, CheinSpace.rowHeight)
                    }
                    if l05.canGoBack {
                        HStack {
                            L05Back(overImage: overImage) { l05.back() }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.horizontal, CheinRadius.xs)
            }
            if showsLargeTitle {
                L05Text(copy: title, style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinAmbientGround().ignoresSafeArea())
    }
}

struct L05Section: View {
    let title: CheinCopy

    var body: some View {
        L05Text(copy: title, style: .title3, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.xs)
    }
}

struct L05Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
    }
}

struct L05Cell: View {
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    var strong: Bool = false
    var chevron: Bool = false
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let row = HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: title, style: .body, weight: .medium)
                if let subtitle {
                    L05Text(copy: subtitle, style: .subhead, color: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                L05Text(
                    copy: value,
                    style: .subhead,
                    weight: strong ? .semibold : .regular,
                    color: strong ? CheinColor.textPrimary : CheinColor.textTertiary,
                    align: .trailing
                )
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())

        if let action {
            L05HitButton(action: action) { row }
        } else {
            row
        }
    }
}

struct L05CenteredTitle: View {
    let copy: CheinCopy

    var body: some View {
        L05Text(copy: copy, style: .title2, weight: .bold, align: .center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05Pill: View {
    let copy: CheinCopy
    var emphasis: Bool = false

    var body: some View {
        L05Text(
            copy: copy,
            style: .footnote,
            weight: .semibold,
            color: emphasis ? CheinColor.warning : CheinColor.textPrimary,
            align: .center
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .background(
            emphasis ? CheinColor.warning.opacity(0.18) : CheinColor.secondaryFill,
            in: Capsule()
        )
    }
}

struct L05Symbol: View {
    let name: String
    var tone: Color = CheinColor.textPrimary
    var filled: Bool = true

    var body: some View {
        Image(systemName: name)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(tone)
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .background {
                if filled {
                    Circle().fill(CheinColor.surface)
                }
            }
    }
}

struct L05Status: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    var boxed: Bool = false
    var busy: Bool = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L05Symbol(name: symbol)
            L05Text(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L05Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
            }
            if let actionTitle, let action {
                Group {
                    if busy {
                        L05BusyButton(title: actionTitle, action: action)
                    } else {
                        CheinButton(actionTitle.text(lang), action: action)
                    }
                }
                .frame(maxWidth: CheinSpace.rowHeight * 4)
            }
        }
        .padding(CheinSpace.side + CheinRadius.xs)
        .frame(maxWidth: .infinity)
        .background {
            if boxed {
                CheinRadius.continuous(CheinRadius.card)
                    .stroke(CheinColor.textTertiary.opacity(0.45), lineWidth: 0.5)
            }
        }
        .padding(.horizontal, boxed ? CheinSpace.side : 0)
        .padding(.top, boxed ? CheinSpace.sectionTop : 0)
        .frame(minHeight: boxed ? 0 : CheinSpace.rowHeight * 8)
    }
}

struct L05GroupLabel: View {
    let title: CheinCopy

    var body: some View {
        L05Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05BlockTitle: View {
    let title: CheinCopy
    var top: CGFloat = CheinSpace.titleToContent

    var body: some View {
        L05Text(copy: title, style: .body, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05FillTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { item, title in
                Button {
                    index = item
                    taps += 1
                } label: {
                    L05Text(
                        copy: title,
                        style: .subhead,
                        weight: index == item ? .bold : .semibold,
                        color: index == item ? CheinColor.textPrimary : CheinColor.textTertiary,
                        align: .center
                    )
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .overlay(alignment: .bottom) {
                        if index == item {
                            Capsule()
                                .fill(CheinColor.textPrimary)
                                .frame(width: CheinSpace.hit - CheinRadius.xs, height: 3)
                        }
                    }
                }
                .buttonStyle(L05PressStyle())
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(0.45))
                .frame(height: 0.5)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L05BusyButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var compact = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var spinning = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        Button {
            guard !spinning else { return }
            taps += 1
            spinning = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                spinning = false
                done += 1
                action()
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if spinning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinSpace.hit : CheinSpace.cta)
            .padding(.horizontal, compact ? CheinSpace.cta / 2 : CheinSpace.side)
            .background(
                kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill,
                in: Capsule()
            )
        }
        .buttonStyle(L05PressStyle())
        .disabled(spinning)
        .cheinHaptic(.medium, trigger: taps)
        .cheinHaptic(.success, trigger: done)
    }
}

struct L05Skeleton: View {
    var rows: Int = 4

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                Circle().fill(CheinColor.surface).frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.side)
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.side)
                }
                Spacer()
            }
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
    }
}

struct L05CTA<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: CheinRadius.xs) { content() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity)
            .background(CheinColor.ground)
    }
}

struct L05LinkButton: View {
    let title: CheinCopy
    var danger: Bool = false
    var action: () -> Void

    var body: some View {
        L05HitButton(action: action) {
            L05Text(
                copy: title,
                style: .body,
                weight: .semibold,
                color: danger ? CheinColor.destructive : CheinColor.textSecondary,
                align: .center
            )
            .padding(.horizontal, CheinRadius.xs)
            .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
    }
}

struct L05DestructiveButton: View {
    let title: String
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L05PressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L05Ask: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let go: () -> Void
}

struct L05AskCard: View {
    let ask: L05Ask
    var dismiss: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if ask.destructive {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.warning)
                    .frame(maxWidth: .infinity)
            }
            L05Text(copy: ask.title, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            if let message = ask.message {
                L05Text(copy: message, style: .subhead, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity)
            }
            if ask.destructive {
                L05DestructiveButton(title: ask.confirm.text(lang)) {
                    dismiss()
                    ask.go()
                }
            } else {
                CheinButton(ask.confirm.text(lang)) {
                    dismiss()
                    ask.go()
                }
            }
            CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) {
                dismiss()
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
    }
}

struct L05ShareAction: Identifiable {
    let id: String
    let label: CheinCopy
    let outcome: CheinCopy
    let symbol: String
}

enum L05Share {
    static let actions: [L05ShareAction] = [
        L05ShareAction(id: "wechat", label: CheinCopy(zh: "微信好友", en: "WeChat friends"), outcome: CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), symbol: "bubble.left"),
        L05ShareAction(id: "moments", label: CheinCopy(zh: "朋友圈", en: "Moments"), outcome: CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"), symbol: "sparkles"),
        L05ShareAction(id: "link", label: CheinCopy(zh: "复制链接", en: "Copy link"), outcome: CheinCopy(zh: "已复制链接", en: "Link copied"), symbol: "link"),
        L05ShareAction(id: "poster", label: CheinCopy(zh: "生成海报", en: "Create poster"), outcome: CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Press and hold to save"), symbol: "photo"),
        L05ShareAction(id: "save", label: CheinCopy(zh: "保存图片", en: "Save image"), outcome: CheinCopy(zh: "已保存到相册", en: "Saved to Photos"), symbol: "arrow.down")
    ]
}

struct L05ShareSheet: View {
    var onOutcome: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(L05Share.actions) { item in
                        L05HitButton {
                            dismissSheet()
                            onOutcome(item.outcome)
                        } label: {
                            VStack(spacing: CheinRadius.xs) {
                                Image(systemName: item.symbol)
                                    .font(.chein(.title3, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                L05Text(copy: item.label, style: .caption, color: CheinColor.textSecondary, align: .center)
                                    .frame(width: CheinSpace.rowHeight + CheinSpace.side)
                            }
                            .frame(minHeight: CheinSpace.hit)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

struct L05Cover: Identifiable, Equatable {
    let token = UUID()
    var kind: String
    var full: Bool
    var title: CheinCopy?
    var id: UUID { token }
}

private struct L05DismissSheetKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var l05DismissSheet: () -> Void {
        get { self[L05DismissSheetKey.self] }
        set { self[L05DismissSheetKey.self] = newValue }
    }
}

struct L05SheetStack<Content: View>: View {
    @Binding var covers: [L05Cover]
    @ViewBuilder var content: (L05Cover) -> Content

    var body: some View {
        ZStack {
            ForEach(covers) { cover in
                L05DragSheet(
                    full: cover.full,
                    title: cover.title,
                    controls: cover.kind == "memory" ? .close : .none,
                    behind: cover.id != covers.last?.id,
                    onDismiss: { covers.removeAll { $0.id == cover.id } }
                ) {
                    content(cover)
                }
            }
        }
    }
}

enum L05SheetControls {
    case none, close, closeAndDone
}

struct L05SheetHeader: View {
    let title: CheinCopy
    var showsDone = false
    var onDone: (() -> Void)? = nil
    @Environment(\.l05DismissSheet) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinGlassClose(action: dismiss)
            L05Text(copy: title, style: .body, weight: .semibold, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                .accessibilityAddTraits(.isHeader)
            if showsDone || onDone != nil {
                Button(action: onDone ?? dismiss) {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .background(CheinColor.accent, in: Circle())
                        .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
            } else {
                Color.clear.frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
    }
}

struct L05DragSheet<Content: View>: View {
    var full: Bool
    var title: CheinCopy?
    var controls: L05SheetControls = .none
    var behind: Bool
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @State private var material = false
    @State private var drag: CGFloat = 0
    @State private var armed = false
    @State private var dismisses = 0
    @State private var snapIn = false
    @State private var snapGave = false
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let travel = max(geo.size.height, 1)
            let limit = full ? travel - CheinSpace.sectionTop - CheinSpace.titleToContent : travel * 0.62
            ZStack(alignment: .bottom) {
                if !behind {
                    CheinColor.settingsGround
                        .opacity(shown ? 0.5 * max(0, 1 - max(0, drag) / travel) : 0)
                        .ignoresSafeArea()
                        .allowsHitTesting(shown)
                        .onTapGesture { dismiss() }
                }
                VStack(spacing: 0) {
                    VStack(spacing: CheinRadius.xs) {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs / 2)
                            .padding(.top, CheinRadius.s)
                        if let title {
                            if controls == .none {
                                L05Text(copy: title, style: .body, weight: .semibold, align: .center)
                                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                            } else {
                                L05SheetHeader(title: title, showsDone: controls == .closeAndDone)
                                    .padding(.top, CheinRadius.s)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .contentShape(Rectangle())
                    .gesture(dragGesture(travel: travel))
                    content()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .frame(maxWidth: .infinity, maxHeight: limit, alignment: .top)
                .background {
                    ZStack {
                        CheinRadius.continuous(CheinRadius.sheet)
                            .fill(CheinColor.surface.opacity(material ? 0.72 : 0))
                        CheinRadius.continuous(CheinRadius.sheet)
                            .fill(.ultraThinMaterial)
                            .opacity(material ? 1 : 0)
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, full ? 0 : CheinRadius.xs)
                .padding(.bottom, full ? 0 : CheinRadius.xs)
                .offset(y: (shown ? drag : travel) + (behind ? -CheinRadius.xs : 0))
                .scaleEffect(behind ? 0.92 : 1, anchor: .bottom)
                .brightness(behind ? -0.2 : 0)
                .animation(CheinMotion.sheet, value: behind)
                .allowsHitTesting(!behind)
            }
            .onAppear {
                withAnimation(CheinMotion.sheet) { shown = true }
                withAnimation(CheinMotion.glass) { material = true }
            }
        }
        .ignoresSafeArea()
        .environment(\.l05DismissSheet, { dismiss() })
        .cheinHaptic(.light, trigger: dismisses)
    }

    private func dragGesture(travel: CGFloat) -> some Gesture {
        let cap = max(travel, 1)
        return DragGesture(minimumDistance: 6, coordinateSpace: .local)
            .onChanged { value in
                if !armed {
                    guard value.startLocation.y < CheinSpace.rowHeight * 2 else { return }
                    armed = true
                }
                dismissTask?.cancel()
                let raw = value.translation.height
                let inside = raw > cap * 0.5
                if inside && !snapIn {
                    snapIn = true
                    snapGave = true
                    dismisses += 1
                } else if !inside {
                    snapIn = false
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    shown = true
                    drag = L05Feel.resist(raw, range: 0...cap)
                }
            }
            .onEnded { value in
                let was = armed
                armed = false
                guard was else { return }
                snapIn = false
                let projected = value.predictedEndTranslation.height
                let velocity = value.velocity.height
                if projected > cap * 0.5 {
                    let tick = !snapGave
                    snapGave = false
                    dismiss(velocity: velocity, tick: tick)
                } else {
                    snapGave = false
                    withAnimation(L05Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)) { drag = 0 }
                }
            }
    }

    private func dismiss(velocity: CGFloat = 0, tick: Bool = true) {
        dismissTask?.cancel()
        if tick { dismisses += 1 }
        let curve: Animation = velocity == 0 ? CheinMotion.sheet : L05Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
        withAnimation(curve) {
            shown = false
            drag = 0
        }
        withAnimation(CheinMotion.glass) { material = false }
        dismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}

struct L05SheetClose: View {
    var title: CheinCopy
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinButton(title.text(lang), kind: .secondary) { dismissSheet() }
    }
}

struct L05ToastOverlay: ViewModifier {
    @Binding var message: CheinCopy?
    @Environment(\.cheinLang) private var lang
    @State private var tick = 0

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    Button {
                        self.message = nil
                    } label: {
                        Text(message.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(L05PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .cheinHaptic(.success, trigger: tick)
                    .onAppear { tick += 1 }
                }
            }
            .animation(CheinMotion.glass, value: message?.zh)
    }
}

extension View {
    func l05Toast(_ message: Binding<CheinCopy?>) -> some View {
        modifier(L05ToastOverlay(message: message))
    }

    @ViewBuilder
    func l05Detent(full: Bool) -> some View {
        #if os(iOS)
        self.presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
        #else
        self
        #endif
    }

    func l05AskOverlay(_ ask: Binding<L05Ask?>) -> some View {
        overlay {
            if let item = ask.wrappedValue {
                ZStack {
                    CheinColor.settingsGround.opacity(0.72).ignoresSafeArea()
                    L05AskCard(ask: item) { ask.wrappedValue = nil }
                }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: ask.wrappedValue?.id)
    }
}

/// Proto `.banner` / `.§msg`. Destructive is `.err`; pass `CheinColor.warning` for the plain banner.
struct L05NoteBanner: View {
    let copy: CheinCopy
    var tone: Color = CheinColor.destructive

    var body: some View {
        L05Text(copy: copy, style: .footnote, color: tone)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.s)
            .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

enum L05Tone {
    static func color(_ index: Int) -> Color {
        switch index % 4 {
        case 0: CheinColor.destructive
        case 1: CheinColor.success
        case 2: CheinColor.accent
        default: CheinColor.warning
        }
    }
}

enum L05Format {
    static func hours(_ minutes: Int, _ lang: CheinLang) -> String {
        let hours = minutes / 60
        let remain = minutes % 60
        if lang == .en {
            return [hours > 0 ? "\(hours) h" : nil, remain > 0 ? "\(remain) min" : nil]
                .compactMap { $0 }
                .joined(separator: " ")
        }
        return [hours > 0 ? "\(hours) 小时" : nil, remain > 0 ? "\(remain) 分" : nil]
            .compactMap { $0 }
            .joined(separator: " ")
    }

    static func routeLine(_ route: L05Route, _ lang: CheinLang) -> String {
        let trees = route.stops.count
        if lang == .en {
            let treeWord = trees == 1 ? "tree" : "trees"
            var line = "Walk \(route.kilometers) km · about \(hours(route.minutes, lang)) · \(trees) \(treeWord)"
            if !route.paid.isEmpty {
                let paidWord = route.paid.count == 1 ? "stop" : "stops"
                line += " · \(route.paid.count) paid \(paidWord)"
            }
            return line
        }
        var line = "走路 \(route.kilometers) 公里 · 约 \(hours(route.minutes, lang)) · \(trees) 棵树"
        if !route.paid.isEmpty {
            line += " · 含 \(route.paid.count) 处收费"
        }
        return line
    }

    static func prefix(_ copy: CheinCopy, _ lang: CheinLang, count: Int = 20) -> String {
        String(copy.text(lang).prefix(count))
    }
}

enum L05Outside {
    static func title(_ id: String) -> CheinCopy {
        switch id {
        case "login": CheinCopy(zh: "登录", en: "Log in")
        case "home": CheinCopy(zh: "首页", en: "Home")
        case "friend-profile": CheinCopy(zh: "主页", en: "Profile")
        case "play-session": CheinCopy(zh: "游玩", en: "Play")
        case "withdraw-history": CheinCopy(zh: "提现记录", en: "Withdrawal history")
        case "market": CheinCopy(zh: "通行证", en: "Pass")
        case "template-detail": CheinCopy(zh: "玩法", en: "Games")
        case "xmas-hunt": CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt")
        case "roam-start": CheinCopy(zh: "开始漫游", en: "Start roaming")
        case "poi-detail": CheinCopy(zh: "据点详情", en: "Stronghold details")
        default: CheinCopy(zh: id, en: id)
        }
    }
}

extension L05Status {
    /// Trailing-closure form used by the journey pages: `L05Status(symbol:title:actionTitle:busy:) { … }`.
    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, actionTitle: CheinCopy? = nil, boxed: Bool = false, busy: Bool = false, _ action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.action = action
        self.boxed = boxed
        self.busy = busy
    }
}

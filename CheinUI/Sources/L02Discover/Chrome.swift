import SwiftUI
import CheinDesign
import CheinRoute

struct L02PressStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L02Rise: ViewModifier {
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinSpace.side)
            .onAppear { withAnimation(CheinMotion.push) { settled = true } }
    }
}

struct L02Bob: ViewModifier {
    @State private var down = false

    func body(content: Content) -> some View {
        content
            .offset(y: down ? CheinSpace.cardGap / 2 : 0)
            .animation(CheinMotion.push.repeatForever(autoreverses: true), value: down)
            .onAppear { down = true }
    }
}

extension View {
    func l02Rise() -> some View { modifier(L02Rise()) }
    func l02Bob() -> some View { modifier(L02Bob()) }
}

struct L02IconButton: View {
    let system: String
    let label: CheinCopy
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L02TextButton: View {
    let title: String
    var role: Font.Weight = .semibold
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: role))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
                .l02Wrap()
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L02Pill: View {
    let title: String
    var filled = true
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(filled ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .l02Wrap()
                .background(filled ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L02ChipButton: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        // `.chips button`: 36-pt capsule, 16-pt sides, 500/15 (600 when selected), .5 hairline on the unselected chip;
        // the 44-pt hit target is kept by the transparent vertical padding around it.
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                .background(isOn ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .overlay {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(isOn ? 0 : 0.14), lineWidth: 0.5)
                }
                .padding(.vertical, CheinRadius.xs / 2)
                .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// A symbol in a small part of the lane (state box, teardrop, meta line, halo tile): `mappin` draws the kit's drop pin
/// (`CheinPin`, the approved `I('pin')`) at the size of the text style; every other name stays the SF symbol.
struct L02Glyph: View {
    let symbol: String
    let style: CheinTextStyle
    var weight: Font.Weight? = nil

    init(_ symbol: String, _ style: CheinTextStyle, weight: Font.Weight? = nil) {
        self.symbol = symbol
        self.style = style
        self.weight = weight
    }

    var body: some View {
        if symbol == "mappin" {
            CheinPin(style: style)
        } else {
            Image(systemName: symbol)
                .font(.chein(style, weight: weight))
        }
    }
}

struct L02StateBox: View {
    let title: String
    var detail: String?
    var symbol: String?
    var action: (() -> Void)?
    var actionTitle: String?
    var primary = true

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if let symbol {
                L02Glyph(symbol, .title2)
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            if let action, let actionTitle {
                if primary {
                    CheinButton(actionTitle, action: action)
                } else {
                    CheinButton(actionTitle, kind: .secondary, action: action)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
    }
}

struct L02Skeleton: View {
    var tall = false

    var body: some View {
        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity)
            .frame(minHeight: tall ? CheinSpace.rowHeight * 3 : CheinSpace.rowHeight)
    }
}

struct L02Banner: View {
    let text: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.warning)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                L02TextButton(title: actionTitle, action: action)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L02ToastBar: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .l02Wrap()
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L02UndoBar: View {
    let message: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            Text(message)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02Pill(title: L02Copy.undo.text(lang), filled: true, haptic: .light, action: undo)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .environment(\.cheinLang, lang)
    }

    @Environment(\.cheinLang) private var lang
}

struct L02RefreshPill: View {
    let text: String
    @State private var spin = false

    var body: some View {
        HStack {
            Spacer(minLength: CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap / 2) {
                ZStack {
                    Circle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                    Circle()
                        .fill(CheinColor.textSecondary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .offset(y: -CheinRadius.xs)
                        .rotationEffect(.degrees(spin ? 360 : 0))
                        .animation(CheinMotion.push.repeatForever(autoreverses: false), value: spin)
                }
                .onAppear { spin = true }
                .accessibilityHidden(true)
                Text(text)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            Spacer(minLength: CheinSpace.side)
        }
    }
}

struct L02FillTabs: View {
    let titles: [String]
    @Binding var selection: Int
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    Button {
                        taps += 1
                        selection = index
                    } label: {
                        Text(title)
                            .font(.chein(.subhead, weight: selection == index ? .bold : .semibold))
                            .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .l02Wrap()
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .overlay(alignment: .bottom) {
                                Capsule()
                                    .fill(selection == index ? CheinColor.primaryFill : Color.clear)
                                    .frame(width: CheinSpace.sectionTop + CheinSpace.cardGap, height: CheinRadius.xs / 2)
                            }
                    }
                    .buttonStyle(L02PressStyle())
                }
            }
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: 1)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L02Flow: Layout {
    var spacing: CGFloat = CheinSpace.cardGap

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + spacing + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += (x > 0 ? spacing : 0) + size.width
        }
        return CGSize(width: proposal.width ?? x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + spacing + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            if x > bounds.minX { x += spacing }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            x += size.width
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct L02SharePanel: View {
    let onClose: () -> Void
    let onPick: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        CheinSheetHost(onClose: onClose) {
            VStack(spacing: CheinSpace.cardGap) {
                Text(L02Copy.share.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityAddTraits(.isHeader)
                if !CheinData.samplesAllowed {
                    // Release and live sessions: the system share sheet and a real copy; the toast-only rows stay in previews.
                    let name = CheinCopy(zh: "城瘾", en: "Chein").text(lang)
                    CheinShareTargets(title: name, text: name, link: CheinShareLink.link()) {
                        onPick(CheinShareTargets.copied)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    row(L02Copy.wechat, L02Copy.sentWechat, "bubble.left")
                    row(L02Copy.moments, L02Copy.sentMoments, "sparkles")
                    row(L02Copy.copyLink, L02Copy.linkCopied, "link")
                    row(L02Copy.poster, L02Copy.posterMade, "photo")
                    row(L02Copy.saveImage, L02Copy.savedPhotos, "arrow.down")
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func row(_ title: CheinCopy, _ outcome: CheinCopy, _ icon: String) -> some View {
        Button {
            taps += 1
            onPick(outcome)
        } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: icon)
                    .font(.chein(.body))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L02Cover<Content: View>: View {
    let title: String
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        CheinSheetHost(kind: .tall, onClose: onClose) {
            CheinTallSheet(title: title) { content() }
        }
    }
}

struct L02ConfirmCard: View {
    let title: String
    let message: String
    let confirm: String
    var cancel: String?
    var danger = false
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        CheinAlertHost(
            title,
            message: message,
            actions: [CheinPopupAction(confirm, role: danger ? .destructive : .standard, action: onConfirm)],
            cancel: cancel,
            showsCancel: cancel != nil,
            onClose: onCancel
        )
    }
}

struct L02SwipeRow<Content: View>: View {
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0

    private var reveal: CGFloat { CheinSpace.rowHeight * 2 }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: commit) {
                Text(L02Copy.delete.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.swipeDelete, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L02PressStyle())
            .padding(.trailing, CheinSpace.side)
            content()
                .offset(x: min(0, offset))
                .gesture(
                    DragGesture(minimumDistance: CheinSpace.side)
                        .onChanged { value in
                            var tx = Transaction()
                            tx.disablesAnimations = true
                            withTransaction(tx) { offset = min(0, value.translation.width) }
                        }
                        .onEnded { value in
                            if value.translation.width < -reveal / 2 {
                                commit()
                            } else {
                                withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                            }
                        }
                )
        }
    }

    private func commit() {
        withAnimation(CheinMotion.swipeBackFinish) { offset = -reveal }
        onDelete()
    }
}

struct L02Menu: View {
    let title: String
    let rows: [(String, Bool, () -> Void)]
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinActionsHost(
            title,
            actions: rows.map { CheinPopupAction($0.0, role: $0.1 ? .destructive : .standard, action: $0.2) },
            cancel: L02Copy.cancel.text(lang),
            onClose: onClose
        )
    }
}

struct L02AddressPanel: View {
    let name: String
    let address: String
    let onClose: () -> Void
    let onOutcome: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    /// Asked once when the panel appears; the review pictures show all three rows of the HTML.
    @State private var apps: [CheinMapApp] = [.apple]

    var body: some View {
        L02Cover(title: name, onClose: onClose) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                // The drawn map is sample art with fixed street names: never under a real address.
                if CheinData.samplesAllowed { drawnMap }
                Text(address)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                ForEach(apps, id: \.self) { app in
                    CheinRow(app.title.text(lang)) { open(app) }
                }
                if let text = CheinMapApp.usable(address) {
                    CheinRow(CheinCopy(zh: "复制地址", en: "Copy address").text(lang)) {
                        // The address shown above, written before the message says it was copied.
                        CheinShareTargets.copy(text)
                        onOutcome(CheinCopy(zh: "地址已复制", en: "Address copied"))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .onAppear { apps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed() }
    }

    private var drawnMap: some View {
        ZStack {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    mapLabel(CheinCopy(zh: "北京西路", en: "West Beijing Road"))
                    Spacer(minLength: CheinSpace.side)
                    mapLabel(CheinCopy(zh: "苏州河", en: "Suzhou Creek"))
                }
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    mapLabel(CheinCopy(zh: "延安中路", en: "Yan'an Middle Road"))
                    Spacer(minLength: CheinSpace.side)
                    mapLabel(CheinCopy(zh: "黄浦江", en: "Huangpu River"))
                }
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    mapLabel(CheinCopy(zh: "复兴公园", en: "Fuxing Park"))
                    Spacer(minLength: CheinSpace.side)
                    mapLabel(CheinCopy(zh: "人民路", en: "Renmin Road"))
                }
                mapLabel(CheinCopy(zh: "淮海中路", en: "Huaihai Middle Road"))
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            CheinPin(style: .title2)
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func open(_ app: CheinMapApp) {
        Task { @MainActor in
            guard await !app.open(name: name, address: address) else { return }
            onOutcome(app.failure)
        }
    }

    private func mapLabel(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .l02Wrap()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The 12-20 state references' icon (proto.js `ui.*` box): a 64 pt raised tile with a hairline edge and a drop
/// shadow inside two faint rings. State boxes using it draw no card.
struct L02HaloTile: View {
    let symbol: String
    private static let tile: CGFloat = 64
    private static let inner: CGFloat = 104
    private static let outer: CGFloat = 148

    var body: some View {
        L02Glyph(symbol, .title3, weight: .semibold)
            .symbolVariant(.fill)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: Self.tile, height: Self.tile)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.sheet], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 12, y: 8)
            .background {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.07), lineWidth: 1)
                        .frame(width: Self.inner, height: Self.inner)
                    Circle().stroke(Color.white.opacity(0.035), lineWidth: 1)
                        .frame(width: Self.outer, height: Self.outer)
                }
                .allowsHitTesting(false)
            }
            .padding(.bottom, CheinRadius.xs)
            .accessibilityHidden(true)
    }
}

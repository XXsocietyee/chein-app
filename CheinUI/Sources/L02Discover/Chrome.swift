import SwiftUI
import CheinDesign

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

struct L02LargeTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if let subtitle {
                Text(subtitle)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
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
                Image(systemName: symbol)
                    .font(.chein(.title2))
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
        L02Cover(title: L02Copy.share.text(lang), onClose: onClose) {
            VStack(spacing: CheinSpace.cardGap) {
                row(L02Copy.wechat, L02Copy.sentWechat, "bubble.left")
                row(L02Copy.moments, L02Copy.sentMoments, "sparkles")
                row(L02Copy.copyLink, L02Copy.linkCopied, "link")
                row(L02Copy.poster, L02Copy.posterMade, "photo")
                row(L02Copy.saveImage, L02Copy.savedPhotos, "arrow.down")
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
    var confirm: (() -> Void)?
    var confirmReady = false
    var missing = ""
    var covered = false
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var drag: CGFloat = 0
    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            let travel = max(drag, 0)
            let scrim = (shown ? 1 : 0) * max(0, 1 - travel / height)
            ZStack(alignment: .bottom) {
                CheinColor.ground.opacity(0.45 * scrim)
                    .ignoresSafeArea()
                    .onTapGesture { dismiss(height) }
                VStack(alignment: .leading, spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop + CheinSpace.cardGap, height: CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(pull(height))
                        .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang)))
                    HStack(spacing: CheinSpace.side) {
                        CheinGlassClose { dismiss(height) }
                            .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                        Spacer(minLength: CheinSpace.side)
                        Text(title)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                            .multilineTextAlignment(.center)
                            .gesture(pull(height))
                        Spacer(minLength: CheinSpace.side)
                        if let confirm {
                            CheinFormConfirm(isComplete: confirmReady, missing: missing, action: confirm)
                        } else {
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    ScrollView { content() }
                }
                .frame(maxWidth: .infinity, maxHeight: height, alignment: .top)
                .background {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(shown ? 1 : 0)
                        .animation(CheinMotion.glass, value: shown)
                }
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .offset(y: shown ? travel : height)
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .animation(CheinMotion.sheet, value: covered)
            }
            .onAppear { withAnimation(CheinMotion.sheet) { shown = true } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(!covered)
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinSpace.cardGap / 2)
            .onChanged { value in
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    dragging = true
                    let raw = value.translation.height
                    drag = raw < 0 ? raw / 3 : raw
                }
            }
            .onEnded { value in
                dragging = false
                let projected = value.predictedEndTranslation.height
                if projected > height * 0.5 {
                    dismiss(height)
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func dismiss(_ height: CGFloat) {
        dragging = false
        withAnimation(CheinMotion.sheet) {
            shown = false
            drag = height
        }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat)
            onClose()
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
    @State private var shown = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(shown ? 1 : 0)
                .ignoresSafeArea()
                .animation(CheinMotion.glass, value: shown)
                .onTapGesture { onCancel() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(message)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                CheinButton(confirm, haptic: danger ? .warning : .medium, action: onConfirm)
                if let cancel {
                    CheinButton(cancel, kind: .secondary, haptic: .light, action: onCancel)
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
        }
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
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
                    .background(CheinColor.destructive, in: CheinRadius.continuous(CheinRadius.m))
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
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground.opacity(shown ? 0.45 : 0)
                .ignoresSafeArea()
                .animation(CheinMotion.glass, value: shown)
                .onTapGesture { close() }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .frame(maxWidth: .infinity)
                    .padding(CheinSpace.side)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Button(action: row.2) {
                        HStack {
                            Text(row.0)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(row.1 ? CheinColor.destructive : CheinColor.textPrimary)
                                .l02Wrap()
                            Spacer(minLength: CheinSpace.side)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L02PressStyle())
                }
                Button(action: close) {
                    Text(L02Copy.cancel.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle())
            }
            .background {
                RoundedRectangle(cornerRadius: CheinRadius.sheet, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .opacity(shown ? 1 : 0)
                    .animation(CheinMotion.glass, value: shown)
            }
            .padding(CheinSpace.side)
            .scaleEffect(shown ? 1 : 0.6, anchor: .bottom)
            .opacity(shown ? 1 : 0)
        }
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }

    private func close() {
        withAnimation(CheinMotion.pop) { shown = false }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat)
            onClose()
        }
    }
}

struct L02AddressPanel: View {
    let name: String
    let address: String
    let onClose: () -> Void
    let onOutcome: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L02Cover(title: name, onClose: onClose) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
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
                    Image(systemName: "mappin")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                Text(address)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                CheinRow(CheinCopy(zh: "苹果地图", en: "Apple Maps").text(lang)) {
                    onOutcome(CheinCopy(zh: "正在打开苹果地图", en: "Opening Apple Maps"))
                }
                CheinRow(CheinCopy(zh: "高德地图", en: "Amap").text(lang)) {
                    onOutcome(CheinCopy(zh: "正在打开高德地图", en: "Opening Amap"))
                }
                CheinRow(CheinCopy(zh: "腾讯地图", en: "Tencent Maps").text(lang)) {
                    onOutcome(CheinCopy(zh: "正在打开腾讯地图", en: "Opening Tencent Maps"))
                }
                CheinRow(CheinCopy(zh: "复制地址", en: "Copy address").text(lang)) {
                    onOutcome(CheinCopy(zh: "地址已复制", en: "Address copied"))
                }
            }
            .padding(CheinSpace.side)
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

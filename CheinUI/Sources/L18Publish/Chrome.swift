import SwiftUI
import CheinDesign

/// Shared chrome for the publish lane. Spacing, type, color, and motion come from CheinDesign.
/// CheinDesign has no 2pt stack gap (CheinRow uses one internally) and no hero height, so stacks
/// use the default spacing and heroes use aspect ratios.

struct L18Ask<Action: Equatable>: Equatable {
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy?
    var danger: Bool
    var action: Action
}

struct L18Info: Equatable {
    var title: CheinCopy
    var message: CheinCopy
    var ok: CheinCopy
}

struct L18MenuItem: Identifiable, Equatable {
    var id: String
    var title: CheinCopy
    var destructive: Bool = false
}

enum L18Copy {
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let login = CheinCopy(zh: "去登录", en: "Log in")
    static let projects = CheinCopy(zh: "查看我的项目", en: "View my projects")
    static let keepEditing = CheinCopy(zh: "继续编辑", en: "Continue editing")
    static let giveUp = CheinCopy(zh: "放弃", en: "Give up")
    static let fillIn = CheinCopy(zh: "去填写", en: "Fill in")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let search = CheinCopy(zh: "搜索", en: "Search")
}

struct L18Label: View {
    @Environment(\.cheinLang) private var lang
    var copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L18IconButton: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var haptic: CheinHaptic = .selection
    var action: () -> Void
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
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L18SectionTitle: View {
    var copy: CheinCopy
    var trailing: CheinCopy? = nil

    var body: some View {
        HStack {
            L18Label(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                L18Label(copy: trailing, style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .padding(.top, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L18Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L18Banner: View {
    enum Tone { case info, wait, ok, bad }

    var title: CheinCopy
    var message: CheinCopy?
    var tone: Tone = .info

    private var ink: Color {
        switch tone {
        case .info: CheinColor.textPrimary
        case .wait: CheinColor.warning
        case .ok: CheinColor.success
        case .bad: CheinColor.destructive
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .body, weight: .semibold, color: ink)
            if let message {
                L18Label(copy: message, style: .footnote, color: CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L18Skeleton: View {
    var rows: Int = 3

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinColor.surface
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L18Multiline: View {
    var title: CheinCopy
    @Binding var text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TextField(title.text(lang), text: $text, axis: .vertical)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L18ToggleRow: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var subtitle: CheinCopy? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading) {
                Text(title.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(CheinColor.success)
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: isOn)
    }
}

struct L18MenuSheet: View {
    var title: CheinCopy?
    var items: [L18MenuItem]
    var onPick: (L18MenuItem) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if let title {
                    L18Label(copy: title, style: .title3, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                }
                L18Card {
                    ForEach(items) { item in
                        Button {
                            dismiss()
                            onPick(item)
                        } label: {
                            L18Label(
                                copy: item.title,
                                style: .body,
                                color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, CheinSpace.titleToContent)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.ground)
    }
}

struct L18DialogCard: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy?
    var danger: Bool
    var onConfirm: () -> Void
    var onCancel: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .bold)
            L18Label(copy: message, style: .body, color: CheinColor.textSecondary)
            if danger {
                Button {
                    taps += 1
                    onConfirm()
                } label: {
                    Text(confirm.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.destructive, in: Capsule())
                }
                .buttonStyle(.plain)
                .cheinHaptic(.warning, trigger: taps)
            } else {
                CheinButton(confirm.text(lang), haptic: .success, action: onConfirm)
            }
            if let cancel {
                CheinButton(cancel.text(lang), kind: .secondary, haptic: .selection, action: onCancel)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(CheinSpace.side)
    }
}

struct L18Toast: View {
    var copy: CheinCopy

    var body: some View {
        L18Label(copy: copy, style: .footnote, weight: .semibold, align: .center)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L18ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    var message: CheinCopy

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            L18Label(copy: L18Copy.share, style: .title2, weight: .bold)
            ShareLink(item: message.text(lang)) {
                Text(message.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L18Copy.share.text(lang))
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationBackground(CheinColor.ground)
    }
}

struct L18SheetHeader: View {
    var title: CheinCopy
    var complete: Bool = true
    var missing: CheinCopy = L18Copy.gotIt
    var onClose: () -> Void
    var onConfirm: (() -> Void)? = nil

    var body: some View {
        HStack {
            CheinGlassClose(action: onClose)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: title, style: .body, weight: .semibold, align: .center)
            Spacer(minLength: CheinSpace.side)
            if let onConfirm {
                CheinFormConfirm(isComplete: complete, missing: missing.text(lang), action: onConfirm)
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    @Environment(\.cheinLang) private var lang
}

struct L18GateButton: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var ready: Bool
    var missing: CheinCopy
    var action: () -> Void
    var onMissing: (CheinCopy) -> Void
    @State private var taps = 0

    var body: some View {
        CheinButton(title.text(lang), haptic: ready ? .success : .warning) {
            taps += 1
            if ready {
                action()
            } else {
                onMissing(missing)
            }
        }
        .opacity(ready ? 1 : 0.4)
        .accessibilityHint(ready ? Text(title.text(lang)) : Text(missing.text(lang)))
    }
}

extension View {
    func l18Ground() -> some View {
        background(CheinColor.ground.ignoresSafeArea())
    }

    func l18Card(bad: Bool = false, radius: CGFloat = CheinRadius.m) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(radius))
            .overlay {
                if bad {
                    CheinRadius.continuous(radius).strokeBorder(CheinColor.destructive, lineWidth: 1.5)
                }
            }
            .padding(.horizontal, CheinSpace.side)
    }

    func l18Sheet(full: Bool = true) -> some View {
        background(CheinColor.ground.ignoresSafeArea())
            .presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
    }
}

struct L18Req: View {
    var copy: CheinCopy
    var style: CheinTextStyle = .footnote
    var color: Color = CheinColor.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            L18Label(copy: copy, style: style, weight: .semibold, color: color)
            Text("*")
                .font(.chein(style, weight: .bold))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct L18ErrorLine: View {
    var copy: CheinCopy

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
            L18Label(copy: copy, style: .caption, color: CheinColor.destructive)
        }
        .accessibilityElement(children: .combine)
    }
}

struct L18Stepper: View {
    @Environment(\.cheinLang) private var lang
    @Binding var value: Int
    var range: ClosedRange<Int>
    var label: CheinCopy
    var display: String? = nil
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            stepButton(down: true)
            Text(display ?? "\(value)")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinSpace.rowHeight)
                .multilineTextAlignment(.center)
            stepButton(down: false)
        }
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }

    private func stepButton(down: Bool) -> some View {
        let atEnd = down ? value <= range.lowerBound : value >= range.upperBound
        return Button {
            guard !atEnd else { return }
            value += down ? -1 : 1
            taps += 1
        } label: {
            Text(down ? "−" : "+")
                .font(.chein(.title3))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
        .disabled(atEnd)
        .opacity(atEnd ? 0.3 : 1)
        .accessibilityLabel(Text(down
            ? CheinCopy(zh: "减少\(label.zh)", en: "Reduce \(label.en)").text(lang)
            : CheinCopy(zh: "增加\(label.zh)", en: "Increase \(label.en)").text(lang)))
    }
}

struct L18ActionList: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var items: [L18MenuItem]
    var onPick: (L18MenuItem) -> Void
    var onCancel: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .bold)
            ForEach(items) { item in
                if item.destructive {
                    Button {
                        taps += 1
                        onPick(item)
                    } label: {
                        Text(item.title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .cheinHaptic(.warning, trigger: taps)
                } else {
                    CheinButton(item.title.text(lang), kind: items.count == 1 ? .primary : .secondary) {
                        onPick(item)
                    }
                }
            }
            CheinButton(L18Copy.cancel.text(lang), kind: .secondary, haptic: .selection, action: onCancel)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(CheinSpace.side)
    }
}

struct L18Flow: Layout {
    var spacing: CGFloat = CheinSpace.cardGap

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .zero
        var x: CGFloat = .zero
        var y: CGFloat = .zero
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > .zero, x + size.width > width {
                x = .zero
                y += row + spacing
                row = .zero
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = .zero
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

import SwiftUI
import CheinDesign

enum L13ToneColor {
    static func ink(_ tone: L13Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .info: CheinColor.accent
        case .mute: CheinColor.textTertiary
        case .err: CheinColor.destructive
        }
    }
}

struct L13Text: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var alignment: TextAlignment = .leading
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L13PressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L13Hold<Content: View>: View {
    var onTap: () -> Void
    var onHold: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var down = false
    @State private var fired = false
    @State private var moved = false
    @State private var wait: Task<Void, Never>?

    var body: some View {
        content()
            .scaleEffect(down && !fired ? 0.98 : 1)
            .animation(CheinMotion.press, value: down)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let travel = max(abs(value.translation.width), abs(value.translation.height))
                        if travel > CheinSpace.side {
                            moved = true
                            wait?.cancel()
                            wait = nil
                            down = false
                            return
                        }
                        guard wait == nil, !moved, !fired else { return }
                        down = true
                        wait = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 450_000_000)
                            guard !Task.isCancelled else { return }
                            fired = true
                            onHold()
                        }
                    }
                    .onEnded { _ in
                        let tap = !fired && !moved
                        wait?.cancel()
                        wait = nil
                        down = false
                        moved = false
                        fired = false
                        if tap { onTap() }
                    }
            )
    }
}

struct L13PillStyle: ButtonStyle {
    var role: L13Pill.Role
    var dimmed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .background(fill, in: Capsule())
            .opacity(dimmed ? 0.35 : (configuration.isPressed ? 0.72 : 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }

    private var fill: Color {
        switch role {
        case .primary: CheinColor.primaryFill
        case .secondary: CheinColor.secondaryFill
        case .destructive: CheinColor.destructive.opacity(0.16)
        case .inverse: CheinColor.primaryText
        }
    }

    private var ink: Color {
        switch role {
        case .primary: CheinColor.primaryText
        case .secondary: CheinColor.textPrimary
        case .destructive: CheinColor.destructive
        case .inverse: CheinColor.primaryFill
        }
    }
}

struct L13Pill: View {
    enum Role { case primary, secondary, destructive, inverse }

    let title: String
    var role: Role = .primary
    var dimmed = false
    var fills = true
    var tall = true
    var symbol: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: tall ? CheinSpace.cta : CheinHit.minimum)
        }
        .buttonStyle(L13PillStyle(role: role, dimmed: dimmed))
        .accessibilityAddTraits(.isButton)
    }
}

struct L13SectionTitle: View {
    let copy: CheinCopy

    var body: some View {
        L13Text(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct L13Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
    }
}

struct L13KVRow: View {
    let label: String
    let value: String
    var emphasize = false
    var valueColor: Color = CheinColor.textPrimary
    var labelColor: Color? = nil
    var symbol: String? = nil
    var tail: String?
    var showsChevron = false
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(.plain)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.subhead))
                    .foregroundStyle(labelColor ?? CheinColor.textSecondary)
                    .frame(width: CheinRadius.m, height: CheinRadius.m)
            }
            Text(label)
                .font(.chein(emphasize ? .body : .subhead, weight: emphasize ? .bold : .regular))
                .foregroundStyle(labelColor ?? (emphasize ? CheinColor.textPrimary : CheinColor.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            if value.isEmpty == false || tail != nil {
                trailing
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    private var trailing: some View {
        let styled = Text(value)
            .foregroundStyle(valueColor)
        let combined: Text = {
            guard let tail, tail.isEmpty == false else { return styled }
            return styled + Text(" " + tail).foregroundStyle(CheinColor.accent)
        }()
        return combined
            .font(.chein(emphasize ? .body : .subhead, weight: emphasize ? .bold : .regular))
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L13StatusBlock: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var symbol: String = "ticket"
    var actionTitle: CheinCopy?
    var primary = true
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            L13Text(copy: title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), kind: primary ? .primary : .secondary, action: action)
                    .padding(.top, CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L13Banner: View {
    let copy: CheinCopy
    var symbol: String = "exclamationmark.triangle"
    var tone: L13Tone = .warn
    var actionTitle: CheinCopy?
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    private var ink: Color { L13ToneColor.ink(tone) }

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
            L13Text(copy: copy, style: .subhead, color: ink)
            Spacer(minLength: CheinSpace.side)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L13Skeleton: View {
    var rows: Int = 4
    var thumbs = false
    var detail = false

    var body: some View {
        if detail {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                block(height: 260, radius: 0)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    block(height: 28).padding(.trailing, 80)
                    block(height: 16).padding(.trailing, 140)
                    block(height: 120)
                    block(height: 120)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)
        } else if thumbs {
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(0..<rows, id: \.self) { _ in
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        block(height: 70).frame(width: 112)
                        VStack(alignment: .leading, spacing: CheinRadius.s) {
                            block(height: 16)
                            block(height: 12).padding(.trailing, 48)
                        }
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
            }
            .padding(CheinSpace.side)
        } else {
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(0..<rows, id: \.self) { _ in
                    block(height: CheinSpace.rowHeight, radius: CheinRadius.card)
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func block(height: CGFloat, radius: CGFloat = CheinRadius.s) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(CheinColor.surface)
            .frame(height: height)
            .frame(maxWidth: .infinity)
    }
}

struct L13ScrollMinY: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct L13ScrollProbe: View {
    var body: some View {
        GeometryReader { geo in
            Color.clear.preference(
                key: L13ScrollMinY.self,
                value: geo.frame(in: .named("l13scroll")).minY
            )
        }
        .frame(height: 0)
    }
}

struct L13QRCode: View {
    let seed: String
    var dimmed = false

    var body: some View {
        Canvas { context, size in
            let n = 29
            let cell = min(size.width, size.height) / CGFloat(n + 2)
            let origin = (min(size.width, size.height) - cell * CGFloat(n)) / 2
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.primaryFill))
            let grid = L13QRCode.modules(seed: seed, count: n)
            for y in 0..<n {
                for x in 0..<n where grid[y][x] {
                    let rect = CGRect(x: origin + cell * CGFloat(x), y: origin + cell * CGFloat(y), width: cell, height: cell)
                    context.fill(Path(rect), with: .color(CheinColor.primaryText))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .opacity(dimmed ? 0.35 : 1)
        .accessibilityLabel(Text(L13Copy.qrCode.zh))
    }

    private static func modules(seed: String, count: Int) -> [[Bool]] {
        var state: UInt32 = 0
        for scalar in seed.unicodeScalars {
            state = state &* 31 &+ scalar.value
        }
        func next() -> Double {
            state = state &* 1664525 &+ 1013904223
            return Double(state) / Double(UInt32.max)
        }
        func finder(_ x: Int, _ y: Int) -> Bool {
            (x < 7 && y < 7) || (x >= count - 7 && y < 7) || (x < 7 && y >= count - 7)
        }
        var grid = Array(repeating: Array(repeating: false, count: count), count: count)
        for y in 0..<count {
            for x in 0..<count {
                if x > 11 && x < 17 && y > 11 && y < 17 { continue }
                if finder(x, y) {
                    let lx = x < 7 ? x : (x >= count - 7 ? x - (count - 7) : x)
                    let ly = y < 7 ? y : (y >= count - 7 ? y - (count - 7) : y)
                    let edge = lx == 0 || ly == 0 || lx == 6 || ly == 6
                    let core = lx >= 2 && lx <= 4 && ly >= 2 && ly <= 4
                    grid[y][x] = edge || core
                } else if x == 6 || y == 6 {
                    grid[y][x] = (x + y) % 2 == 0
                } else {
                    grid[y][x] = next() < 0.48
                }
            }
        }
        return grid
    }
}

struct L13SwipeRow<Content: View>: View {
    var onRead: () -> Void
    var onPin: () -> Void
    var onMute: () -> Void
    var onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0
    @State private var horizontal: Bool?
    @State private var motion: Animation = CheinMotion.swipeBackCancel

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                action(L13Copy.markRead, CheinColor.accent, CheinColor.primaryText, onRead)
                Spacer(minLength: 0)
                action(L13Copy.pin, CheinColor.secondaryFill, CheinColor.textPrimary, onPin)
                action(L13Copy.mute, CheinColor.secondaryFill, CheinColor.textPrimary, onMute)
                action(L13Copy.delete, CheinColor.destructive, CheinColor.textPrimary, onDelete)
            }
            content()
                .offset(x: offset)
        }
        .clipped()
        .simultaneousGesture(drag)
        .animation(horizontal == nil ? motion : nil, value: offset)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinSpace.side, coordinateSpace: .local)
            .onChanged { value in
                if horizontal == nil {
                    horizontal = abs(value.translation.width) > abs(value.translation.height)
                }
                guard horizontal == true else { return }
                let travel = value.translation.width
                let limit = CheinSpace.rowHeight * 4
                offset = min(max(travel, -limit), CheinSpace.rowHeight * 2)
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                let travel = value.translation.width
                if travel < -(CheinSpace.rowHeight * 4) {
                    motion = CheinMotion.swipeBackFinish
                    offset = 0
                    onDelete()
                    return
                }
                if travel < -CheinSpace.rowHeight {
                    motion = CheinMotion.swipeBackFinish
                    offset = -(CheinSpace.rowHeight * 3)
                } else if travel > CheinSpace.rowHeight {
                    motion = CheinMotion.swipeBackFinish
                    offset = CheinSpace.rowHeight
                } else {
                    motion = CheinMotion.swipeBackCancel
                    offset = 0
                }
            }
    }

    private func action(_ title: CheinCopy, _ fill: Color, _ ink: Color, _ run: @escaping () -> Void) -> some View {
        Button {
            offset = 0
            run()
        } label: {
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(fill, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(.plain)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
    }
}

struct L13LargeTitle: View {
    let copy: CheinCopy

    var body: some View {
        L13Text(copy: copy, style: .largeTitle, weight: .bold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct L13Footnote: View {
    let copy: CheinCopy

    var body: some View {
        L13Text(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
    }
}

import SwiftUI
import CheinDesign

enum L13Feel {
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
        L13Text(copy: copy, style: .title3, weight: .bold, color: CheinColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `.ticketing-b-row + .ticketing-b-row::before`: a hairline from 16 pt between rows, none above the first.
struct L13RowGroup: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                CheinColor.surface
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
    }
}

/// `.ticketing-b-row.tap:active { background: rgba(255,255,255,.06) }`.
struct L13RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L13Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .modifier(L13RowGroup())
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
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
                .buttonStyle(L13RowPressStyle())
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
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(0.4))
                .frame(height: 0.5)
                .padding(.leading, CheinSpace.side)
                .accessibilityHidden(true)
        }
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
                        block(height: 70, fill: CheinColor.secondaryFill).frame(width: 112)
                        VStack(alignment: .leading, spacing: CheinRadius.s) {
                            block(height: 16, fill: CheinColor.secondaryFill)
                            block(height: 12, fill: CheinColor.secondaryFill).padding(.trailing, 48)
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

    private func block(height: CGFloat, radius: CGFloat = CheinRadius.s, fill: Color = CheinColor.surface) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fill)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .l13Shimmer(radius: radius)
    }
}

/// `.sk` from `proto.css`: a soft band sweeps across every skeleton block (1.2 s loop) and the blocks
/// fade in after 0.3 s, so quick loads never flash grey. Reduce Motion keeps the still block.
struct L13Shimmer: ViewModifier {
    var radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweep = false
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        LinearGradient(
                            colors: [Color.clear, CheinColor.textPrimary.opacity(0.06), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: proxy.size.width * 1.5)
                        .offset(x: sweep ? proxy.size.width : -proxy.size.width * 1.5)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .allowsHitTesting(false)
                }
            }
            .opacity(shown ? 1 : 0)
            .onAppear {
                withAnimation(CheinMotion.glass.delay(0.3)) { shown = true }
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.28).repeatForever(autoreverses: false)) { sweep = true }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    func l13Shimmer(radius: CGFloat = CheinRadius.s) -> some View {
        modifier(L13Shimmer(radius: radius))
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
    var couponMark = false

    var body: some View {
        Canvas { context, size in
            let n = 29
            let cell = min(size.width, size.height) / CGFloat(n + 2)
            let origin = (min(size.width, size.height) - cell * CGFloat(n)) / 2
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.primaryFill))
            let grid = L13QRCode.modules(seed: seed, count: n, couponMark: couponMark)
            for y in 0..<n {
                for x in 0..<n where grid[y][x] {
                    let rect = CGRect(x: origin + cell * CGFloat(x), y: origin + cell * CGFloat(y), width: cell, height: cell)
                    context.fill(Path(rect), with: .color(CheinColor.primaryText))
                }
            }
            if couponMark {
                // The handoff's B.qr places a six-cell badge inside a seven-cell clear area.
                context.translateBy(x: origin + 11.5 * cell, y: origin + 11.5 * cell)
                context.scaleBy(x: cell, y: cell)
                context.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: 6, height: 6), cornerRadius: 1.6), with: .color(CheinColor.primaryText))
                context.translateBy(x: 0.4, y: 0.4)
                context.scaleBy(x: 0.22, y: 0.22)
                var mark = Path()
                mark.addLines([CGPoint(x: 12, y: 1.5), CGPoint(x: 21, y: 6.8), CGPoint(x: 21, y: 17.2),
                               CGPoint(x: 12, y: 22.5), CGPoint(x: 3, y: 17.2), CGPoint(x: 3, y: 6.8)])
                mark.closeSubpath()
                let center = CGPoint(x: 12, y: 12)
                mark.move(to: CGPoint(x: 12, y: 6.4))
                mark.addArc(center: center, radius: 5.6, startAngle: .degrees(-90), endAngle: .degrees(18.8), clockwise: true)
                mark.addLine(to: CGPoint(x: 14.1, y: 13.8))
                mark.addArc(center: center, radius: 2.7, startAngle: .degrees(40.6), endAngle: .degrees(270), clockwise: false)
                mark.closeSubpath()
                context.fill(mark, with: .color(CheinColor.primaryFill), style: FillStyle(eoFill: true))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .opacity(dimmed ? 0.35 : 1)
        .accessibilityLabel(Text(L13Copy.qrCode.zh))
    }

    private static func modules(seed: String, count: Int, couponMark: Bool) -> [[Bool]] {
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
        let inset = couponMark ? 11 : 12
        let center = inset..<(count - inset)
        var grid = Array(repeating: Array(repeating: false, count: count), count: count)
        for y in 0..<count {
            for x in 0..<count {
                if center.contains(x) && center.contains(y) { continue }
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

/// Swipe actions from `proto/pages/core/zz-ix.js` §2: drag right reveals 已读, drag left reveals 置顶 / 静音 / 删除.
/// Past 62 % of the row the delete button stretches across the row and letting go deletes (the row slides out,
/// then the list closes the gap and offers undo). A tap on an open row closes it instead of opening the item.
struct L13SwipeRow<Content: View>: View {
    var onRead: () -> Void
    var onPin: () -> Void
    var onMute: () -> Void
    var onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGFloat = 0
    @State private var resting: CGFloat = 0
    @State private var horizontal: Bool?
    @State private var width: CGFloat = 360
    @State private var armed = false
    @State private var armTick = 0
    @State private var gone = false
    @State private var settle: Task<Void, Never>?

    private var trailingOpen: CGFloat { -(CheinSpace.rowHeight * 3 + CheinRadius.s * 2) }
    private var leadingOpen: CGFloat { CheinSpace.rowHeight + CheinRadius.s * 1.5 }
    private var fullTravel: CGFloat { -width * 0.62 }

    var body: some View {
        ZStack {
            HStack(spacing: CheinRadius.xs) {
                if offset > 0 {
                    action(L13Copy.markRead, "checkmark", CheinColor.accent, CheinColor.textPrimary, onRead)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if offset < 0 {
                    if !armed {
                        action(L13Copy.pin, "pin", CheinColor.secondaryFill, CheinColor.textPrimary, onPin)
                            .transition(.opacity)
                        action(L13Copy.mute, "bell.slash", CheinColor.secondaryFill, CheinColor.textPrimary, onMute)
                            .transition(.opacity)
                    }
                    deleteAction
                }
            }
            .animation(CheinMotion.glass, value: armed)
            content()
                .allowsHitTesting(resting == 0)
                .overlay {
                    if resting != 0 {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { close() }
                    }
                }
                .offset(x: offset)
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, new in width = new }
            }
        }
        .opacity(gone ? 0 : 1)
        .clipped()
        .simultaneousGesture(drag)
        .cheinHaptic(.rigid, trigger: armTick)
        .accessibilityActions {
            Button(L13Copy.markRead.text(lang)) { onRead() }
            Button(L13Copy.pin.text(lang)) { onPin() }
            Button(L13Copy.mute.text(lang)) { onMute() }
            Button(L13Copy.delete.text(lang)) { onDelete() }
        }
    }

    private var deleteAction: some View {
        Button { remove() } label: {
            VStack(spacing: 2) {
                Image(systemName: "trash")
                    .font(.chein(.body, weight: .semibold))
                Text(L13Copy.delete.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: armed ? .infinity : CheinSpace.rowHeight, maxHeight: .infinity, alignment: armed ? .trailing : .center)
            .padding(.trailing, armed ? CheinSpace.side : 0)
            .background(CheinColor.destructive, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L13PressButtonStyle())
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
            .onChanged { value in
                if horizontal == nil {
                    let dx = abs(value.translation.width)
                    let dy = abs(value.translation.height)
                    guard dx > CheinRadius.xs || dy > CheinRadius.xs else { return }
                    horizontal = dx > dy * 1.4
                    if horizontal == true {
                        settle?.cancel()
                        settle = nil
                        if offset != resting { resting = offset }
                    }
                }
                guard horizontal == true else { return }
                var next = resting + value.translation.width
                let stretch = CheinSpace.rowHeight * 1.45
                if next > stretch { next = stretch + (next - stretch) * 0.3 }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { offset = next }
                let shouldArm = next < fullTravel
                if shouldArm && armed == false {
                    armed = true
                    armTick += 1
                } else if shouldArm == false {
                    armed = false
                }
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                let travel = resting + value.translation.width
                let flick = value.predictedEndTranslation.width - value.translation.width
                let velocity = value.velocity.width
                if travel < fullTravel {
                    remove(velocity: velocity)
                    return
                }
                let motion: Animation = reduceMotion ? CheinMotion.glass : (velocity == 0 ? CheinMotion.swipeBackFinish : L13Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity))
                if travel + flick * 0.2 < -60 {
                    withAnimation(motion) { offset = trailingOpen }
                    resting = trailingOpen
                } else if travel + flick * 0.2 > 60 {
                    withAnimation(motion) { offset = leadingOpen }
                    resting = leadingOpen
                } else {
                    close(velocity: velocity)
                }
            }
    }

    private func close(velocity: CGFloat = 0) {
        let motion: Animation = reduceMotion ? CheinMotion.glass : (velocity == 0 ? CheinMotion.swipeBackCancel : L13Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity))
        withAnimation(motion) {
            offset = 0
            armed = false
        }
        resting = 0
    }

    private func remove(velocity: CGFloat = 0) {
        resting = 0
        let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L13Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
        withAnimation(motion) {
            armed = true
            offset = -width
        }
        settle?.cancel()
        settle = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.push) { gone = true }
            onDelete()
            offset = 0
            armed = false
            gone = false
        }
    }

    private func action(_ title: CheinCopy, _ symbol: String, _ fill: Color, _ ink: Color, _ run: @escaping () -> Void) -> some View {
        Button {
            close()
            run()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink)
            .frame(width: CheinSpace.rowHeight)
            .frame(maxHeight: .infinity)
            .background(fill, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L13PressButtonStyle())
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
    }
}

/// `.ticketing-b-ins` from `00-shared.js`: cards rise 12 pt from 98 % and fade in on the page spring.
/// `key` replays it (the coupon filter re-runs the entrance on every tab change); `index` staggers a list.
struct L13Rise: ViewModifier {
    var index: Int = 0
    var key: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.s)
            .scaleEffect(shown || reduceMotion ? 1 : 0.98)
            .onAppear(perform: play)
            .onChange(of: key) { _, _ in
                shown = false
                play()
            }
    }

    private func play() {
        let delay = Double(min(index, 9)) * 0.04
        withAnimation((reduceMotion ? CheinMotion.glass : CheinMotion.pop).delay(reduceMotion ? 0 : delay)) {
            shown = true
        }
    }
}

extension View {
    func l13Rise(_ index: Int = 0, key: Int = 0) -> some View {
        modifier(L13Rise(index: index, key: key))
    }
}

struct L13LargeTitle: View {
    let copy: CheinCopy

    var body: some View {
        // Prototype .lt / .ticketing-b-lt: 700 34px, margin ≈0 16px 14px under the 52 pt nav row
        // (the native toolbar already sits a few points lower than the web nav).
        L13Text(copy: copy, style: .largeTitle, weight: .bold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 14)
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

/// Prototype `.chips button`: 36 pt pill, 16 pt side padding, 500 15 px (selected 600 on #F8F8F8),
/// rgba(255,255,255,.08) fill with a .5 px rgba(255,255,255,.14) hairline.
struct L13FilterChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: 36)
                .background(isOn ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .overlay {
                    Capsule().stroke(CheinColor.textPrimary.opacity(isOn ? 0 : 0.14), lineWidth: 0.5)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L13PressButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .animation(CheinMotion.press, value: isOn)
    }
}

import CheinRoute
import CheinDesign
import SwiftUI

struct L14SheetRouter: View {
    let sheet: L14Sheet
    @ObservedObject var session: L14Session
    var drag: Binding<CGFloat> = .constant(0)
    var panelHeight: CGFloat = 1
    var tracksDrag = false
    /// Tallest the panel may be at its current detent (62% medium, 92% large, or full).
    var maxHeight: CGFloat = .infinity
    var onDragChange: (CGFloat) -> Void = { _ in }
    var onDragEnd: (CGFloat, CGFloat, CGFloat) -> Void = { _, _, _ in }
    /// Grabber tap toggles the large detent, like `.grab` in proto.js.
    var onGrabberTap: () -> Void = {}
    /// Scrolling the content past 12pt grows a medium sheet to large.
    var onScrolledIn: () -> Void = {}
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinRadius.l + CheinRadius.xs, height: CheinRadius.xs * 0.625)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum * 0.6)
                .contentShape(Rectangle())
                .onTapGesture { onGrabberTap() }
                .gesture(headerDrag)
                .accessibilityElement()
                .accessibilityLabel(Text(session.t(L14Copy.adjustHeight)))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onGrabberTap() }
            HStack(spacing: CheinRadius.xs) {
                CheinGlassClose {
                    guard session.sheet == sheet else { return }
                    session.closeSheet()
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(headerDrag)
                    .accessibilityAddTraits(.isHeader)
                if let primary {
                    L14IconButton(system: "checkmark", label: session.t(primary.label)) {
                        guard session.sheet == sheet else { return }
                        primary.run()
                    }
                    .background(CheinColor.accent, in: Circle())
                    .disabled(sheet == .send && session.busyKey == "send")
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinRadius.s)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.titleToContent)
                .background {
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: L14SheetContentKey.self, value: geo.size.height)
                            .preference(key: L14SheetScrollKey.self, value: geo.frame(in: .named("l14-sheet")).minY)
                    }
                }
            }
            .coordinateSpace(name: "l14-sheet")
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: scrollHeight)
            .onPreferenceChange(L14SheetContentKey.self) { next in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { contentHeight = next }
            }
            .onPreferenceChange(L14SheetScrollKey.self) { y in
                if y < -CheinRadius.s, contentHeight > scrollHeight + CheinSpace.titleToContent { onScrolledIn() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Grabber + title rows.
    private var headHeight: CGFloat { CheinHit.minimum * 1.6 }

    private var scrollHeight: CGFloat {
        let cap = max(maxHeight - headHeight, CheinHit.minimum)
        guard contentHeight > 0 else { return min(cap, CheinSpace.rowHeight * 3) }
        return min(contentHeight, cap)
    }

    private var headerDrag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .global)
            .onChanged { value in
                guard tracksDrag else { return }
                let raw = value.translation.height
                let next: CGFloat = raw < 0 ? -CGFloat(pow(Double(-raw), 0.7)) : raw
                drag.wrappedValue = next
                onDragChange(max(0, next))
            }
            .onEnded { value in
                guard tracksDrag else { return }
                onDragEnd(value.predictedEndTranslation.height, panelHeight, value.velocity.height)
            }
    }

    private var title: String {
        switch sheet {
        case .more: session.t(L14Copy.more)
        case .support: session.t(L14Copy.contactSupport)
        case .pickTitle: session.t(L14Copy.chooseTitle)
        case .send: session.t(L14Copy.sendSheet)
        case .rules: session.t(L14Copy.rules)
        case .point: session.t(L14Copy.pointDetail)
        case .withdrawal: session.t(L14Copy.withdrawDetail)
        case .stages: session.t(L14Copy.stageGuide)
        }
    }

    // v36 mirrors the sheet's primary button in its header. Secondary actions stay in the body.
    private var primary: (label: CheinCopy, run: () -> Void)? {
        switch sheet {
        case .send: (L14Copy.send, { session.sendEmail() })
        case .rules: (L14Copy.earnInGrowth, { session.go("growth") })
        case .stages: (L14Copy.gotIt, { session.closeSheet() })
        case .withdrawal where session.pickedWithdrawal().status == 2:
            (L14Copy.withdrawAgain, { session.showContact = true })
        case .more, .support, .pickTitle, .point, .withdrawal: nil
        }
    }

    @ViewBuilder
    private var primaryButton: some View {
        if let primary {
            if sheet == .send {
                L14MarkButton(title: session.t(primary.label), busy: session.busyKey == "send", action: primary.run)
            } else {
                CheinButton(session.t(primary.label), action: primary.run)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .more:
            CheinButton(session.t(L14Copy.manageTitles), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
            CheinButton(session.t(L14Copy.contactInvoiceSupport), kind: .secondary) { session.present(.support) }
            CheinButton(session.t(L14Copy.cancel), kind: .secondary) { session.closeSheet() }
        case .support:
            supportRow(system: "bubble.left", title: session.t(L14Copy.liveSupport), detail: session.t(L14Copy.liveSupportDetail), chevron: false) { session.go(CheinLink.to("channel-chat"), params: ["name": L14Fixture.supportName]) }
            supportRow(system: "phone", title: session.t(L14Copy.phoneSupport), detail: session.t(L14Copy.phoneNumber), chevron: false) {
                session.dismissSheets()
                session.ask(.callSupport)
            }
            supportRow(system: "pencil", title: session.t(L14Copy.feedback), detail: session.t(L14Copy.feedbackDetail), chevron: false) { session.go(CheinLink.to("complaint")) }
        case .pickTitle:
            if session.titles.isEmpty {
                L14StateBox(system: "doc.text", title: session.t(L14Copy.noTitles), detail: nil, framed: true)
            } else {
                L14Group(inset: false) {
                    ForEach(Array(session.titles.enumerated()), id: \.element.id) { index, title in
                        if index > 0 { L14Rule() }
                        Button { session.chooseTitle(title.id) } label: {
                            HStack(alignment: .center, spacing: CheinRadius.s) {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    Text(title.name(session.lang))
                                        .font(.chein(.body, weight: .medium))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(session.titleLine(title))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Spacer(minLength: CheinRadius.xs)
                                if session.selectedTitleID == title.id {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.body, weight: .bold))
                                        .symbolRenderingMode(.monochrome)
                                        .foregroundStyle(CheinColor.success)
                                }
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L14Press())
                        .accessibilityAddTraits(session.selectedTitleID == title.id ? .isSelected : [])
                    }
                }
            }
            CheinButton(session.t(L14Copy.manageTitles), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
        case .send:
            L14FieldBlock(
                title: session.t(L14Copy.mailbox),
                required: false,
                text: $session.email,
                placeholder: session.t(L14Copy.mailbox),
                hint: "",
                counter: "",
                inset: false
            )
            primaryButton
        case .rules:
            rule(session.t(L14Copy.ruleEarn))
            rule(session.t(L14Copy.rulePay))
            rule(session.t(L14Copy.ruleRefund))
            primaryButton
        case .point:
            if let point = session.pickedPoint() {
                L14Group(inset: false) {
                    L14KV(key: session.t(L14Copy.reason), value: session.t(point.reason))
                    L14KV(key: session.t(L14Copy.time), value: session.t(point.time), rule: true)
                    L14KV(key: session.t(L14Copy.change), value: session.pointDeltaText(point), valueColor: point.delta > 0 ? CheinColor.success : CheinColor.textPrimary, rule: true)
                    L14KV(key: session.t(L14Copy.balanceAfter), value: session.pointAfterText(point), rule: true)
                }
                switch point.link {
                case .order(let orderID):
                    CheinButton(session.t(L14Copy.viewOrder), kind: .secondary) { session.go("order-detail", params: ["id": orderID]) }
                case .coupon:
                    CheinButton(session.t(L14Copy.viewRedeem), kind: .secondary) { session.go("coupon-wallet") }
                case .dismiss:
                    CheinButton(session.t(L14Copy.ok), kind: .secondary) { session.closeSheet() }
                }
            }
        case .withdrawal:
            withdrawal
        case .stages:
            stageLine(session.t(L14Copy.pendingSettlement), session.t(L14Copy.stagePendingBody))
            stageLine(session.t(L14Copy.ready), session.t(L14Copy.stageReadyBody))
            stageLine(session.t(L14Copy.withdrawing), session.t(L14Copy.stageMovingBody))
            stageLine(session.t(L14Copy.received), session.t(L14Copy.stageDoneBody))
            primaryButton
        }
    }

    private var withdrawal: some View {
        let item = session.pickedWithdrawal()
        let status = session.withdrawStatus(item.status)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                Text(session.withdrawAmountText(item))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(session.t(status.0))
                    .font(.chein(.subhead))
                    .foregroundStyle(color(status.1))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            L14StageTrack(stages: session.withdrawStages(item.status).map { (session.t($0.0), $0.1) })
            L14Group(inset: false) {
                // Live rows carry no fee, so the sample ¥0.00 row is prototype-only.
                if !session.isLive {
                    L14KV(key: session.t(L14Copy.fee), value: session.t(L14Copy.feeValue))
                }
                L14KV(key: session.t(L14Copy.appliedAt), value: item.time, rule: !session.isLive)
                L14KV(key: session.t(L14Copy.serial), value: session.serial(for: item.id), showsCopy: true, rule: true) {
                    session.copyText(session.serial(for: item.id), outcome: L14Copy.serialCopied)
                }
            }
            // The sample reason is prototype copy; live rows carry no failure reason.
            if item.status == 2, !session.isLive {
                L14FootNote(text: session.t(L14Copy.failReason))
            }
            primaryButton
            CheinButton(session.t(L14Copy.questionWithdraw), kind: .secondary) { session.present(.support) }
        }
    }

    private func supportRow(system: String, title: String, detail: String, chevron: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Image(systemName: system)
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background {
                        if chevron {
                            Circle().fill(CheinColor.secondaryFill)
                        } else {
                            CheinRadius.continuous(CheinRadius.s).fill(CheinColor.secondaryFill)
                        }
                    }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .frame(minHeight: chevron ? CheinSpace.rowHeight : CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }

    private func rule(_ text: String) -> some View {
        Text("· " + text)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stageLine(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(body)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func color(_ tone: L14Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textTertiary
        }
    }
}

/// `P.openActionSheet` from a nav button (zz-ix.js §6): the menu grows out of the ellipsis (popIn: from 0.3 scale
/// and 10pt blur), rows fade down in one after another (140ms + 28ms each), the button itself fades while the
/// menu is open, and the near-clear scrim closes it.
struct L14MoreMenu: View {
    @ObservedObject var session: L14Session
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topTrailing) {
            CheinColor.settingsGround.opacity(0.08)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    session.chime(.light)
                    session.closeSheet()
                }
            VStack(spacing: 0) {
                menuRow(0, session.t(L14Copy.manageTitles)) { session.go(CheinLink.to("invoice-titles")) }
                Divider()
                menuRow(1, session.t(L14Copy.contactInvoiceSupport)) { session.present(.support) }
            }
            .frame(width: CheinSpace.sectionTop * 8)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .shadow(color: CheinColor.settingsGround.opacity(0.4), radius: CheinSpace.side, y: CheinRadius.s)
            .padding(.top, CheinSpace.rowHeight + CheinRadius.xs)
            .padding(.trailing, CheinRadius.s)
        }
        .transition(.modifier(
            active: L14PopMenuModifier(progress: 0),
            identity: L14PopMenuModifier(progress: 1)
        ))
        .onAppear {
            withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.pop) { shown = true }
        }
    }

    private func menuRow(_ index: Int, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 4, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : -6)
        .animation((reduceMotion ? CheinMotion.glass : CheinMotion.glass.delay(0.14 + Double(index) * 0.028)), value: shown)
    }
}

/// popIn: scale 0.3 → 1 from the button corner, blur 10 → 0, fade.
struct L14PopMenuModifier: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(0.3 + 0.7 * progress, anchor: .topTrailing)
            .blur(radius: (1 - progress) * 10)
            .opacity(progress)
    }
}

/// Shared drag distance so the scrim can fade while a sheet follows the finger.
final class L14Lift: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var span: CGFloat = 1
}

struct L14SheetContentKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct L14SheetScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// `.ticketing-b-stage`: dots joined by a grey line; only reached dots turn green (the line never lights).
struct L14StageTrack: View {
    let stages: [(String, Bool)]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(stages.indices, id: \.self) { index in
                let on = stages[index].1
                VStack(spacing: CheinRadius.xs) {
                    ZStack {
                        HStack(spacing: 0) {
                            segment(visible: index > 0)
                            segment(visible: index + 1 < stages.count)
                        }
                        Circle()
                            .fill(on ? CheinColor.success : CheinColor.secondaryFill)
                            .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                    }
                    .frame(height: CheinRadius.s)
                    Text(stages[index].0)
                        .font(.chein(.caption, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs / 4)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, CheinRadius.xs)
    }

    private func segment(visible: Bool) -> some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(maxWidth: .infinity)
            .frame(height: 2)
            .opacity(visible ? 1 : 0)
    }
}

struct L14SheetStack: View {
    @ObservedObject var session: L14Session
    @StateObject private var lift = L14Lift()

    private var layers: [L14Sheet] {
        var items = session.sheetBehind
        if let sheet = session.sheet, sheet != .more {
            items.append(sheet)
        }
        return items
    }

    var body: some View {
        GeometryReader { geo in
            let fade = max(0, 1 - max(0, lift.offset) / max(lift.span, 1))
            ZStack(alignment: .bottom) {
                if !layers.isEmpty {
                    CheinColor.settingsGround.opacity(0.5 * fade)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismissFromScrim() }
                        .transition(.opacity)
                        .zIndex(0)
                }
                ForEach(layers) { sheet in
                    L14SheetFace(sheet: sheet, front: sheet == session.sheet, session: session, lift: lift, screenHeight: geo.size.height)
                        .zIndex(sheet == session.sheet ? 2 : 1)
                }
            }
        }
        .allowsHitTesting(!layers.isEmpty)
        .onChange(of: session.sheet?.id) { _, new in
            guard new != nil else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { lift.offset = 0 }
        }
    }

    private func dismissFromScrim() {
        session.chime(.light)
        withAnimation(CheinMotion.sheet) {
            if session.sheetBehind.isEmpty { lift.offset = lift.span }
            session.closeSheet(animated: false)
        }
    }
}

/// One sheet layer. Medium hugs its content up to 62% of the screen; large goes to 92%; a form opens full
/// height (owner 12-12). Drag the grabber or title: it follows 1:1, resists upward, and on release the
/// projected position picks dismissed / large / back to rest. A covered sheet sits 8pt higher at 0.92 and dims.
struct L14SheetFace: View {
    let sheet: L14Sheet
    let front: Bool
    @ObservedObject var session: L14Session
    /// Written while the finger moves. The stack observes this; the face does not, so the drag stays live.
    var lift: L14Lift
    let screenHeight: CGFloat
    @State private var drag: CGFloat = 0
    @State private var large = false
    @State private var measured: CGFloat = 1
    @State private var detentTicks = 0

    private var full: Bool { sheet == .send }

    private var cap: CGFloat {
        if full { return screenHeight - CheinSpace.cta }
        return screenHeight * (large ? 0.92 : 0.62)
    }

    var body: some View {
        L14SheetRouter(
            sheet: sheet,
            session: session,
            drag: $drag,
            panelHeight: measured,
            tracksDrag: front,
            maxHeight: cap,
            onDragChange: { offset in
                guard front else { return }
                lift.offset = offset
                lift.span = measured
            },
            onDragEnd: { projected, span, velocity in
                guard front else { return }
                if projected > span * 0.45 {
                    session.chime(.light)
                    let motion = velocity == 0 ? CheinMotion.sheet : L14Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) {
                        drag = span
                        if session.sheetBehind.isEmpty { lift.offset = span }
                        session.closeSheet(animated: false)
                    }
                } else {
                    let grow = projected < -CheinSpace.sectionTop - CheinRadius.s && !large && !full
                    if grow { detentTicks += 1 }
                    let motion = velocity == 0 ? CheinMotion.pop : L14Feel.spring(response: 0.36, dampingFraction: 0.78, velocity: velocity)
                    withAnimation(motion) {
                        if grow { large = true }
                        drag = 0
                        lift.offset = 0
                    }
                }
            },
            onGrabberTap: {
                guard front, !full else { return }
                detentTicks += 1
                withAnimation(CheinMotion.sheet) { large.toggle() }
            },
            onScrolledIn: {
                guard front, !large, !full else { return }
                withAnimation(CheinMotion.sheet) { large = true }
            }
        )
        .frame(maxWidth: .infinity)
        .frame(minHeight: full ? cap : nil, alignment: .top)
        .background(.ultraThinMaterial, in: shape)
        .overlay { shape.stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5) }
        .clipShape(shape)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { measured = max(geo.size.height, 1) }
                    .onChange(of: geo.size.height) { _, next in measured = max(next, 1) }
            }
        }
        .padding(.horizontal, full ? 0 : CheinRadius.xs)
        .padding(.bottom, full ? 0 : CheinRadius.xs)
        .brightness(front ? 0 : -0.2)
        .scaleEffect(front ? 1 : 0.92, anchor: .bottom)
        .offset(y: front ? drag : -CheinRadius.xs)
        .allowsHitTesting(front)
        .accessibilityHidden(!front)
        .transition(.move(edge: .bottom))
        .animation(CheinMotion.sheet, value: front)
        .cheinHaptic(.selection, trigger: detentTicks)
        .onChange(of: front) { _, isFront in
            guard isFront else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { drag = 0 }
        }
    }

    private var shape: RoundedRectangle {
        CheinRadius.continuous(CheinRadius.sheet)
    }
}

extension L14Route {
    var hasCompactInvoiceLayout: Bool {
        pageID == "invoice-list" || pageID == "invoice-detail" || pageID == "invoice-title-edit" ||
            pageID == "invoice-apply" || pageID == "invoice-titles"
    }

    private var hasCompactNavigation: Bool { hasCompactInvoiceLayout || pageID == "points-history" }

    fileprivate var navigationHeight: CGFloat {
        hasCompactNavigation ? CheinHit.minimum : CheinSpace.rowHeight
    }

    @MainActor @ViewBuilder
    fileprivate var pageGround: some View {
        if hasCompactNavigation { CheinAmbientGround() } else { CheinColor.ground }
    }

    fileprivate var hasGrowthNavigation: Bool { pageID == "complaint" || pageID == "growth" }
}

struct L14Host: View {
    @ObservedObject var session: L14Session
    @State private var collapsed = false
    @State private var backDrag: CGFloat = 0
    @State private var screenWidth: CGFloat = 1
    @State private var peek: L14Session?
    @State private var innerNavigation = false

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            if let peek, backDrag > 0 {
                let progress = min(1, backDrag / max(screenWidth, 1))
                L14PeekScreen(session: peek)
                    .offset(x: -screenWidth * 0.3 * (1 - progress))
                    .brightness(-0.2 * (1 - progress))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // Keep the route's transition z-index local so it never covers a sheet or alert.
            ZStack { screen }
                .onPreferenceChange(CheinInnerNavigation.self) { innerNavigation = $0 }
                .accessibilityHidden(session.sheet != nil || session.dialog != nil || session.showContact)
            L14SheetStack(session: session)
                .accessibilityHidden(session.dialog != nil || session.showContact)
            if session.sheet == .more {
                L14MoreMenu(session: session)
            }
            L14DialogLayer(session: session)
            if let toast = session.toastText {
                VStack {
                    Text(toast)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side + 2)
                        .frame(minWidth: CheinSpace.rowHeight * 2, minHeight: CheinSpace.cta - CheinSpace.side)
                        .background(CheinColor.settingsGround, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                        .id(session.toastID)
                        .transition(.modifier(
                            active: L14ToastModifier(shown: false),
                            identity: L14ToastModifier(shown: true)
                        ))
                    Spacer()
                }
                .allowsHitTesting(false)
                .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .cheinWithdrawalContact(isPresented: $session.showContact)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.routes.count > 1) }
        .onDisappear { session.newTitleDraft = nil }
        // Live data: each time a page comes to the top (push, back, first show) it re-reads its data.
        .task(id: session.route.token) { await session.liveLoad() }
        .coordinateSpace(name: "l14")
        .onPreferenceChange(L14TitleYKey.self) { y in
            let next = y < CheinSpace.hit && y != 0
            if next != collapsed { collapsed = next }
        }
        .task(id: session.toastID) {
            let token = session.toastID
            guard session.toastText != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if session.toastID == token { session.toastText = nil }
        }
        .cheinHaptic(.success, trigger: session.successTick)
        .cheinHaptic(.warning, trigger: session.warningTick)
        .cheinHaptic(.error, trigger: session.errorTick)
        .cheinHaptic(.selection, trigger: session.selectionTick)
        .cheinHaptic(.light, trigger: session.lightTick)
        .animation(CheinMotion.pop, value: session.toastID)
        .animation(CheinMotion.pop, value: session.toastText)
    }

    private var screen: some View {
        VStack(spacing: 0) {
            if !session.route.hasGrowthNavigation { nav }
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background { session.route.pageGround }
        .shadow(color: CheinColor.settingsGround.opacity(backDrag > 0 ? 0.5 : 0), radius: CheinSpace.titleToContent, x: -CheinRadius.s)
        .id(session.route.token)
        .zIndex(Double(session.routes.count))
        .transition(.asymmetric(
            insertion: session.pushing ? .move(edge: .trailing) : parallax,
            removal: session.pushing ? parallax : .move(edge: .trailing)
        ))
        .offset(x: backDrag)
        .animation(CheinMotion.push, value: session.route.token)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { screenWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, width in screenWidth = width }
            }
        }
        .simultaneousGesture(edgeSwipe)
    }

    /// The page under a push sits 30% to the left and a little darker (proto.js `.under`).
    private var parallax: AnyTransition {
        .modifier(
            active: L14ParallaxModifier(shift: -screenWidth * 0.3, dim: 0.2),
            identity: L14ParallaxModifier(shift: 0, dim: 0)
        )
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .global)
            .onChanged { value in
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard dx > abs(dy), dx > 0 else { return }
                if peek == nil { peek = session.peek() }
                backDrag = dx
            }
            .onEnded { value in
                let velocity = value.velocity.width
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else {
                    if backDrag != 0 {
                        let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L14Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                        withAnimation(motion) { backDrag = 0 }
                    }
                    return
                }
                let projected = value.predictedEndTranslation.width
                if projected > screenWidth * 0.5 {
                    session.chime(.light)
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L14Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) {
                        backDrag = screenWidth
                    } completion: {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            if canSwipe { session.back(animation: nil) }
                            backDrag = 0
                            peek = nil
                        }
                    }
                } else {
                    session.chime(.selection)
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L14Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { backDrag = 0 } completion: { peek = nil }
                }
            }
    }

    private var canSwipe: Bool {
        session.routes.count > 1 && session.sheet == nil && session.dialog == nil && session.sheetBehind.isEmpty
            && !session.showContact && !innerNavigation
    }

    private var nav: some View {
        ZStack {
            Text(session.largeTitle())
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.rowHeight)
                .opacity(collapsed ? 1 : 0)
                .accessibilityHidden(!collapsed)
            HStack(spacing: 0) {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
                trailing
            }
        }
        .padding(.horizontal, session.route.hasCompactInvoiceLayout ? CheinSpace.side : CheinRadius.xs)
        .frame(minHeight: session.route.navigationHeight)
        .animation(CheinMotion.glass, value: collapsed)
    }

    @ViewBuilder
    private var trailing: some View {
        switch session.route.pageID {
        case "invoice-list":
            L14IconButton(system: "ellipsis", label: session.t(L14Copy.more), glass: true) { session.present(.more) }
                .opacity(session.sheet == .more ? 0 : 1)
                .animation(CheinMotion.glass, value: session.sheet == .more)
        case "invoice-title-edit":
            if session.route.state == "edit" {
                L14IconButton(system: "trash", label: session.t(L14Copy.deleteTitle), glass: true) {
                    session.ask(.deleteTitle(session.route.titleID ?? "h1"))
                }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        case "points-history":
            L14IconButton(system: "info.circle", label: session.t(L14Copy.rules), glass: true) { session.present(.rules) }
        case "withdraw-history":
            L14IconButton(system: "plus", label: session.t(L14Copy.startWithdraw), glass: true) { session.go("withdraw-apply") }
        case "withdraw-apply":
            L14TextNavButton(title: session.t(L14Copy.records)) { session.go("withdraw-history") }
        default:
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    private var localBack: (@MainActor @Sendable () -> Void)? {
        guard session.route.hasGrowthNavigation, session.routes.count > 1 else { return nil }
        let token = session.route.token
        return { [weak session] in
            guard session?.route.token == token, (session?.routes.count ?? 0) > 1 else { return }
            session?.back()
        }
    }

    private var page: some View {
        L14PageSwitch(session: session)
            .environment(\.cheinLocalBack, localBack.map { back in { @MainActor @Sendable in back() } })
    }
}

/// `.under` / swipe-back painting for the page below the top one.
struct L14ParallaxModifier: ViewModifier {
    let shift: CGFloat
    let dim: Double

    func body(content: Content) -> some View {
        content
            .offset(x: shift)
            .brightness(-dim)
    }
}

/// The previous page, drawn still under an edge swipe.
struct L14PeekScreen: View {
    @ObservedObject var session: L14Session

    var body: some View {
        VStack(spacing: 0) {
            if !session.route.hasGrowthNavigation {
                HStack(spacing: 0) {
                    if session.routes.count > 1 {
                        CheinBackButton {}
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, session.route.hasCompactInvoiceLayout ? CheinSpace.side : CheinRadius.xs)
                .frame(minHeight: session.route.navigationHeight)
            }
            L14PageSwitch(session: session)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background { session.route.pageGround }
    }
}

struct L14PageSwitch: View {
    @ObservedObject var session: L14Session

    var body: some View {
        switch session.route.pageID {
        case "invoice-list":
            L14InvoiceList(session: session).id(session.route.token)
        case "invoice-apply":
            L14InvoiceApply(session: session).id(session.route.token)
        case "invoice-detail":
            L14InvoiceDetail(session: session).id(session.route.token)
        case "invoice-titles":
            L14InvoiceTitles(session: session).id(session.route.token)
        case "invoice-title-edit":
            L14InvoiceTitleEdit(session: session).id(session.route.token)
        case "points-history":
            L14PointsHistory(session: session).id(session.route.token)
        case "withdraw-history":
            L14WithdrawHistory(session: session).id(session.route.token)
        case "withdraw-apply":
            L14WithdrawApply(session: session).id(session.route.token)
        default:
            CheinRoutedPage(id: session.route.pageID, state: session.route.state, params: session.route.params).id(session.route.token)
        }
    }
}

/// `.toast`: a black capsule that drops from the island, growing from 0.6 × 0.5 while it fades in.
struct L14ToastModifier: ViewModifier {
    let shown: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: shown ? 1 : 0.6, y: shown ? 1 : 0.5, anchor: .top)
            .offset(y: shown ? 0 : -CheinSpace.titleToContent * 2)
            .opacity(shown ? 1 : 0)
    }
}

import CheinRoute
import SwiftUI
import CheinDesign

/// Layout sizes composed only from CheinDesign tokens.
/// The prototype's rpx sizes are not tokens. The nearest sum is used, and the gap is noted in the lane summary.
enum L04Metric {
    /// Square tile ~160pt. Two row heights plus two side insets = 156.
    static var tile: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side + CheinSpace.side }
    /// Photo card ~320pt wide. Five row heights = 310.
    static var photoWidth: CGFloat {
        CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight
    }
    /// Photo card ~207pt tall. Three row heights plus the title gap = 210.
    static var photoHeight: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.titleToContent }
    /// Fog map ~230pt. Three row heights plus a CTA = 238.
    static var map: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.cta }
    /// History card map ~170pt. Two row heights plus a CTA = 176.
    static var cardMap: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.cta }
    /// Monthly chart ~150pt. Two row heights plus the title gap = 148.
    static var chart: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.titleToContent }
    /// QR field ~229pt. Three row heights plus the title gap and a side inset = 226.
    static var qr: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.titleToContent + CheinSpace.side }
    /// Seal ~168pt. Two row heights plus a side inset = 140. Nearest stack that stays a stamp, not a page.
    static var seal: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side }
    /// Mailbox drop threshold is 200pt. Three row heights plus a side inset = 202.
    static var drop: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side }
    /// Shutter. One row height plus a side inset = 78.
    static var shutter: CGFloat { CheinSpace.rowHeight + CheinSpace.side }
    /// City-stamp mailbox picture, 150pt wide in the prototype. Two row heights plus the title gap = 148.
    static var mailbox: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.titleToContent }
    /// Replay map ~240pt. Same stack as the fog map.
    static var replay: CGFloat { map }
}

func L04Font(_ style: CheinTextStyle, weight: Font.Weight? = nil, italic: Bool = false) -> Font {
    let base = Font.chein(style, weight: weight)
    return italic ? base.italic() : base
}

extension View {
    func l04Wrap(_ alignment: TextAlignment = .leading) -> some View {
        multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }

    func l04Fill(_ color: Color) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color.ignoresSafeArea())
    }
}

struct L04Step: Identifiable, Hashable {
    let id: UUID
    var pageID: String
    var state: String
    /// The prototype's `data-params`, handed to the owning lane when the page lives elsewhere.
    var params: [String: String] = [:]
}

@MainActor
final class L04Session: ObservableObject {
    @Published var path: [L04Step] = []
    @Published var toast: CheinCopy?
    @Published var toastTick = 0
    @Published var shareOpen = false
    /// How far the top sheet's scrim has faded, from 1 (rest) to 0 (dragged away).
    @Published var sheetScrim: CGFloat = 0
    @Published var overlayTick = 0
    @Published var sealTick = 0
    @Published var successTick = 0
    @Published var warningTick = 0
    @Published var placeID = "p1"

    func open(_ id: String, state: String = "normal", params: [String: String] = [:]) {
        let step = L04Step(id: UUID(), pageID: CheinLink.to(id), state: state, params: params)
        withAnimation(CheinMotion.push) { path.append(step) }
    }

    func selectPlace(_ id: String) {
        placeID = id
    }

    func pop() {
        if path.isEmpty == false {
            withAnimation(CheinMotion.push) { path.removeLast() }
        } else {
            CheinRoute.exitRoute()
        }
    }

    /// Closes every presented surface, matching a tap whose outcome leaves the overlay.
    func dismissOverlays() {
        shareOpen = false
        sheetScrim = 0
        overlayTick += 1
    }

    func say(_ copy: CheinCopy) {
        toast = copy
        toastTick += 1
    }

    func presentShare() { shareOpen = true }

    func seal() { sealTick += 1 }
    func succeed() { successTick += 1 }
    func warn() { warningTick += 1 }
}

struct L04Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L04Hit<Label: View>: View {
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            label()
        }
        .buttonStyle(L04Press())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L04Chip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    @State private var taps = 0

    /// `.chips button`: a 36pt pill, 16pt in, 15pt medium on 8% white with a 14% hairline;
    /// selected is the white pill with near-black semibold text. The 44pt hit area wraps it.
    var body: some View {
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
                    Capsule().strokeBorder(isOn ? Color.clear : CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Capsule())
                .animation(CheinMotion.glass, value: isOn)
        }
        .buttonStyle(L04Press())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// Dims the page behind every sheet. Sheets themselves sit above this dim.
struct L04SheetBackdrop: View {
    var level: CGFloat
    var onTap: () -> Void

    var body: some View {
        CheinColor.settingsGround
            .opacity(0.45 * min(1, max(0, level)))
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { if level > 0.2 { onTap() } }
            .allowsHitTesting(level > 0.05)
    }
}

/// A bottom sheet. It presents and dismisses with CheinMotion.sheet (or .pop for a small menu).
/// Dragging the grabber or the header follows the finger. Past half the height it dismisses; otherwise it snaps back.
struct L04Panel<Content: View>: View {
    @Binding var isPresented: Bool
    var covered: Bool = false
    var pop: Bool = false
    var reportsScrim: Bool = true
    var onLevel: (CGFloat) -> Void = { _ in }
    @ViewBuilder var content: () -> Content

    @Environment(\.cheinLang) private var lang
    @State private var rendered = false
    @State private var offset: CGFloat = 0
    @State private var glass = false
    @State private var height: CGFloat = 1
    @State private var dragging = false
    @State private var flickTick = 0
    @State private var flickIn = false
    @State private var flickGave = false
    @State private var releaseV: CGFloat = 0
    @State private var dismissTask: Task<Void, Never>?
    @State private var holdOpen = false

    private var motion: Animation { pop ? CheinMotion.pop : CheinMotion.sheet }

    private func releaseMotion(_ velocity: CGFloat) -> Animation {
        if velocity == 0 { return motion }
        return L04Feel.spring(response: pop ? 0.36 : 0.33, dampingFraction: pop ? 0.78 : 1, velocity: velocity)
    }

    private var scrimAmount: CGFloat {
        let travel = max(height, 1)
        return min(1, max(0, 1 - max(0, offset) / travel))
    }

    var body: some View {
        Group {
            if rendered {
                VStack(spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textPrimary.opacity(0.3))
                        .frame(width: CheinSpace.titleToContent + CheinRadius.m, height: CheinRadius.xs / 2)
                        .padding(.top, CheinRadius.s)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .accessibilityLabel(L04Copy.adjustHeight.text(lang))
                    content()
                }
                .background {
                    CheinRadius.continuous(CheinRadius.sheet)
                        .fill(.ultraThinMaterial)
                        .opacity(glass ? 1 : 0)
                        .animation(CheinMotion.glass, value: glass)
                }
                .background(CheinColor.surface.opacity(0.66), in: CheinRadius.continuous(CheinRadius.sheet))
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs)
                .background(heightReader)
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .offset(y: covered ? -CheinSpace.side : 0)
                .offset(y: offset)
                .allowsHitTesting(covered == false)
                .animation(CheinMotion.sheet, value: covered)
                .gesture(drag)
                .onChange(of: offset) { _, _ in publish() }
                .onChange(of: reportsScrim) { _, _ in publish() }
            }
        }
        .cheinHaptic(.light, trigger: flickTick)
        .onAppear { if isPresented { present() } }
        .onChange(of: isPresented) { _, show in
            if show {
                if holdOpen {
                    holdOpen = false
                    return
                }
                present()
            } else {
                dismiss()
            }
        }
    }

    private var heightReader: some View {
        GeometryReader { proxy in
            Color.clear.preference(key: L04HeightKey.self, value: proxy.size.height)
        }
        .onPreferenceChange(L04HeightKey.self) { height = max($0, 1) }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard value.startLocation.y < CheinSpace.fieldHeight + CheinHit.minimum else { return }
                dismissTask?.cancel()
                let raw = value.translation.height
                let cap = max(height, 1)
                let inside = raw > cap * 0.45
                if inside && !flickIn {
                    flickIn = true
                    flickGave = true
                    flickTick += 1
                } else if !inside {
                    flickIn = false
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    dragging = true
                    offset = L04Feel.resist(raw, range: 0...cap)
                }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                flickIn = false
                // A throw projected past 45 % closes. The light tick lands on entering that zone.
                let projected = value.predictedEndTranslation.height
                let velocity = value.velocity.height
                if projected > height * 0.45 {
                    releaseV = velocity
                    if !flickGave { flickTick += 1 }
                    flickGave = false
                    if isPresented {
                        isPresented = false
                    } else {
                        dismiss()
                    }
                } else {
                    flickGave = false
                    if isPresented == false {
                        holdOpen = true
                        isPresented = true
                    }
                    withAnimation(releaseMotion(velocity)) { offset = 0 }
                }
            }
    }

    private func present() {
        dismissTask?.cancel()
        offset = CheinSpace.rowHeight * 16
        glass = false
        rendered = true
        releaseV = 0
        Task { @MainActor in
            withAnimation(motion) { offset = 0 }
            withAnimation(CheinMotion.glass) { glass = true }
        }
    }

    private func dismiss() {
        let velocity = releaseV
        releaseV = 0
        withAnimation(releaseMotion(velocity)) { offset = height + CheinSpace.rowHeight }
        withAnimation(CheinMotion.glass) { glass = false }
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(380))
            guard !Task.isCancelled else { return }
            if isPresented == false { rendered = false }
        }
    }

    private func publish() {
        onLevel(reportsScrim && rendered ? scrimAmount : 0)
    }
}

private struct L04HeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct L04Host: View {
    let pageID: String
    let state: String
    let params: [String: String]
    @StateObject private var session = L04Session()
    @State private var sealOn = false
    @State private var edgeX: CGFloat = 0
    @State private var edgeLive = false
    @State private var finishTick = 0
    @State private var cancelTick = 0
    @State private var popTask: Task<Void, Never>?
    @State private var goIn = false
    @State private var goGave = false

    private var topID: String { session.path.last?.pageID ?? pageID }
    private var pageDrawsScrim: Bool { topID == "roam-passport" || topID == "roam-record" }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                L04Router(pageID: pageID, state: state, params: params)
                    .offset(x: baseX(width))
                    .allowsHitTesting(session.path.isEmpty)
                    .accessibilityHidden(!session.path.isEmpty)
                ForEach(Array(session.path.enumerated()), id: \.element.id) { index, step in
                    L04Router(pageID: step.pageID, state: step.state, params: step.params)
                        .offset(x: layerX(index, width))
                        .allowsHitTesting(index == session.path.count - 1)
                        .accessibilityHidden(index != session.path.count - 1)
                        .zIndex(Double(index + 1))
                        .transition(.offset(x: width))
                }
            }
            .animation(edgeLive ? nil : CheinMotion.push, value: session.path.count)
            .overlay(alignment: .leading) {
                Color.clear
                    .frame(width: CheinSpace.titleToContent)
                    .contentShape(Rectangle())
                    .gesture(edgeSwipe(width))
                    .allowsHitTesting(session.path.isEmpty == false)
            }
        }
        .environmentObject(session)
        .cheinHaptic(.success, trigger: session.successTick)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty) }
        .cheinHaptic(.warning, trigger: session.warningTick)
        .cheinHaptic(.heavy, trigger: session.sealTick)
        .cheinHaptic(.light, trigger: finishTick)
        .cheinHaptic(.selection, trigger: cancelTick)
        .overlay(alignment: .bottom) { toast }
        .overlay { if sealOn { L04Seal().transition(.opacity) } }
        .animation(CheinMotion.pop, value: sealOn)
        .overlay {
            if session.shareOpen && pageDrawsScrim == false {
                L04SheetBackdrop(level: session.sheetScrim) { session.shareOpen = false }
            }
        }
        .overlay(alignment: .bottom) {
            L04Panel(isPresented: $session.shareOpen, onLevel: { session.sheetScrim = $0 }) {
                L04ShareSheet()
            }
        }
        .onChange(of: session.toastTick) { _, tick in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1600))
                if session.toastTick == tick { session.toast = nil }
            }
        }
        .onChange(of: session.sealTick) { _, tick in
            guard tick > 0 else { return }
            sealOn = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                if session.sealTick == tick { sealOn = false }
            }
        }
    }

    @ViewBuilder private var toast: some View {
        if let toast = session.toast {
            L04ToastLine(text: toast)
                .padding(.bottom, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func baseX(_ width: CGFloat) -> CGFloat {
        guard session.path.count == 1 else { return 0 }
        let progress = min(1, max(0, edgeX / max(width, 1)))
        return -width * 0.3 * (1 - progress)
    }

    private func layerX(_ index: Int, _ width: CGFloat) -> CGFloat {
        let top = session.path.count - 1
        if index == top { return edgeX }
        if index == top - 1 {
            let progress = min(1, max(0, edgeX / max(width, 1)))
            return -width * 0.3 * (1 - progress)
        }
        return 0
    }

    private func edgeSwipe(_ width: CGFloat) -> some Gesture {
        let limit = max(width, 1)
        return DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                guard session.path.isEmpty == false else { return }
                guard value.startLocation.x < CheinSpace.titleToContent + CheinSpace.side else { return }
                popTask?.cancel()
                let inside = value.translation.width > limit * 0.5
                if inside && !goIn {
                    goIn = true
                    goGave = true
                    finishTick += 1
                } else if !inside {
                    goIn = false
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    edgeLive = true
                    edgeX = L04Feel.resist(value.translation.width, range: 0...limit)
                }
            }
            .onEnded { value in
                guard session.path.isEmpty == false, edgeLive else { return }
                let go = value.predictedEndTranslation.width > limit * 0.5
                let velocity = value.velocity.width
                edgeLive = false
                goIn = false
                if go {
                    if !goGave { finishTick += 1 }
                    goGave = false
                    withAnimation(L04Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)) { edgeX = limit }
                    let token = session.path.last?.id
                    popTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(360))
                        guard !Task.isCancelled else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            if session.path.last?.id == token { session.path.removeLast() }
                            edgeX = 0
                        }
                    }
                } else {
                    if !goGave { cancelTick += 1 }
                    goGave = false
                    withAnimation(L04Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)) { edgeX = 0 }
                }
            }
    }
}

struct L04ToastLine: View {
    let text: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(text.text(lang))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .l04Wrap(.center)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: Capsule())
    }
}

extension View {
    func l04Toast() -> some View {
        overlay(alignment: .bottom) { L04ToastHost() }
    }
}

private struct L04ToastHost: View {
    @EnvironmentObject private var session: L04Session

    var body: some View {
        if let toast = session.toast {
            L04ToastLine(text: toast)
                .padding(.bottom, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct L04Mark: View {
    var symbol: String
    var gold: Bool = false
    var compact: Bool = false

    var body: some View {
        ZStack {
            L04Hexagon()
                .fill(gold ? CheinColor.warning : CheinColor.secondaryFill)
            Image(systemName: symbol)
                .font(.chein(compact ? .caption : .body, weight: .bold))
                .foregroundStyle(gold ? CheinColor.primaryText : CheinColor.textPrimary)
        }
        .frame(
            width: compact ? CheinSpace.titleToContent + CheinRadius.s : CheinSpace.cta,
            height: compact ? CheinHit.minimum : CheinSpace.rowHeight
        )
        .accessibilityHidden(true)
    }
}

struct L04Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        var path = Path()
        path.move(to: CGPoint(x: width * 0.5, y: 0))
        path.addLine(to: CGPoint(x: width, y: height * 0.25))
        path.addLine(to: CGPoint(x: width, y: height * 0.75))
        path.addLine(to: CGPoint(x: width * 0.5, y: height))
        path.addLine(to: CGPoint(x: 0, y: height * 0.75))
        path.addLine(to: CGPoint(x: 0, y: height * 0.25))
        path.closeSubpath()
        return path
    }
}

enum L04Entry: Equatable {
    case local, session(String), missingRecord

    static func resolve(_ id: String, hosted: Bool) -> Self {
        guard hosted else { return .local }
        // roam-passport and roam-history read live data through `L04PassportData` now.
        switch id {
        case "roam-record": return .missingRecord
        default: return .local
        }
    }

    /// The App's run detail for one 漫游记录 row.
    static func recordPath(_ id: String) -> String { "roam-record/" + id }
}

struct L04Router: View {
    @Environment(\.cheinLocalBack) private var localBack
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinSessionPage) private var sessionPage
    let pageID: String
    let state: String
    var params: [String: String] = [:]

    var body: some View {
        switch L04Entry.resolve(pageID, hosted: sessionPage != nil) {
        case .session(let key):
            if let sessionPage, let path = CheinSessionPage.path(for: key) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, { close() })
            } else {
                CheinBackButton { close() }
            }
        case .missingRecord:
            if let sessionPage, let id = params["ts"], !id.isEmpty {
                // MP subpackageRoam/session?sessionId=: the history row's own id (server:<sessionId> or a local ts).
                sessionPage(L04Entry.recordPath(id))
                    .environment(\.cheinLocalBack, { close() })
            } else {
                missingRecord
            }
        case .local:
            localPage
        }
    }

    private var missingRecord: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.thisRoam, back: close)
                L04StateBox(symbol: "point.topleft.down.to.point.bottomright.curvepath",
                            title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory) {
                    session.open(CheinLink.to("roam-history"))
                }
            }
        }
        .l04Fill(CheinColor.ground)
    }

    private func close() {
        if session.path.isEmpty, let localBack { localBack() } else { session.pop() }
    }

    private var localPage: some View {
        Group {
            switch pageID {
            case "roam-passport": PassportPage(state: state)
            case "roam-history": HistoryPage(state: state)
            case "roam-record": RecordPage(state: state, params: params)
            case "city-stamp": CityStampPage(state: state, params: params)
            case "citynode-code":
                CityCodePage(state: state, params: params, hosted: sessionPage != nil)
                    .id(sessionPage != nil)
            case "tools-monthly-recap": MonthlyPage(state: state)
            case "tools-goals": GoalsPage(state: state)
            case "tools-anniversary": AnniversaryPage(state: state)
            case "tools-export": ExportPage(state: state)
            default: CheinRoutedPage(id: pageID, params: params) { PassportPage(state: "error") }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct L04Header: View {
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var showsBack: Bool = true
    var showsShare: Bool = false
    var back: (() -> Void)? = nil
    var titleSpacing: CGFloat = CheinSpace.side
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session

    var body: some View {
        VStack(alignment: .leading, spacing: titleSpacing) {
            HStack(spacing: CheinSpace.side) {
                if showsBack {
                    CheinBackButton { if let back { back() } else { session.pop() } }
                }
                Spacer(minLength: 0)
                if showsShare {
                    L04Hit(haptic: .light) { session.presentShare() } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            // The prototype's nav share control is a dark round button with a hairline rim.
                            .background(CheinColor.surface.opacity(0.72), in: Circle())
                            .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.10), lineWidth: 0.5))
                            .contentShape(Circle())
                    }
                    .accessibilityLabel(Text(L04Copy.share.text(lang)))
                }
            }
            Text(title.text(lang))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            if let subtitle {
                Text(subtitle.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L04StateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var primary: Bool = true
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), kind: primary ? .primary : .secondary, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L04Banner: View {
    let text: CheinCopy
    var actionTitle: CheinCopy? = nil
    /// RJ.banner retry buttons are `data-busy`: the pill dims for 0.9 s, a success haptic lands, then the action runs.
    /// Login buttons push straight away (busy: false).
    var busy: Bool = false
    /// Skip the page margin when the banner already sits inside a padded sheet.
    var flush: Bool = false
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var working = false
    @State private var done = 0

    var body: some View {
        // .§msg: red-tinted strip, red text, red-tinted pill on the right.
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Text(text.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.destructive)
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                L04Hit(haptic: busy ? .selection : .light, action: { tap(action) }) {
                    Text(actionTitle.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.destructive.opacity(0.22), in: Capsule())
                        .opacity(working ? 0.6 : 1)
                }
                .disabled(working)
                .accessibilityValue(Text(working ? L04Copy.loading.text(lang) : ""))
            }
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, flush ? 0 : CheinSpace.side)
        .cheinHaptic(.success, trigger: done)
        .animation(CheinMotion.press, value: working)
    }

    private func tap(_ action: @escaping () -> Void) {
        guard busy else {
            action()
            return
        }
        guard working == false else { return }
        working = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            working = false
            done += 1
            action()
        }
    }
}

struct L04Confirm: View {
    let title: CheinCopy
    var message: CheinCopy? = nil
    let confirm: CheinCopy
    let cancel: CheinCopy
    var destructive: Bool = false
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(0.45)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onCancel() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                if let message {
                    Text(message.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap()
                }
                if destructive {
                    L04Hit(haptic: .light) { onConfirm() } label: {
                        Text(confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                } else {
                    CheinButton(confirm.text(lang), action: onConfirm)
                }
                CheinButton(cancel.text(lang), kind: .secondary, action: onCancel)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
    }
}

struct L04ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var glass = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.share.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    share(L04Copy.wechatFriend, "bubble.left", L04Copy.sentWeChat)
                    share(L04Copy.moments, "sparkle", L04Copy.sharedMoments)
                    share(L04Copy.copyLink, "square.and.arrow.up", L04Copy.linkCopied)
                    share(L04Copy.makePoster, "camera", L04Copy.posterReady)
                    share(L04Copy.saveImage, "square.and.arrow.down", L04Copy.savedPhotos)
                }
                .padding(.vertical, CheinSpace.side)
            }
        }
        .padding(CheinSpace.side)
        .onAppear { withAnimation(CheinMotion.glass) { glass = true } }
    }

    private func share(_ title: CheinCopy, _ symbol: String, _ outcome: CheinCopy) -> some View {
        L04Hit(haptic: .light) {
            session.dismissOverlays()
            session.say(outcome)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(.ultraThinMaterial, in: Circle())
                    .scaleEffect(glass ? 1 : 0.6)
                    .opacity(glass ? 1 : 0)
                Text(title.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .frame(width: CheinSpace.rowHeight)
            }
            .frame(minHeight: CheinHit.minimum)
            .animation(CheinMotion.glass, value: glass)
        }
    }
}

struct L04Seal: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            CheinColor.settingsGround.ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                ZStack {
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinColor.sealInk)
                        .frame(width: L04Metric.seal, height: L04Metric.seal)
                    Text(L04Copy.sealGlyph.zh)
                        .font(L04Font(.largeTitle, weight: .heavy))
                        .foregroundStyle(CheinColor.primaryFill)
                    VStack {
                        Spacer()
                        Text(L04Copy.brand.zh)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .padding(.bottom, CheinSpace.side)
                    }
                    .frame(width: L04Metric.seal, height: L04Metric.seal)
                }
                Text(L04Copy.sealTitle.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(L04Copy.brand.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct L04Bar: View {
    var fraction: CGFloat
    var height: CGFloat = CheinRadius.xs

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width * min(1, max(0, fraction))
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule().fill(CheinColor.primaryFill).frame(width: width)
            }
        }
        .frame(height: height)
        .accessibilityValue(Text("\(Int(fraction * 100))"))
    }
}

struct L04FogMap: View {
    var litCount: Int = 8
    var showsRoute: Bool = false
    var scene: L04MapScene? = nil
    var historyOverview = false
    var walked: CGFloat = 1
    var onPin: ((String) -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    @ViewBuilder var body: some View {
        if let scene {
            city(scene)
        } else {
            grid
        }
    }

    private var grid: some View {
        Canvas { context, size in
            let columns = 4
            let rows = 6
            let cellW = size.width / CGFloat(columns)
            let cellH = size.height / CGFloat(rows)
            for row in 0..<rows {
                for column in 0..<columns {
                    let index = row * columns + column
                    let rect = CGRect(x: CGFloat(column) * cellW, y: CGFloat(row) * cellH, width: cellW, height: cellH)
                    let color = index < litCount ? CheinColor.warning : CheinColor.secondaryFill
                    context.fill(Path(roundedRect: rect, cornerRadius: CheinRadius.xs), with: .color(color))
                }
            }
            if showsRoute {
                var path = Path()
                path.move(to: CGPoint(x: size.width * 0.2, y: size.height * 0.75))
                path.addLine(to: CGPoint(x: size.width * 0.45, y: size.height * 0.55))
                path.addLine(to: CGPoint(x: size.width * 0.7, y: size.height * 0.4))
                path.addLine(to: CGPoint(x: size.width * 0.82, y: size.height * 0.22))
                context.stroke(path, with: .color(CheinColor.warning), lineWidth: CheinRadius.xs / 2)
            }
        }
        .background(CheinColor.surface)
        .accessibilityLabel(Text(L04Copy.litAreas.text(lang)))
    }

    private func city(_ scene: L04MapScene) -> some View {
        let box = box(scene)
        let meet = meet(scene)
        let keys = routeKeys(scene)
        let lit = L04City.lit[litKey(scene)] ?? []
        return GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    river(&context, box: box, size: canvasSize, meet: meet)
                    for index in 0..<L04Copy.mapDistricts.count {
                        let path = polygon(L04City.district(index), box: box, size: canvasSize, meet: meet)
                        let fill = lit.contains(index) ? CheinColor.warning.opacity(0.2) : CheinColor.secondaryFill
                        context.fill(path, with: .color(fill))
                    }
                    for (offset, key) in keys.enumerated() {
                        let full = L04City.route(key)
                        if historyOverview {
                            let color = CheinColor.warning.opacity(offset == 0 ? 0.8 : 0.6)
                            stroke(&context, full, box: box, size: canvasSize, meet: meet, color: color, width: CheinRadius.xs / 2)
                            continue
                        }
                        stroke(&context, full, box: box, size: canvasSize, meet: meet, color: CheinColor.textPrimary.opacity(0.35), width: CheinRadius.xs / 2)
                        let fraction: CGFloat = keys.count == 1 ? walked : 1
                        let tone = offset == 0 ? CheinColor.warning : CheinColor.warning.opacity(0.6)
                        stroke(&context, L04City.walked(full, fraction: fraction), box: box, size: canvasSize, meet: meet, color: tone, width: CheinRadius.xs / 2)
                    }
                }
                if showsLabels(scene) {
                    ForEach(Array(L04Copy.mapDistricts.enumerated()), id: \.offset) { index, name in
                        // The prototype's district names are ~9pt: lit ones near-white, fogged ones faint.
                        Text(name.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(lit.contains(index) ? CheinColor.textPrimary.opacity(0.85) : CheinColor.textTertiary)
                            .fixedSize()
                            .scaleEffect(0.72)
                            .position(L04City.project(L04City.center(index), box: box, size: size, meet: meet))
                    }
                }
                if showsPins(scene) {
                    ForEach(L04Data.places) { place in
                        L04Hit(haptic: .light) { onPin?(place.id) } label: {
                            ZStack {
                                Circle().fill(place.tint).frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                Circle().stroke(CheinColor.textPrimary, lineWidth: CheinRadius.xs / 4).frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                Circle().fill(CheinColor.textPrimary).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .position(L04City.project(place.at, box: box, size: size, meet: meet))
                        .accessibilityLabel(Text(place.name.text(lang)))
                    }
                }
            }
        }
        .background(CheinColor.surface)
        .clipped()
        .accessibilityLabel(Text(L04Copy.cityMap.text(lang)))
    }

    private func box(_ scene: L04MapScene) -> CGRect {
        switch scene {
        case .overview: L04City.historyBox
        case .card: L04City.cardBox
        case .record: L04City.recordBox
        case .share: L04City.shareBox
        }
    }

    private func meet(_ scene: L04MapScene) -> Bool {
        if case .record = scene { return true }
        return false
    }

    private func routeKeys(_ scene: L04MapScene) -> [String] {
        switch scene {
        case .overview: ["live", "c"]
        case .card(let key), .record(let key): [key]
        case .share: ["live"]
        }
    }

    private func litKey(_ scene: L04MapScene) -> String {
        switch scene {
        case .overview: "overview"
        case .card(let key), .record(let key): key
        case .share: "live"
        }
    }

    private func showsLabels(_ scene: L04MapScene) -> Bool {
        if case .record = scene { return true }
        return false
    }

    private func showsPins(_ scene: L04MapScene) -> Bool {
        if case .record = scene { return true }
        return false
    }

    private func polygon(_ points: [CGPoint], box: CGRect, size: CGSize, meet: Bool) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: L04City.project(first, box: box, size: size, meet: meet))
        for point in points.dropFirst() {
            path.addLine(to: L04City.project(point, box: box, size: size, meet: meet))
        }
        path.closeSubpath()
        return path
    }

    private func stroke(_ context: inout GraphicsContext, _ points: [CGPoint], box: CGRect, size: CGSize, meet: Bool, color: Color, width: CGFloat) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: L04City.project(first, box: box, size: size, meet: meet))
        for point in points.dropFirst() {
            path.addLine(to: L04City.project(point, box: box, size: size, meet: meet))
        }
        context.stroke(path, with: .color(color), lineWidth: width)
    }

    private func river(_ context: inout GraphicsContext, box: CGRect, size: CGSize, meet: Bool) {
        let start = CGPoint(x: -10, y: 318)
        let first = curve(start, CGPoint(x: 80, y: 300), CGPoint(x: 140, y: 360), CGPoint(x: 210, y: 352))
        let second = curve(CGPoint(x: 210, y: 352), CGPoint(x: 280, y: 344), CGPoint(x: 330, y: 300), CGPoint(x: 410, y: 330))
        var points = first
        points.append(contentsOf: second.dropFirst())
        stroke(&context, points, box: box, size: size, meet: meet, color: CheinColor.accent.opacity(0.45), width: CheinSpace.titleToContent)
    }

    private func curve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> [CGPoint] {
        (0...8).map { step in
            let t = CGFloat(step) / 8
            let u = 1 - t
            return CGPoint(
                x: u * u * u * a.x + 3 * u * u * t * b.x + 3 * u * t * t * c.x + t * t * t * d.x,
                y: u * u * u * a.y + 3 * u * u * t * b.y + 3 * u * t * t * c.y + t * t * t * d.y
            )
        }
    }
}

struct L04Legend: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // `.§legend`: 12pt gap, 9pt dots, 5/10 padding on a 60% black pill.
        HStack(spacing: CheinRadius.s) {
            key(CheinColor.warning, L04Copy.litAreas)
            key(CheinColor.textTertiary, L04Copy.fogRemains)
        }
        .font(.chein(.caption))
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, CheinRadius.xs + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.xs / 2 + 1)
        .background(CheinColor.settingsGround.opacity(0.6), in: Capsule())
    }

    private func key(_ color: Color, _ label: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            Circle().fill(color).frame(width: CheinRadius.xs + 1, height: CheinRadius.xs + 1)
            Text(label.text(lang)).l04Wrap()
        }
    }
}

struct L04IconRow: View {
    let symbol: String
    let title: String
    var subtitle: String? = nil
    var tint: Color = CheinColor.warning
    let action: () -> Void

    var body: some View {
        L04Hit(haptic: .light, action: action) {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: symbol)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    if let subtitle {
                        Text(subtitle)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .l04Wrap()
                    }
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
    }
}

struct L04SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .l04Wrap()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct L04BusyButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var busyTitle: CheinCopy? = nil
    var enabled: Bool = true
    var disabledReason: CheinCopy? = nil
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var busy = false

    var body: some View {
        Group {
            if busy {
                ProgressView()
                    .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            } else {
                CheinButton(
                    title.text(lang),
                    kind: kind,
                    enabled: enabled,
                    disabledReason: enabled ? nil : disabledReason?.text(lang),
                    haptic: .medium
                ) {
                    busy = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(900))
                        session.succeed()
                        busy = false
                        action()
                    }
                }
            }
        }
        .accessibilityLabel(Text((busy ? (busyTitle ?? L04Copy.loading) : title).text(lang)))
    }
}

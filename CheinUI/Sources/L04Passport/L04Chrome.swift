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
    /// How many native sheets are stacked; the topmost one hosts the share sheet.
    @Published var sheetLevel = 0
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

extension View {
    /// A C (`.medium`) or D (`.tall`) system sheet; the top sheet also hosts the passport share sheet.
    func l04Sheet<Sheet: View>(
        isPresented: Binding<Bool>,
        kind: CheinPresentationKind = .medium,
        @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        modifier(L04SheetModifier(isPresented: isPresented, kind: kind, sheet: content))
    }
}

private struct L04SheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let kind: CheinPresentationKind
    let sheet: () -> Sheet
    @EnvironmentObject private var session: L04Session
    @Environment(\.l04SheetLevel) private var level

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            sheet()
                .cheinPresentation(kind)
                .environment(\.l04SheetClose, { isPresented = false })
                .overlay { L04ShareLayer(session: session, level: level + 1) }
                .environment(\.l04SheetLevel, level + 1)
                .onAppear { session.sheetLevel = level + 1 }
                .onDisappear { session.sheetLevel = level }
                .environmentObject(session)
        }
    }
}

private struct L04SheetLevelKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    var l04SheetLevel: Int {
        get { self[L04SheetLevelKey.self] }
        set { self[L04SheetLevelKey.self] = newValue }
    }
}

/// The share sheet (C), presented by whichever layer is on top.
struct L04ShareLayer: View {
    @ObservedObject var session: L04Session
    let level: Int

    var body: some View {
        if session.sheetLevel == level {
            Color.clear
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .sheet(isPresented: $session.shareOpen) {
                    L04ShareSheet()
                        .cheinPresentation(.medium)
                        .environmentObject(session)
                }
        }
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
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // Each step is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            L04Router(pageID: pageID, state: state, params: params)
        } destination: { push in
            L04PushedStep(push: push, session: session)
        } chrome: { content in
            L04PageChrome(session: session) { content }
        }
        .cheinHaptic(.success, trigger: session.successTick)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty) }
        .cheinHaptic(.warning, trigger: session.warningTick)
        .cheinHaptic(.heavy, trigger: session.sealTick)
        .overlay { L04ShareLayer(session: session, level: 0) }
        .onChange(of: session.toastTick) { _, tick in
            // The line is gone after 1.6 s and never takes the focus: VoiceOver says it.
            if let toast = session.toast { AccessibilityNotification.Announcement(toast.text(lang)).post() }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1600))
                if session.toastTick == tick { session.toast = nil }
            }
        }
    }

    /// The steps as the lane path; a system pop drops those steps from the session.
    private var pushes: Binding<[L04Push]> {
        let session = session
        return Binding(
            get: { session.path.map { L04Push(id: $0.id) } },
            set: { next in
                let kept: Set<UUID> = Set(next.map(\.id))
                let left: [L04Step] = session.path.filter { kept.contains($0.id) }
                if left.count != session.path.count { session.path = left }
            }
        )
    }
}

struct L04Push: Hashable {
    let id: UUID
}

private enum L04PushedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A step this lane pushed onto the navigation stack: the system bar and back pop it.
    var l04Pushed: Bool {
        get { self[L04PushedKey.self] }
        set { self[L04PushedKey.self] = newValue }
    }
}

/// A pushed step, read live from the session.
private struct L04PushedStep: View {
    let push: L04Push
    @ObservedObject var session: L04Session

    var body: some View {
        if let step = session.path.first(where: { $0.id == push.id }) {
            L04Router(pageID: step.pageID, state: step.state, params: step.params)
                .environment(\.l04Pushed, true)
        }
    }
}

/// The lane's toast and seal, on every page it shows.
private struct L04PageChrome<Content: View>: View {
    @ObservedObject var session: L04Session
    @ViewBuilder let content: Content
    @State private var sealOn = false

    var body: some View {
        content
            .environmentObject(session)
            .overlay(alignment: .bottom) { toast }
            .overlay { if sealOn { L04Seal().transition(.opacity) } }
            .animation(CheinMotion.pop, value: sealOn)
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
    case local, session(String), missingRecord, officialEvent

    /// `record`: the app registered `L04RecordData`: roam-record is the native page with the real walk (std-roam-1223).
    static func resolve(_ id: String, hosted: Bool, record: Bool = false) -> Self {
        guard hosted else { return .local }
        // roam-passport and roam-history read live data through `L04PassportData` now.
        switch id {
        case "roam-record": return record ? .local : .missingRecord
        // QA-259 (owner 12-19 #1): the 官方活动 tile opens the live official event (MP onPassportPlayTap('event')),
        // never the checkout lane's id-less unavailable page.
        case "official-detail": return .officialEvent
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
        switch L04Entry.resolve(pageID, hosted: sessionPage != nil, record: L04RecordWire.data != nil) {
        case .session(let key):
            if let sessionPage, let path = CheinSessionPage.path(for: key) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, { close() })
            } else {
                CheinBackButton { close() }
            }
        case .officialEvent:
            if let sessionPage {
                sessionPage(CheinSessionPage.roamOfficialEvent)
                    .environment(\.cheinLocalBack, { close() })
            } else {
                localPage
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
            case "roam-record":
                if let data = L04RecordWire.data {
                    RecordLivePage(data: data, recordID: params["ts"].flatMap { $0.isEmpty ? nil : $0 })
                } else if CheinData.samplesAllowed {
                    RecordPage(state: state, params: params)
                } else {
                    RecordMissingPage()
                }
            case "city-stamp":
                // Every way in asks the gate; a link that still lands here while it is closed says so at once.
                if CheinCityStampGate.isOpen { CityStampPage(state: state, params: params) } else { CityStampClosedPage() }
            case "citynode-code":
                // std-poi-detail-1223: hosted with the app's code source and a node id, the server's code; otherwise the
                // missing-param box (hosted) or the sample card (previews). `@live` (DEBUG): the live page, scripted.
                if L04CityCodeLiveSample.shows(state) {
                    CityCodeLivePage(data: L04CityCodeLiveSample.data, poiID: L04CityCodeLiveSample.poiID)
                } else if sessionPage != nil, let code = L04CityCodeWire.data, let poi = L04CityCodeWire.poiID(params["poiId"]) {
                    CityCodeLivePage(data: code, poiID: poi)
                        .id(poi)
                } else {
                    CityCodePage(state: state, params: params, hosted: sessionPage != nil)
                        .id(sessionPage != nil)
                }
            case "tools-monthly-recap": MonthlyPage(state: state)
            case "tools-goals": GoalsPage(state: state)
            case "tools-anniversary": AnniversaryPage(state: state)
            case "tools-export": ExportPage(state: state)
            case "passport-sets": L04PassportSetsPage(state: state)
            case "stamp-set": L04StampSetPage(state: state)
            case "set-reward": L04SetRewardPage(state: state)
            case "stamp-earn":
                // A cover reached as a route: the cover is the page; closing it leaves this step.
                L04CoverLauncher(close: { close() }) {
                    L04StampEarnPage(initial: state) {}
                        .environmentObject(session)
                }
            default: CheinRoutedPage(id: pageID, params: params) { PassportPage(state: "error") }
            }
        }
    }
}

struct L04Header: View {
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var showsBack: Bool = true
    var showsShare: Bool = false
    var back: (() -> Void)? = nil
    var titleSpacing: CGFloat = CheinSpace.side
    /// The trailing share opens this instead of the generic share sheet (本次漫游 → 分享足迹卡).
    var onShare: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.l04HasSystemBack) private var hasSystemBack
    @EnvironmentObject private var session: L04Session

    var body: some View {
        // A VStack, not a Group: with no subtitle a Group has no children and its title / toolbar modifiers vanish.
        VStack(alignment: .leading, spacing: 0) {
            if let subtitle {
                Text(subtitle.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .navigationTitle(title.text(lang))
        .l04LargeTitle()
        .toolbar {
            if showsBack && !hasSystemBack {
                ToolbarItem(placement: .l04Lead) {
                    CheinBackButton { if let back { back() } else { session.pop() } }
                }
            }
            if showsShare {
                // A share must carry the page: the app's brand and link alone are no share, so without the page's
                // own `onShare` only the preview shares (its prototype sheet); Release draws no 分享.
                if onShare != nil || CheinData.samplesAllowed {
                    ToolbarItem(placement: .l04Trail) {
                        Button { if let onShare { onShare() } else { session.presentShare() } } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(Text(L04Copy.share.text(lang)))
                    }
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// The page sits on a navigation stack above another page, so the system bar already has a back.
    var l04HasSystemBack: Bool { l04Pushed || cheinPushedPage }
}

extension ToolbarItemPlacement {
    static var l04Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l04Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l04LargeTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }

    /// A bar title with a line under it (`city-stamp`): inline, the page draws the two lines in `.principal`.
    @ViewBuilder
    func l04InlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

struct L04StateBox: View {
    /// `card`: the lane's filled card. `halo`: the 12-20 reference box (64 pt tile in two rings, no card, auto-width
    /// pill). `plain`: RJ.error as referenced (no glyph, no card, auto-width pill).
    enum Style { case card, halo, plain }
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var primary: Bool = true
    var style: Style = .card
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if style == .card {
            cardBody
        } else {
            VStack(spacing: 0) {
                if style == .halo {
                    L04HaloTile(symbol: symbol)
                        .padding(.bottom, CheinRadius.card - 2)
                }
                Text(title.text(lang))
                    // The load error (`plain`) is semibold, the halo box bold.
                    .font(.chein(.title3, weight: style == .plain ? .semibold : .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                if let detail {
                    Text(detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                        .frame(maxWidth: 260)
                        .padding(.top, CheinRadius.xs)
                }
                if let actionTitle, let action {
                    L04Hit(haptic: .medium, action: action) {
                        Text(actionTitle.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                            .l04Wrap(.center)
                            .padding(.horizontal, CheinSpace.side + 6)
                            .frame(minHeight: CheinHit.minimum)
                            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    }
                    .padding(.top, CheinRadius.card + 2)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.sectionTop)
            // RJ.error (plain) sits in the upper third of the page in the references.
            .padding(.top, style == .plain ? CheinSpace.rowHeight * 1.6 : 0)
        }
    }

    private var cardBody: some View {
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

/// The proto.js state icon: a 64 pt raised tile with a hairline edge and a drop shadow, inside two faint rings.
struct L04HaloTile: View {
    let symbol: String
    private static let tile: CGFloat = 64
    private static let inner: CGFloat = 104
    private static let outer: CGFloat = 148

    var body: some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(.chein(.title3, weight: .semibold))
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
            .accessibilityHidden(true)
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
        CheinAlertHost(
            title.text(lang),
            message: message?.text(lang),
            actions: [CheinPopupAction(confirm.text(lang), role: destructive ? .destructive : .standard, action: onConfirm)],
            cancel: cancel.text(lang),
            onClose: onCancel
        )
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
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                CheinShareTargets(title: L04Copy.cityFog.text(lang), text: L04Copy.cityFog.text(lang), link: CheinShareLink.link()) {
                    session.dismissOverlays()
                    session.say(CheinShareTargets.copied)
                }
                .padding(.vertical, CheinSpace.side)
            } else {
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
        }
        .padding(CheinSpace.side)
        .cheinSheetBody()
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
                        .fill(CheinPaper.seal)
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

    /// `RJ.map` (approved HTML, measured in the browser): streets, blocks, river, the glow of lit districts, dotted fog
    /// over the rest, names, the route and its pins. Everything is drawn in map units and fills the card (`slice`).
    private func city(_ scene: L04MapScene) -> some View {
        let box = box(scene)
        let keys = routeKeys(scene)
        let lit = L04City.lit[litKey(scene)] ?? []
        return GeometryReader { geo in
            let size = geo.size
            let scale = L04City.scale(box: box, size: size)
            ZStack {
                L04CityGround(box: box, lit: lit).equatable()
                if showsLabels(scene) {
                    ForEach(Array(L04Copy.mapDistricts.enumerated()), id: \.offset) { index, name in
                        Text(name.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(lit.contains(index) ? CheinRoamMap.litName : CheinRoamMap.fogName)
                            .fixedSize()
                            .position(L04City.project(L04City.center(index), box: box, size: size))
                            .offset(y: -4.3 * scale) // SVG text stands on its baseline
                    }
                    // Names belong to the drawing: they keep the size of the map.
                    .dynamicTypeSize(.large)
                    .allowsHitTesting(false)
                }
                Canvas { context, canvasSize in
                    L04City.fit(&context, box: box, size: canvasSize)
                    for key in keys {
                        let full = L04City.route(key)
                        context.stroke(Self.line(full), with: .color(CheinRoamMap.routeBase), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 9]))
                        let fraction: CGFloat = keys.count == 1 ? walked : 1
                        guard fraction > 0 else { continue }
                        context.drawLayer { layer in
                            layer.addFilter(.shadow(color: CheinRoamMap.route.opacity(0.6), radius: 6))
                            layer.stroke(Self.line(L04City.walked(full, fraction: fraction)), with: .color(CheinRoamMap.route),
                                         style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
                .allowsHitTesting(false)
                if showsPins(scene) {
                    ForEach(L04Data.places) { place in
                        L04Hit(haptic: .light) { onPin?(place.id) } label: {
                            ZStack {
                                Circle().fill(CheinRoamMap.pinHalo).frame(width: 34 * scale, height: 34 * scale)
                                Circle().fill(CheinRoamMap.pin(place.id)).frame(width: 22 * scale, height: 22 * scale)
                                Circle().stroke(Color.white, lineWidth: 2.5 * scale).frame(width: 22 * scale, height: 22 * scale)
                                Circle().fill(Color.white).frame(width: 6.8 * scale, height: 6.8 * scale)
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .position(L04City.project(place.at, box: box, size: size))
                        .accessibilityLabel(Text(place.name.text(lang)))
                    }
                }
            }
        }
        .background(CheinRoamMap.street)
        .clipped()
        .accessibilityLabel(Text(L04Copy.cityMap.text(lang)))
    }

    private static func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        return path
    }

    private func box(_ scene: L04MapScene) -> CGRect {
        switch scene {
        case .overview: L04City.historyBox
        case .card: L04City.cardBox
        case .record: L04City.recordBox
        case .share: L04City.shareBox
        }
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
}

/// The still part of the city map. Equatable, so a running replay redraws the route only.
private struct L04CityGround: View, Equatable {
    let box: CGRect
    let lit: Set<Int>

    var body: some View {
        Canvas { context, size in
            L04City.fit(&context, box: box, size: size)
            let districts = (0..<L04Copy.mapDistricts.count).map { Self.polygon(L04City.district($0)) }
            for block in districts {
                context.fill(block, with: .color(CheinRoamMap.block))
                context.stroke(block, with: .color(CheinRoamMap.blockEdge), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
            }
            context.stroke(Self.river, with: .color(CheinRoamMap.river), lineWidth: 24)
            context.stroke(Self.river, with: .color(CheinRoamMap.riverLine), style: StrokeStyle(lineWidth: 2, dash: [6, 8]))
            var fog = Path()
            for (index, block) in districts.enumerated() {
                if lit.contains(index) { context.fill(block, with: .color(CheinRoamMap.glow)) } else { fog.addPath(block) }
            }
            context.drawLayer { layer in
                layer.opacity = 0.92
                layer.fill(fog, with: .color(CheinRoamMap.fog))
                layer.drawLayer { dots in
                    dots.clip(to: fog)
                    dots.fill(Self.dots(CGPoint(x: 3, y: 4), radius: 1.1), with: .color(CheinRoamMap.fogDot))
                    dots.fill(Self.dots(CGPoint(x: 10, y: 10), radius: 1.4), with: .color(CheinRoamMap.fogDotFaint))
                }
                layer.stroke(fog, with: .color(CheinRoamMap.fogEdge), lineWidth: 5)
            }
        }
        .accessibilityHidden(true)
    }

    private static func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    private static let river: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -10, y: 318))
        path.addCurve(to: CGPoint(x: 210, y: 352), control1: CGPoint(x: 80, y: 300), control2: CGPoint(x: 140, y: 360))
        path.addCurve(to: CGPoint(x: 410, y: 330), control1: CGPoint(x: 280, y: 344), control2: CGPoint(x: 330, y: 300))
        return path
    }()

    /// One dot per 14-unit tile over the whole 400 × 800 map.
    private static func dots(_ offset: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        for y in stride(from: CGFloat(0), to: 800, by: 14) {
            for x in stride(from: CGFloat(0), to: 400, by: 14) {
                path.addEllipse(in: CGRect(x: x + offset.x - radius, y: y + offset.y - radius, width: radius * 2, height: radius * 2))
            }
        }
        return path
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

import SwiftUI
import UIKit

@MainActor final class RoamHostedScopeTracker: ObservableObject {
    static let shared = RoamHostedScopeTracker()
    @Published private(set) var tick: UInt64 = 0
    private struct PassportState: Equatable {
        let owner: RoamPassportToolsPageOwner
        let isConfigured: Bool?
    }
    private struct PrivateState: Equatable {
        let scope: RoamPrivatePageScope
        let isConfigured: Bool
        let allowsWrites: Bool
    }
    private var passportStates: [ObjectIdentifier: PassportState] = [:]
    private var privateStates: [ObjectIdentifier: PrivateState] = [:]
    private var pendingNotify = false

    func observePassport(_ reader: (any RoamPassportToolsReading)?) {
        guard let reader else { return }
        let id = ObjectIdentifier(reader)
        let state = PassportState(owner: RoamPassportToolsPageOwner(reader), isConfigured: reader.isConfigured)
        guard passportStates[id] != state else { return }
        passportStates[id] = state
        scheduleNotify()
    }

    func observePrivate(_ tools: (any RoamPrivateToolsServing)?) {
        guard let tools else { return }
        let id = ObjectIdentifier(tools)
        let state = PrivateState(scope: RoamPrivatePageScope(tools), isConfigured: tools.isConfigured, allowsWrites: tools.allowsWrites)
        guard privateStates[id] != state else { return }
        privateStates[id] = state
        scheduleNotify()
    }

    private func scheduleNotify() {
        guard !pendingNotify else { return }
        pendingNotify = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.pendingNotify = false
            self.tick &+= 1
        }
    }
}

@MainActor struct RoamHostedAccessibilityItem {
    let identifier: String
    var label: String? = nil
    var isEnabled: Bool = true
    var action: (() -> Void)? = nil
}

@MainActor struct RoamHostedAccessibilityGroup: UIViewRepresentable {
    let items: [RoamHostedAccessibilityItem]

    func makeUIView(context: Context) -> RoamHostedAccessibilityGroupView {
        let view = RoamHostedAccessibilityGroupView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: RoamHostedAccessibilityGroupView, context: Context) {
        view.update(items: items)
    }

    static func dismantleUIView(_ view: RoamHostedAccessibilityGroupView, coordinator: ()) {
        view.update(items: [])
        view.removeFromSuperview()
    }
}

@MainActor private final class RoamHostedAccessibilityItemProbe: NSObject, UIAccessibilityIdentification {
    var accessibilityIdentifier: String?
    private let itemLabel: String?
    private let isEnabled: Bool
    private let onActivate: (() -> Void)?

    init(item: RoamHostedAccessibilityItem) {
        self.accessibilityIdentifier = item.identifier
        self.itemLabel = item.label
        self.isEnabled = item.isEnabled
        self.onActivate = item.action
        super.init()
        self.accessibilityLabel = item.label
    }

    override var isAccessibilityElement: Bool { get { false } set {} }

    override func accessibilityActivate() -> Bool {
        guard isEnabled, let onActivate else { return false }
        onActivate()
        return true
    }
}

@MainActor final class RoamHostedAccessibilityGroupView: UIView {
    func update(items: [RoamHostedAccessibilityItem]) {
        accessibilityElements = items.map { RoamHostedAccessibilityItemProbe(item: $0) }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window = self.window, window.windowScene == nil,
           let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            window.windowScene = scene
            window.makeKeyAndVisible()
        }
    }
}

@MainActor struct RoamHostedAccessibilityAnchor: UIViewRepresentable {
    let identifier: String
    var label: String? = nil
    var isEnabled: Bool = true
    var action: (() -> Void)? = nil

    func makeUIView(context: Context) -> RoamHostedAccessibilityControl {
        let control = RoamHostedAccessibilityControl(frame: .zero)
        control.isUserInteractionEnabled = false
        control.isAccessibilityElement = false
        control.backgroundColor = .clear
        return control
    }

    func updateUIView(_ control: RoamHostedAccessibilityControl, context: Context) {
        control.accessibilityIdentifier = identifier
        control.accessibilityLabel = label
        control.isEnabled = isEnabled
        control.onActivate = action
    }

    static func dismantleUIView(_ control: RoamHostedAccessibilityControl, coordinator: ()) {
        control.accessibilityIdentifier = nil
        control.accessibilityLabel = nil
        control.onActivate = nil
        control.accessibilityElements = nil
        control.removeFromSuperview()
    }
}

@MainActor private final class RoamHostedAccessibilityProbe: NSObject, UIAccessibilityIdentification {
    var accessibilityIdentifier: String?
    weak var control: RoamHostedAccessibilityControl?
    override var isAccessibilityElement: Bool { get { false } set {} }
    override func accessibilityActivate() -> Bool {
        guard let control, control.isEnabled, let onActivate = control.onActivate else { return false }
        onActivate()
        return true
    }
}

@MainActor final class RoamHostedAccessibilityControl: UIControl {
    var onActivate: (() -> Void)?
    private let probe = RoamHostedAccessibilityProbe()

    override var accessibilityIdentifier: String? {
        didSet { probe.accessibilityIdentifier = accessibilityIdentifier }
    }

    override var accessibilityLabel: String? {
        didSet { probe.accessibilityLabel = accessibilityLabel }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        probe.control = self
        accessibilityElements = [probe]
        addTarget(self, action: #selector(handleTouchUpInside), for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window = self.window, window.windowScene == nil,
           let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            window.windowScene = scene
            window.makeKeyAndVisible()
        }
    }

    @objc private func handleTouchUpInside() {
        guard isEnabled else { return }
        onActivate?()
    }

    override func accessibilityActivate() -> Bool {
        guard isEnabled, let onActivate else { return false }
        onActivate()
        return true
    }
}

/// Example-content marker for offline samples only; live screens show nothing here.
struct RoamExperienceNotice: View {
    let offline: Bool
    /// mp-roam r3: design fixtures render the real page, so the 示例内容 note stays out of the sweep (UI tests still see it).
    private var showsNotice: Bool {
        #if DEBUG
        offline && !ProcessInfo.processInfo.arguments.contains("--design-fixture")
        #else
        offline
        #endif
    }
    var body: some View {
        if showsNotice {
            Label("roam.experience.offline", systemImage: "testtube.2")
                .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .cyNightGlass(in: Capsule())
                .accessibilityIdentifier("roam.experience.notice")
        }
    }
}
@MainActor struct RoamExperienceIssue: View {
    let error: Error
    var retry: (() -> Void)? = nil
    /// mp-states r3: the page's own MP failure title and retry words (stamp album: 集邮册无法打开 · 重新载入).
    /// Sign-in and not-configured keep their shared titles.
    var failureTitle: LocalizedStringKey? = nil
    var retryTitle: LocalizedStringKey = "action.retry"
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// mp-states r3 (MP cy-access-gate login): an expired session offers 登录 instead of a dead end. Nil when no host
    /// can sign in, so no dead button is shown.
    private var signIn: (() -> Void)? {
        guard error as? APIError == .unauthorized else { return nil }
        return rootSignIn.signedOutAction(fallback: rootTabSwitch)
    }
    private var isGenericFailure: Bool {
        error as? APIError != .unauthorized && error as? APIError != .notConfigured
            && error as? RoamExperienceFailure != .historyUnreadable
    }
    private var key: LocalizedStringKey {
        if error as? APIError == .unauthorized { return "roam.signInRequired" }
        if error as? APIError == .notConfigured { return "roam.notConfigured" }
        if error as? RoamExperienceFailure == .historyUnreadable { return "roam.experience.historyUnreadable" }
        if let failureTitle { return failureTitle }
        return "roam.experience.readFailed"
    }
    /// mp-states r3: a generic read failure while the device has no path reads as offline (MP `cy-offline-banner`
    /// signal), like `CYErrorState`: `wifi.slash` and 当前离线，联网后再试一次 under the page's own MP title.
    private var showsOffline: Bool {
        isGenericFailure && !SharedNetworkReachabilityState.shared.isOnline
    }
    private var symbol: String {
        if showsOffline { return "wifi.slash" }
        return isGenericFailure ? "exclamationmark.triangle" : "exclamationmark.circle"
    }
    var body: some View {
        let canRetry = retry != nil && error as? APIError != .unauthorized && error as? APIError != .notConfigured
        var items = [RoamHostedAccessibilityItem(identifier: "roam.experience.error")]
        if canRetry, let retry {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.experience.retry", action: retry))
        }
        let signInAction = signIn
        if let signInAction {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.experience.signIn", action: signInAction))
        }
        // mp-states r3: the one state pattern — system ContentUnavailableView, one bordered retry.
        return ContentUnavailableView {
            Label(key, systemImage: symbol)
        } description: {
            if showsOffline {
                Text("cy.error.offlineDetail")
            }
        } actions: { CYStateActions {
            if canRetry, let retry {
                Button(action: retry) { Text(retryTitle) }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.experience.retry")
            }
            if let signInAction {
                Button(action: signInAction) { Text("auth.signIn") }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.experience.signIn")
            }
        } }
        .accessibilityElement(children: .contain)
        .background { RoamHostedAccessibilityGroup(items: items) }
        .accessibilityIdentifier("roam.experience.error")
    }
}
/// Card for the player's own record (history, summary). native-r3-b: the system secondary background
/// (light + dark) replaces the decorative indigo gradient and gradient edge.
struct RoamNightCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYSpacing.lg)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
    }
}
struct RoamExperienceCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
            .cyDomainCard(radius: CYRadius.lg, padding: CYSpacing.lg)
    }
}
/// G8-journey S: the session replay card (MP scene-roam-session wxml:30) says 这次没有记录到连续轨迹 for an empty track;
/// other sketch hosts keep their own empty line.
private struct RoamSketchSessionEmptyCopyKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var roamSketchSessionEmptyCopy: Bool {
        get { self[RoamSketchSessionEmptyCopyKey.self] }
        set { self[RoamSketchSessionEmptyCopyKey.self] = newValue }
    }
}
struct RoamRouteSketchView: View {
    let record: RoamHistoryRecord
    var visibleSegments: Int? = nil
    @Environment(\.roamSketchSessionEmptyCopy) private var sessionEmptyCopy
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        let sketch = RoamRouteSketch(track: record.track, places: record.pois.map(\.point))
        let glow = !reduceTransparency && CYLightBudget.shadersAllowed
        let shape = RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
        ZStack {
            // Night map ground: indigo falloff, so the lantern route is the only light in the frame.
            shape.fill(LinearGradient(colors: [CYNight.indigo, CYNight.ink1], startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(CYNight.glassEdgeBottom, lineWidth: 1)
            if sketch.track.isEmpty {
                Label { if sessionEmptyCopy { G8JS.text("g8js.session.noTrack") } else { Text("roam.experience.noTrack") } } icon: {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                }
                    .font(.caption).foregroundStyle(CYColor.textSecondary).padding()
            } else {
                Canvas { context, size in
                    var path = Path()
                    let segmentCount = max(0, sketch.track.count - 1)
                    let pointCount = visibleSegments.map { min(segmentCount, max(0, $0)) + 1 } ?? sketch.track.count
                    var last: CGPoint?
                    for (index, point) in sketch.track.prefix(pointCount).enumerated() {
                        let position = CGPoint(x: point.x * size.width, y: point.y * size.height)
                        if index == 0 { path.move(to: position) } else { path.addLine(to: position) }
                        last = position
                    }
                    let style = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                    if glow {
                        context.drawLayer { layer in
                            layer.addFilter(.blur(radius: 8))
                            layer.stroke(path, with: .color(CYNight.lantern.opacity(0.55)), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                        }
                    }
                    context.stroke(path, with: .color(CYNight.lantern), style: style)
                    for point in sketch.places {
                        let rect = CGRect(x: point.x * size.width - 4, y: point.y * size.height - 4, width: 8, height: 8)
                        context.fill(Path(ellipseIn: rect), with: .color(CYNight.lanternHot))
                        context.stroke(Path(ellipseIn: rect.insetBy(dx: -2, dy: -2)), with: .color(CYNight.lantern.opacity(0.5)), lineWidth: 1)
                    }
                    if let last {
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(.white))
                    }
                }.padding(14).accessibilityHidden(true)
            }
        }.frame(height: 180)
            .clipShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sketch.track.isEmpty && sessionEmptyCopy ? G8JS.text("g8js.session.noTrack")
                : Text(sketch.track.isEmpty ? "roam.experience.noTrack" : "roam.experience.routeSketch"))
    }
}
struct RoamRecordedStats: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let record: RoamHistoryRecord
    var body: some View {
        // scene-roam-session UI-04: an unreadable distance, shop count, or explore percent paints 0
        // (0 km, 0 家, 0%). Duration stays — when it cannot be read. A real 0 stays 0.
        VStack(spacing: 0) {
            row("roam.experience.distance") {
                if let distance = record.distance {
                    Text(LocaleDisplay.roadNumber(kilometers: distance, locale: locale), format: .number.precision(.fractionLength(1)))
                        + Text(verbatim: " ") + distanceUnit
                } else {
                    Text(verbatim: "0") + Text(verbatim: " ") + distanceUnit
                }
            }
            row("roam.experience.duration") {
                if let duration = record.durationText { Text(verbatim: duration) } else { missingDuration }
            }
            row("roam.experience.shops") {
                Text("roamSub.w208.session.shopsValue \(record.shops ?? 0)")
            }
            // MP scene-roam-session `到达 {{footprints}} 处`: unique reached places (`footprintCount`).
            row("roam.session.arrived") { Text("roam.session.arrivedValue \(record.footprintCount)") }
            row("roam.experience.explorePct") {
                let percent = record.explorePct.flatMap { (0...100).contains($0) ? $0 : nil } ?? 0
                Text(verbatim: "\(percent)%")
            }
        }.monospacedDigit()
    }
    /// Live scene distance unit is `km`. A miles locale keeps that row's road unit.
    private var distanceUnit: Text {
        if LocaleDisplay.usesMiles(locale) { Text("unit.mile.abbr") }
        else { Text("roam.session.kmUnit") }
    }
    /// Unreadable duration only. VoiceOver says Unknown / 未知.
    private var missingDuration: some View {
        Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue"))
    }
    private func row(_ label: LocalizedStringKey, @ViewBuilder value: () -> some View) -> some View {
        VStack(spacing: 0) {
            // At accessibility sizes the value goes under its label instead of squeezing both to a few letters per line.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                : AnyLayout(HStackLayout())
            layout {
                Text(label).cyText(.body).foregroundStyle(CYColor.textSecondary)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.md) }
                // vf 12-11 (MP scene-roam-session wxss `.kv__v`): 31rpx bold value; `.kv__row` min-height 110rpx.
                value().cyText(.body, weight: .bold).foregroundStyle(CYColor.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: 57, alignment: .leading)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? CYSpacing.sm : 0)
            .accessibilityElement(children: .combine)
            Divider().overlay(CYColor.borderSubtle)
        }
    }
}

/// Replays only the stored sketch. This view has no location, network or write capability.
@MainActor struct RoamSavedRouteReplayView: View {
    let reader: any RoamExperienceReading
    let record: RoamHistoryRecord
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    @State private var replay = RoamRouteReplayState()
    @State private var visible = false
    @State private var request: Request?
    private struct Request {
        let id = UUID()
        let context: RoamRouteReplayState.Context
        let counts: [Int]
    }
    private var owner: RoamRouteReplayState.Owner { .init(reader: reader, record: record) }
    var body: some View {
        let current = owner
        let context = replay.context(for: current)
        VStack(alignment: .leading, spacing: 12) {
            // Always normalize the complete record; revealing a prefix never rescales it.
            RoamRouteSketchView(record: record, visibleSegments: context == nil ? nil : replay.visibleSegments)
            if let context {
                if replay.phase == .playing {
                    Button("roamRouteReplay.skip", systemImage: "forward.end") {
                        synchronize()
                        guard replay.accepts(context, current: owner) else { return }
                        replay.skip(in: context, current: owner); request = nil
                    }.frame(minHeight: 44).accessibilityIdentifier("roamRouteReplay.skip")
                } else {
                    Button(LocalizedStringKey(replay.phase == .completed ? "roamRouteReplay.again" : "roamRouteReplay.start"), systemImage: "play") {
                        synchronize()
                        guard replay.accepts(context, current: owner) else { return }
                        if let ticket = replay.start(in: context, current: owner) {
                            request = Request(context: ticket, counts: replay.plan.counts)
                        }
                    }.frame(minHeight: 44).accessibilityIdentifier("roamRouteReplay.start")
                }
                ProgressView(value: replay.progress, total: 1)
                    .accessibilityLabel(Text("roamRouteReplay.progress"))
                    .accessibilityValue(Text(replay.progress, format: .percent.precision(.fractionLength(0))))
                    .accessibilityIdentifier("roamRouteReplay.progress")
                // G8-journey S (MP scene-roam-session wxml:34-35): 正在沿足迹前进 · N% while playing, 路线回放完成 when done,
                // and no line while idle (the app-only 完整足迹 · 可随时回放 is gone).
                if replay.phase == .playing {
                    G8JS.text("g8js.session.replayPlaying \(Int((replay.progress * 100).rounded()))")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                } else if replay.phase == .completed {
                    Text("roamRouteReplay.completed").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { visible = true; synchronize() }
        .onDisappear { visible = false; synchronize() }
        .onChange(of: owner) { _, _ in synchronize() }
        .onChange(of: scenePhase) { _, _ in synchronize() }
        .onChange(of: reduceMotion) { _, _ in synchronize() }
        .task(id: request?.id) {
            guard let captured = request else { return }
            for (index, count) in captured.counts.enumerated() {
                if index > 0 {
                    do { try await Task.sleep(nanoseconds: RoamRouteReplayPlan.intervalNanoseconds) }
                    catch { return }
                }
                if reduceMotion { synchronize(); return }
                guard !Task.isCancelled, visible, scenePhase == .active,
                      replay.accepts(captured.context, current: owner) else { return }
                replay.advance(to: count, in: captured.context, current: owner)
            }
            // No old-task cleanup can clear a later request.
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roamRouteReplay.saved")
    }
    private func synchronize() {
        replay.update(owner: owner, active: visible && scenePhase == .active, reduceMotion: reduceMotion)
        if let captured = request, !replay.accepts(captured.context, current: owner) { request = nil }
    }
}

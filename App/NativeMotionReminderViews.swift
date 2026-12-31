import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor struct NativeStepsHostView: View {
    @Bindable var advanced: PlayAdvancedCoordinator
    let segment: PlayWireValue
    let requestSkip: () -> Void
    @Environment(\.nativePlatformRuntime) private var runtime
    @Environment(\.cyPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: NativeStepCoordinator?
    /// Keep the 1.5 s debounce while the shell presents its confirmation.
    @State private var skipping = false
    /// MP `buildSteps`: today's server steps (never typed in), the merchant goal (locked), and the derived figures.
    private var todaySteps: Int { max(0, segment["todaySteps"].integer ?? 0) }
    private var goal: Int { max(0, segment["goal"].integer ?? 0) }
    private var left: Int { max(0, goal - todaySteps) }
    private var reached: Bool { goal > 0 && todaySteps > 0 && left == 0 }
    private var percent: Int { goal > 0 ? min(100, Int((Double(todaySteps) / Double(goal) * 100).rounded())) : 0 }
    /// MP `co2Of`: 0.00008 kg per step, two decimals; the stat only shows above zero.
    private var co2: Double { Double(todaySteps) * 0.00008 }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            // MP `playkit-walk` (node play `steps` → `walk`, playkit-view.js:74): heading 还差多少 / 走到了 →
            // 还差 + remaining steps (步 / 到了) → bar + steps / goal · % → 目标 · 已走 · 少排 → read error / 已跳过 → CTA.
            // G8: MP `wk__h` is the bare heading (no icon), display weight.
            Text(LocalizedStringKey(reached ? "playkit.walk.heading.done" : "playkit.walk.heading.left"))
                .font(.title2.weight(.black))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("nativePlatform.steps.host")
            // MP draws the LCD and stats even with a goal of 0.
            Group {
                // MP `wk__lcd`: amber dot-matrix panel — 还差 → amber figure → 步 / 到了 → amber bar → steps / goal · %.
                VStack(spacing: CYSpacing.sm) {
                    Text("playkit.walk.left").font(.caption).foregroundStyle(CYWalkPalette.label)
                    Text(left, format: .number).cyText(.dataXL).monospacedDigit()
                        .foregroundStyle(CYWalkPalette.amber)
                        .contentTransition(.numericText())
                    Text(LocalizedStringKey(reached ? "playkit.walk.arrived" : "playkit.walk.unit")).font(.caption).foregroundStyle(CYWalkPalette.hint)
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CYWalkPalette.amber.opacity(0.16))
                            Capsule().fill(CYWalkPalette.amber).frame(width: geometry.size.width * Double(percent) / 100)
                        }
                    }
                    .frame(height: 5)
                    .animation(reduceMotion ? nil : CYMotion.smooth, value: percent)
                    Text("playkit.walk.progress \(todaySteps.formatted()) \(goal.formatted()) \(percent)")
                        .font(.caption).monospacedDigit().foregroundStyle(CYWalkPalette.hint)
                }
                .frame(maxWidth: .infinity)
                .padding(.init(top: 16, leading: 14, bottom: 14, trailing: 14))
                .background(LinearGradient(colors: CYWalkPalette.panel, startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(CYWalkPalette.amber.opacity(0.3), lineWidth: 1))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("playkit.steps.today")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CYSpacing.sm) { walkStats }
                    VStack(alignment: .leading, spacing: CYSpacing.sm) { walkStats }
                }
            }
            // MP `readError` (报过失败、还没同步到步数) unless skipped, then the skipped station line.
            if segment["skipped"].bool == true {
                Text("playkit.sensor.skipped").font(.footnote).foregroundStyle(.secondary)
            } else if reached || segment["reached"].bool == true {
                // MP 落章 `stage.win('走到了 N 步')` is the shell's verdict line now (`NativeGameVerdictLine`); the heading says 走到了.
                EmptyView()
            } else if ((segment["failedReads"].integer ?? 0) > 0 && todaySteps <= 0)
                        || stage?.issue == .denied || stage?.issue == .restricted {
                // MP sets 需要授权…才能计步 on the client right after a denial too, not only from the server count.
                Label("playkit.steps.readError", systemImage: "exclamationmark.triangle")
                    .font(.footnote).foregroundStyle(CYColor.warningText)
            }
            if let enrollment = runtime?.enrollment {
                NavigationLink("nativeEnrollment.manage") { NativeEnrollmentView(model: enrollment, privacyURL: runtime?.acceptance.privacyNoticeURL) }
                    .accessibilityIdentifier("nativeEnrollment.open")
            }
            if segment["skipped"].bool == true || reached || segment["reached"].bool == true {
                EmptyView()
            } else if let stage, let runtime {
                NativeStepsControls(stage: stage, advanced: advanced, privacyURL: runtime.acceptance.privacyNoticeURL)
                if showsSkip(stage) { skipButton }
            } else {
                Label("nativePlatform.disabled", systemImage: "lock.shield")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nativePlatform.steps.disabled")
                // MP `wk__skip` shows whenever the server allows it; without the step runtime the player is not stuck.
                if PlayKitSensorStation.offersSkip(segment) && advanced.canInteract { skipButton }
            }
        }
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .task(id: advanced.state?.sessionID) { await runtime?.enrollment?.load(); if let id = advanced.state?.sessionID { stage = runtime?.stepModel(for: id) } }
    }
}

extension NativeStepsHostView {
    /// MP `playkit-walk` `onSkip`: the server decides (`canSkip`); the client only asks, with `{game: steps}`.
    func showsSkip(_ stage: NativeStepCoordinator) -> Bool {
        PlayKitSensorStation.offersSkip(segment) && advanced.canInteract
            && !["reading", "signing", "submitting", "review"].contains(stage.phase)
    }
    /// MP `wk__skip`: 跳过这一站 only when the server says `canSkip`, never while syncing.
    var skipButton: some View {
        Button("playkit.sensor.skip") {
            guard !skipping else { return }
            skipping = true
            requestSkip()
            Task {
                try? await Task.sleep(for: .milliseconds(1500))
                skipping = false
            }
        }
        .buttonStyle(.cy(.secondary))
        .disabled(skipping)
        .accessibilityIdentifier("playkit.sensor.skip")
    }
    /// MP `wk__stats`: 目标 · 已走 · 少排 N kg (the last only above zero).
    @ViewBuilder var walkStats: some View {
        stat("playkit.walk.stat.goal", value: Text(goal, format: .number))
        stat("playkit.walk.stat.walked", value: Text(todaySteps, format: .number))
        if co2 > 0 {
            stat("playkit.walk.stat.co2", value: Text("playkit.walk.co2 \(co2.formatted(.number.precision(.fractionLength(2))))"))
        }
    }
    /// MP `wk__stat`: a dark tile each (grey label, light number).
    private func stat(_ title: LocalizedStringKey, value: Text) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(CYWalkPalette.statLabel)
            value.font(.headline.weight(.bold)).monospacedDigit().foregroundStyle(CYWalkPalette.statInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CYWalkPalette.statFace, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(CYWalkPalette.statEdge, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

@MainActor struct NativeStepsControls: View {
    @Bindable var stage: NativeStepCoordinator
    // Split out of `body` so the type checker stays fast (CI: expression too complex).
    private var acceptedDelta: Int? { stage.receipt?["acceptedDelta"].integer }
    private var stepsCompleted: Bool? { stage.receipt?["completed"].bool }
    private static func stepsAdvanced(_ old: Int?, _ next: Int?) -> Bool { (next ?? 0) > (old ?? 0) }
    private static func stepsJustCompleted(_ old: Bool?, _ next: Bool?) -> Bool { old != true && next == true }
    @Bindable var advanced: PlayAdvancedCoordinator
    let privacyURL: URL?
    @State private var purpose = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cyPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            // MP shows no status headline; only states that need a word of explanation keep one.
            if ["review", "unknown", "blocked", "failed", "stale"].contains(stage.phase) {
                Text(LocalizedStringKey("nativePlatform.steps.phase." + stage.phase))
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nativePlatform.steps.phase")
            }
            if let issue = stage.issue { issueText("nativePlatform.issue." + issue.rawValue, identifier: "nativePlatform.steps.issue") }
            #if canImport(UIKit)
            if stage.issue == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("playkit.media.openSettings") { openURL(settings) }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("nativePlatform.steps.openSettings")
            }
            #endif
            if stage.phase == "review", let sample = stage.reading, let challenge = stage.challenge {
                Text(verbatim: String(sample.steps))
                    .cyText(.dataXL)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nativePlatform.steps.count")
                LabeledContent("nativePlatform.steps.day") { Text(verbatim: challenge.dayKey).monospacedDigit() }
                Text("nativePlatform.steps.sharePurpose")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                stepsPrimary("确认", systemImage: "paperplane.fill",
                             enabled: advanced.isCurrent, identifier: "nativePlatform.steps.send") {
                    Task { await stage.submitReviewed(); await refresh() }
                }
                Button("nativePlatform.cancel", role: .cancel) { stage.interrupt() }
                    .buttonStyle(.cy(.text, fullWidth: false))
            } else if stage.phase == "unknown" {
                Text("nativePlatform.steps.unknownBoundary")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                stepsPrimary("nativePlatform.steps.retryExact", systemImage: "arrow.clockwise",
                             enabled: advanced.isCurrent, identifier: "nativePlatform.steps.retry") {
                    Task { await stage.retryExact(); await refresh() }
                }
            } else if ["reading", "signing", "submitting"].contains(stage.phase) {
                // MP CTA while syncing: 同步中…
                ProgressView { Text("playkit.walk.syncing") }.accessibilityLabel(Text("playkit.walk.syncing"))
                Button("nativePlatform.cancel", role: .cancel) { stage.interrupt() }
                    .buttonStyle(.cy(.text, fullWidth: false))
            } else {
                stepsPrimary("nativePlatform.steps.read", systemImage: "figure.walk",
                             enabled: advanced.canInteract, identifier: "nativePlatform.steps.read") {
                    readTapped()
                }
                if !stage.supported {
                    Text("nativePlatform.issue.unsupported")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .cySheet(isPresented: $purpose) {
            NavigationStack {
                Form {
                    Section {
                        Text("nativePlatform.steps.purpose").fixedSize(horizontal: false, vertical: true)
                        Text("nativePlatform.steps.integrity").fixedSize(horizontal: false, vertical: true)
                        if let privacyURL { Link("nativePlatform.privacy", destination: privacyURL) }
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("nativePlatform.steps.purposeTitle").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("nativePlatform.cancel") { purpose = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        CYTextPill("nativePlatform.steps.continue") {
                            purpose = false
                            guard let state = advanced.state else { return }
                            Task { await stage.read(sessionID: state.sessionID, version: state.version); await refresh() }
                        }
                        .disabled(!advanced.canInteract)
                        .accessibilityIdentifier("nativePlatform.steps.consent")
                    }
                }
                .roleThemedPresentation()
            }
            .cySheet()
        }
        .modifier(NativeStepsFailureReport(issue: stage.issue, advanced: advanced))
        .onChange(of: advanced.state?.version) { _, version in if let version { stage.observeVersion(version) } }
        .cyHapticEvent(.sensorStepsProgress, trigger: acceptedDelta, where: Self.stepsAdvanced)
        .cyHapticEvent(.sensorStepsComplete, trigger: stepsCompleted, where: Self.stepsJustCompleted)
        .onChange(of: advanced.isCurrent) { _, current in if !current { purpose = false; stage.invalidate() } }
        .onChange(of: scenePhase) { _, next in if next == .background { purpose = false; stage.interrupt() } }
        .onDisappear { stage.interrupt() }
    }
    /// The card's one white primary (v3 §5): 读取 / 发送 / 重试 are exclusive states of the same action slot.
    private func stepsPrimary(_ title: LocalizedStringKey, systemImage: String, enabled: Bool, identifier: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: systemImage) }
            .buttonStyle(.cy(.primary))
            .disabled(!enabled)
            .accessibilityIdentifier(identifier)
    }
    private func issueText(_ key: String, identifier: String) -> some View {
        Text(LocalizedStringKey(key))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(identifier)
    }
    private func refresh() async { if stage.latestState != nil && advanced.isCurrent { await advanced.refreshAuthoritative() } }
    /// MP `_submitSteps`: a device that cannot count steps fails at once (no purpose sheet), which reports it.
    private func readTapped() {
        guard !stage.supported else { purpose = true; return }
        guard let state = advanced.state else { return }
        Task { await stage.read(sessionID: state.sessionID, version: state.version) }
    }
}

/// MP `_submitSteps` `weRunDenied` (round 11 i1): a denied, restricted or missing step sensor is reported once to
/// the server as `REPORT_SENSOR_FAILURE {game: steps, denied: true}`, which counts it to the skip threshold at once.
/// Other failures (network, clock, interruption) are not sensor failures and are not reported.
@MainActor struct NativeStepsFailureReport: ViewModifier {
    let issue: NativePlatformIssue?
    let advanced: PlayAdvancedCoordinator

    func body(content: Content) -> some View {
        content.onChange(of: issue) { (old: NativePlatformIssue?, next: NativePlatformIssue?) in changed(old, next) }
    }

    static func reports(_ issue: NativePlatformIssue) -> Bool {
        issue == .denied || issue == .restricted || issue == .unsupported
    }

    private func changed(_ old: NativePlatformIssue?, _ next: NativePlatformIssue?) {
        guard let next, next != old, Self.reports(next),
              let review = try? advanced.review(kind: PlayKitScreenKind.steps.rawValue, action: PlayKitSensorStation.reportAction,
                                                detail: ["denied": .bool(true)]) else { return }
        Task { await advanced.submit(review) }
    }
}

@MainActor struct NativeTimeWindowHostView: View {
    @Bindable var advanced: PlayAdvancedCoordinator
    let segment: PlayWireValue
    @Environment(\.nativePlatformRuntime) private var runtime
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cyPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: NativeLocalReminderCoordinator?
    @State private var reviewed: NativeTimeWindow?
    @State private var readIssue: NativePlatformIssue?
    @State private var openRequested = false
    @Environment(\.locale) private var locale
    private var active: Bool { runtime?.isCurrent == true }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            // MP `playkit-timewindow` body: eyebrow (server, default 时段限定) → glyph + title (server, else playkit-view.js 还没到开放时间)
            // + 开放时段 from – to → clock + 后开播 · 到点提醒我 → footer CTA 订阅开播提醒 / 已订阅 · 到点会提醒你.
            Text(verbatim: serverText("eyebrow") ?? appLocalized("playkit.window.eyebrow", locale: locale))
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            // MP `tw__badge`: the server glyph, default 🌙.
            Label { Text(verbatim: serverText("title") ?? appLocalized("playkit.window.titleDefault", locale: locale)) } icon: { Text(verbatim: serverText("glyph") ?? "🌙").accessibilityHidden(true) }
                .font(.title2.bold())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("nativePlatform.reminder.host")
            // Mini-program line: "开放时段 23:00 – 01:00", then a large countdown to the next opening.
            if segment["openFrom"].text != nil || segment["openTo"].text != nil {
                Text("playkitLegacy.window.range \(clock(segment["openFrom"].text)) \(clock(segment["openTo"].text))")
                    .font(.body.weight(.medium)).monospacedDigit()
                    .accessibilityIdentifier("nativePlatform.reminder.range")
            }
            if let window = stage?.window, !window.openNow {
                // Owner OPT-042b: the clock is the server gap (refreshed every 20 s), never a phone-clock tick. When the
                // server reports 0 it asks again (MP `open` → refreshState) instead of opening locally.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .lastTextBaseline, spacing: CYSpacing.sm) { countdown(window.countdownSeconds); afterLabel }
                    VStack(alignment: .leading, spacing: CYSpacing.xs) { countdown(window.countdownSeconds); afterLabel }
                }
                .onChange(of: window.countdownSeconds == 0, initial: true) { _, reached in if reached { reachedOpening() } }
                .accessibilityIdentifier("nativePlatform.reminder.countdown")
            } else if stage != nil, stage?.window == nil {
                // MP always shows the clock and 后开播 · 到点提醒我, even before a window has been read
                // (not when there is no reminder service: that part is hidden, games lead 12-24).
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .lastTextBaseline, spacing: CYSpacing.sm) { countdown(nil); afterLabel }
                    VStack(alignment: .leading, spacing: CYSpacing.xs) { countdown(nil); afterLabel }
                }
                .accessibilityIdentifier("nativePlatform.reminder.countdown")
            }
            // Legacy subscribed is deliberately neither read nor written here.
            if let stage {
                if let window = stage.window, window.openNow {
                    // Page standard: ink text; only the clock icon is green.
                    Label {
                        Text("nativePlatform.reminder.open")
                    } icon: {
                        Image(systemName: "clock").foregroundStyle(CYColor.successText)
                    }
                }
                if let scheduled = stage.scheduled {
                    Label("playkit.window.subscribed", systemImage: "bell.badge")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("nativePlatform.reminder.scheduled")
                    Text(verbatim: formatted(scheduled.fireAt, zone: scheduled.timeZone))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                    // Cancelling a reminder is not an error: grey secondary, not red.
                    Button("nativePlatform.reminder.cancel") { stage.cancel() }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("nativePlatform.reminder.cancel")
                } else {
                    Button { reviewed = stage.window } label: {
                        Label("playkit.window.subscribe", systemImage: "bell")
                    }
                        .buttonStyle(.cy(.primary))
                        .disabled(stage.window == nil || stage.phase == "scheduling" || !active)
                        .accessibilityIdentifier("nativePlatform.reminder.enable")
                }
                if let issue = readIssue ?? stage.issue {
                    Text(LocalizedStringKey(Self.issueKey(issue)))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("nativePlatform.reminder.issue")
                }
                // Under the MP CTA: the next opening in the service zone and what the reminder does (one local alert).
                if let window = stage.window {
                    LabeledContent("nativePlatform.reminder.next") { Text(verbatim: formatted(window.nextOpenAt, zone: window.timeZone)).monospacedDigit() }
                        .font(.footnote)
                }
                Button { Task { await refresh() } } label: {
                    Label("playkit.window.refresh", systemImage: "arrow.clockwise")
                }
                    .buttonStyle(.plain)
                    .disabled(!active)
                    .accessibilityIdentifier("nativePlatform.reminder.refresh")
            }
            // No reminder service: the reminder part is hidden (no 此功能暂不可用 dead end); the window title and hours stay.
        }
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .task(id: "\(advanced.activityID):\(advanced.topicID):\(advanced.nodeID)") {
            stage = runtime?.reminderModel(activityID: advanced.activityID, topicID: advanced.topicID, nodeID: advanced.nodeID); await refresh()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if Task.isCancelled { return }
                if scenePhase == .active, let stage { await stage.refresh(stage.window) }
            }
        }
        .onChange(of: segment) { _, _ in reviewed = nil; Task { await refresh() } }
        .onChange(of: active) { _, current in if !current { reviewed = nil; stage?.invalidate() } }
        .onChange(of: scenePhase) { _, next in if next == .active { Task { await refresh() } } else { reviewed = nil } }
        .cySheet(isPresented: Binding(get: { reviewed != nil }, set: { if !$0 { reviewed = nil } })) {
            if let reviewed, let stage {
                NavigationStack {
                    Form {
                        Section {
                            Text("nativePlatform.reminder.purpose").fixedSize(horizontal: false, vertical: true)
                            Text(verbatim: formatted(reviewed.nextOpenAt, zone: reviewed.timeZone)).monospacedDigit()
                            Text(verbatim: reviewed.timeZone.isEmpty ? "—" : reviewed.timeZone)
                            if let url = runtime?.acceptance.privacyNoticeURL { Link("nativePlatform.privacy", destination: url) }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .navigationTitle("nativePlatform.reminder.purposeTitle").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("nativePlatform.cancel") { self.reviewed = nil } }
                        ToolbarItem(placement: .confirmationAction) {
                            CYTextPill("nativePlatform.reminder.confirm") {
                                self.reviewed = nil
                                let title = appLocalized("nativePlatform.reminder.notificationTitle", locale: locale)
                                let body = appLocalized("nativePlatform.reminder.notificationBody", locale: locale)
                                Task { await stage.enable(reviewed: reviewed, title: title, body: body) }
                            }
                            .accessibilityIdentifier("nativePlatform.reminder.consent")
                        }
                    }
                    .roleThemedPresentation()
                }
                .cySheet()
            }
        }
    }
    /// Page standard: service and data failures read 加载失败 / 网络异常，请稍后重试; lines the player can act on stay.
    /// The shared `nativePlatform.issue.*` copy is left as it is for the step counter.
    nonisolated static func issueKey(_ issue: NativePlatformIssue) -> String {
        switch issue {
        case .network: return "playkit.error.network"
        case .invalidContract, .disabled, .purposeMissing, .unsupported, .reset, .expired, .staleSession, .unknownResult:
            return "mp.common.loadFailed"
        default: return "nativePlatform.issue." + issue.rawValue
        }
    }
    private func serverText(_ key: String) -> String? {
        let value = (segment[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
    private func clock(_ value: String?) -> String {
        let shown = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return shown.isEmpty ? "—" : shown
    }
    private func countdown(_ left: Int?) -> some View {
        let text: String
        if let left, left >= 0 {
            text = String(format: "%02d:%02d:%02d", left / 3600, (left % 3600) / 60, left % 60)
        } else {
            text = "—"
        }
        return Text(verbatim: text)
            .cyText(.dataXL)
    }
    /// MP `open`: the page refreshes the play state so the node's real game appears; the phone clock never opens it.
    private func reachedOpening() {
        guard !openRequested, active, advanced.pending == nil, advanced.phase != "submitting" else { return }
        openRequested = true
        Task { await advanced.refreshAuthoritative(); await refresh() }
    }
    private var afterLabel: some View {
        Text("playkit.window.afterRemind").font(.footnote).foregroundStyle(.secondary)
    }
    private func refresh() async {
        guard let runtime, let stage, active else { return }
        do {
            let window = try await runtime.service.timeWindow(activityID: advanced.activityID, topicID: advanced.topicID, nodeID: advanced.nodeID)
            guard active else { stage.invalidate(); return }
            readIssue = nil; openRequested = false
            await stage.refresh(window)
        } catch { readIssue = error as? NativePlatformIssue ?? .network; await stage.refresh(nil) }
    }
    private func formatted(_ date: Date, zone: String) -> String {
        let formatter = DateFormatter(); formatter.locale = locale; formatter.timeZone = TimeZone(identifier: zone)
        formatter.dateStyle = .medium; formatter.timeStyle = .short; return formatter.string(from: date)
    }
}

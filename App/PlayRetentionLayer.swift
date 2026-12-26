import CheinDesign
import CheinRoute
import SwiftUI

/// r17-L16 additions to the play screen, kept out of `PlayExperienceView`'s modifier chain:
/// - a header pinned under the bar: offline banner (kept nodes copy), heads-up pause notice, JourneyRpg progress-clock
///   rings and the festival narration strip (overlay lines, never story text);
/// - the heads-up safety layer (walking tap reminder once, passenger question above 25 km/h);
/// - the 「遇到问题」 sheet.
@MainActor struct PlayRetentionLayer: ViewModifier {
    let model: PlayExperienceCoordinator
    let speed: Double?
    @Binding var headsUp: HeadsUpSafetyLayer
    @Binding var showReportIssue: Bool
    @Environment(\.cityRetention) private var retention
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The clocks in a row; under each other at accessibility sizes.
    private var clockLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
    }
    @State private var overlay: FestivalOverlay?
    @State private var festivalLine: String?
    @State private var clocks: [CharacterRpgClock] = []
    @State private var doneCount: Int?
    @State private var finishShown = false
    @State private var passengerAlert = false
    @State private var toast: LocalizedStringKey?

    private var topicID: Int? { model.snapshot?.result.topicID.flatMap { $0 > 0 ? $0 : nil } }
    private var activityID: Int? { if case .activity(let id) = model.scope { return id }; return nil }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .simultaneousGesture(TapGesture().onEnded {
                guard model.gameplayMode == .cityOrientation, headsUp.tap() else { return }
                HeadsUpReminderMemory.markShown()
                toast = "play.headsUp.walking"
            })
            .onChange(of: speed) { _, next in
                if headsUp.observe(speed: next) == .askPassenger { passengerAlert = true }
                if !headsUp.askingPassenger { passengerAlert = false }
            }
            .onChange(of: model.identity) { _, _ in headsUp.resetRun(); passengerAlert = false }
            .alert(Text("play.headsUp.passenger.title"), isPresented: $passengerAlert) {
                Button("play.headsUp.passenger.yes") { headsUp.answerPassenger(true) }
                Button("play.headsUp.passenger.no", role: .cancel) { headsUp.answerPassenger(false) }
            }
            .task(id: topicID) { await loadOverlay() }
            .task(id: model.snapshot) { await loadClocks() }
            .onChange(of: model.snapshot, initial: true) { _, snapshot in narrate(snapshot) }
            .cySheet(isPresented: $showReportIssue) {
                if let retention, let snapshot = model.snapshot {
                    PlayReportIssueSheet(client: retention, context: PlayReportIssueContext(snapshot: snapshot)) { showReportIssue = false }
                }
            }
            .cyToast(message: $toast, tone: .info)
    }

    // MARK: Header

    @ViewBuilder private var header: some View {
        let shown = PlayHeaderClocks.shown(clocks)
        if model.offlineCached || headsUp.triggersPaused || !shown.isEmpty || festivalLine != nil {
            VStack(alignment: .leading, spacing: 6) {
                if model.offlineCached {
                    Label("play.offline.banner", systemImage: "wifi.slash").font(.footnote.weight(.semibold))
                        .accessibilityIdentifier("play.offline.banner")
                }
                if headsUp.triggersPaused {
                    Label { Text("play.headsUp.paused") } icon: { Image(systemName: "car.fill").foregroundStyle(CYColor.textSecondary) }
                        .font(.footnote.weight(.semibold))
                        .accessibilityIdentifier("play.headsUp.paused")
                }
                if !shown.isEmpty {
                    clockLayout {
                        ForEach(shown) { PlayClockRing(clock: $0) }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    }
                    .accessibilityIdentifier("play.clocks")
                }
                if let festivalLine {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "sparkles").foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
                        Text(verbatim: festivalLine).font(.footnote).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { self.festivalLine = nil }
                        } label: { Image(systemName: "xmark").font(.caption.weight(.semibold)) } // native-ok: dismisses the inline festival strip, not a sheet
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text("action.close"))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("play.festival.strip \(festivalLine)"))
                    .accessibilityIdentifier("play.festival.strip")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, 6)
            .background(.bar)
        }
    }

    // MARK: Festival overlay

    private func loadOverlay() async {
        overlay = nil; festivalLine = nil; doneCount = nil; finishShown = false
        // 1.0: the festival overlay is not served (`api/festival/overlay`, CheinUnservedFeature.playExtras); no strip, no read.
        guard CheinUnservedFeature.playExtras.isShown, let retention, let topicID else { return }
        guard let next = try? await retention.overlay(topicID: topicID) else { return }
        overlay = next
        festivalLine = next.lines(for: .enter).first
        doneCount = model.snapshot.map(Self.done)
    }

    /// `checkin_success` when a stop finishes during this visit, `finish` when the run completes. Lines rotate by count.
    private func narrate(_ snapshot: PlaySnapshot?) {
        guard let overlay, overlay.active != nil, let snapshot, model.hasCurrentMediaSnapshot else { return }
        let done = Self.done(snapshot)
        defer { doneCount = done }
        if snapshot.availability == .completed {
            guard !finishShown else { return }
            finishShown = true
            let lines = overlay.lines(for: .finish)
            if !lines.isEmpty { festivalLine = lines[(done - 1 + lines.count) % lines.count] }
            return
        }
        guard let previous = doneCount, done > previous else { return }
        let lines = overlay.lines(for: .checkinSuccess)
        if !lines.isEmpty { festivalLine = lines[(done - 1) % lines.count] }
    }

    private static func done(_ snapshot: PlaySnapshot) -> Int {
        max(0, snapshot.displayedDoneCount ?? snapshot.visibleNodes.filter { snapshot.isDone($0) }.count)
    }

    // MARK: Clocks

    private func loadClocks() async {
        guard let retention, retention.isSignedIn, let topicID, model.hasCurrentMediaSnapshot, !model.offlineCached else {
            if model.snapshot == nil { clocks = [] }
            return
        }
        if let next = try? await retention.progressClocks(topicID: topicID, activityID: activityID) { clocks = next }
    }
}

/// One JourneyRpg clock as a small ring with its label.
@MainActor struct PlayClockRing: View {
    let clock: CharacterRpgClock
    var body: some View {
        HStack(spacing: 4) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 3)
                Circle().trim(from: 0, to: PlayHeaderClocks.fraction(clock))
                    .stroke(CYColor.brand, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 18, height: 18)
            Text(verbatim: clock.label).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: clock.label))
        .accessibilityValue(Text("play.clock.value \(clock.value) \(clock.segments)"))
    }
}

/// Ids attached to the 「遇到问题」 report: the run (route session), the route, and the current stop with its chapter.
struct PlayReportIssueContext: Equatable {
    let runID: Int?
    let topicID: Int?
    let chapterID: Int?
    let nodeID: Int?

    init(snapshot: PlaySnapshot) {
        runID = snapshot.route?.sessionID ?? snapshot.result.routeState?.sessionID
        topicID = snapshot.result.topicID
        let current = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID
        let node = current.flatMap { id in snapshot.visibleNodes.first { $0.id == id } }
        nodeID = node?.id
        chapterID = node?.chapterID
    }
}

/// 「遇到问题」: category → one sentence → play feedback and a consult ticket at once → received.
@MainActor struct PlayReportIssueSheet: View {
    let client: CityRetentionClient
    /// The stop the sheet was opened on. It stays while the run moves on, so a second try sends the same report.
    @State private var context: PlayReportIssueContext
    let onClose: () -> Void

    private enum Phase: Equatable { case editing, sending, received, failed(String?) }

    @Environment(\.locale) private var locale
    @State private var category: PostGameFeedbackCategory = .place
    @State private var text = ""
    @State private var phase: Phase = .editing

    init(client: CityRetentionClient, context: PlayReportIssueContext, onClose: @escaping () -> Void) {
        self.client = client; self.onClose = onClose
        _context = State(initialValue: context)
    }

    var body: some View {
        NavigationStack {
            Form {
                if phase == .received {
                    Section {
                        Label("play.issue.received", systemImage: "checkmark.circle.fill")
                            .accessibilityIdentifier("play.issue.received")
                    }
                } else {
                    Section {
                        // Same category control as the post-game feedback sheet (JourneyFeedbackSheet).
                        CYSegmented([
                            CYSegment(PostGameFeedbackCategory.place, "mp.feedback.category.place"),
                            CYSegment(PostGameFeedbackCategory.question, "mp.feedback.category.question"),
                            CYSegment(PostGameFeedbackCategory.other, "mp.feedback.category.other")
                        ], selection: $category)
                        .accessibilityLabel(Text("mp.feedback.category"))
                        .accessibilityIdentifier("play.issue.category")
                    }
                    Section {
                        TextField(text: $text, axis: .vertical) { Text("mp.feedback.placeholder") }
                            .lineLimit(3...6)
                            .onChange(of: text) { _, value in
                                let scalars = value.unicodeScalars
                                if scalars.count > PlayIssueReport.maxContent {
                                    text = String(String.UnicodeScalarView(scalars.prefix(PlayIssueReport.maxContent)))
                                }
                            }
                            .accessibilityLabel(Text("mp.feedback.text"))
                            .accessibilityIdentifier("play.issue.text")
                    } footer: {
                        if case .failed(let message) = phase {
                            if let message { Text(verbatim: message).foregroundStyle(.red) } else { Text("play.issue.failed").foregroundStyle(.red) }
                        }
                    }
                }
            }
            .cheinListSkin()
            .disabled(phase == .sending)
            .navigationTitle(Text("play.issue.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(phase == .received ? "action.done" : "action.close", action: onClose)
                        .accessibilityIdentifier("play.issue.close")
                }
                if phase != .received {
                    ToolbarItem(placement: .confirmationAction) {
                        if phase == .sending {
                            ProgressView()
                        } else {
                            Button("mp.feedback.submit") { Task { await submit() } }
                                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .accessibilityIdentifier("play.issue.submit")
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func submit() async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, phase != .sending else { return }
        phase = .sending
        do {
            _ = try await client.reportIssue(category: category, text: trimmed, runID: context.runID, topicID: context.topicID,
                                             chapterID: context.chapterID, nodeID: context.nodeID)
            phase = .received
        } catch is CancellationError {
            phase = .editing
        } catch {
            phase = .failed(PlayServerReason.sentence((error as? CityRetentionFailure)?.serverMessage, locale: locale))
        }
    }
}

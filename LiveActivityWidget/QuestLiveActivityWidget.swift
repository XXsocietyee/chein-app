import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Lock Screen and Dynamic Island presentation for `QuestLiveActivityAttributes`.
/// System fonts and colors only. Native r2 M4: compact / minimal / expanded regions for the orientation run
/// (`Text(timerInterval:)`), free-explore next stop and story audio, in the in-app island's symbols and tints.
/// Design P1 L9: taps carry `QuestWidgetLinks.liveActivity` (P-017 / G-087); stop / clue progress is a system
/// `ProgressView` in the activity's keyline tint (G-088).
/// Components r1 C1: the event "Starts in mm:ss · 加入" countdown (`Text(timerInterval:countsDown: true)`), a run
/// deadline countdown, the 50 m arrival with its 打卡 button, score / rank, and pause / resume buttons
/// (`QuestLiveActivityRunToggleIntent`, a `LiveActivityIntent`). Dark, high-contrast lock-screen surface.
/// ui-1 live-activity: black, white and grey only. Compact leading = stop n/m, minimal = the run timer, at most one
/// button (打卡 after arrival; pause / resume stay in the app and its mini bar), 队伍 n/m when the team is known,
/// and a stale running card (7.5 h) asks to open the app. No sound.
struct QuestLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: QuestLiveActivityAttributes.self) { context in
            QuestLiveActivityLockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .padding()
                .activityBackgroundTint(Color.black.opacity(0.82))
                .activitySystemActionForegroundColor(.white)
                .environment(\.colorScheme, .dark)
                .widgetURL(QuestWidgetLinks.liveActivity(context.attributes.kind, ticketID: context.attributes.ticketID))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    QuestLiveActivityHeader(attributes: context.attributes, state: context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    QuestLiveActivityClock(attributes: context.attributes, state: context.state, isStale: context.isStale)
                        .font(.title3.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    QuestLiveActivityIslandCenter(attributes: context.attributes, state: context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        QuestLiveActivityMetrics(attributes: context.attributes, state: context.state, isStale: context.isStale)
                        QuestLiveActivityActionRow(attributes: context.attributes, state: context.state, isStale: context.isStale)
                    }
                }
            } compactLeading: {
                QuestLiveActivityCompactLeading(attributes: context.attributes, state: context.state)
            } compactTrailing: {
                QuestLiveActivityCompactValue(attributes: context.attributes, state: context.state, isStale: context.isStale)
                    .font(.caption.monospacedDigit())
            } minimal: {
                QuestLiveActivityMinimal(attributes: context.attributes, state: context.state, isStale: context.isStale)
            }
            .keylineTint(QuestLiveActivityGlyph.tint(context.attributes.kind, mode: context.state.mode))
            .widgetURL(QuestWidgetLinks.liveActivity(context.attributes.kind, ticketID: context.attributes.ticketID))
        }
    }
}

/// Same symbols and tints as the in-app island (native r2 M4).
enum QuestLiveActivityGlyph {
    static func symbol(_ kind: QuestLiveActivityKind, mode: QuestLiveActivityMode? = nil) -> String {
        switch kind {
        case .roam: return "figure.walk"
        case .play:
            switch mode {
            case .orientation: return "stopwatch"
            case .explore: return "map"
            case nil: return "flag.checkered"
            }
        case .story: return "waveform"
        case .event: return "calendar.badge.clock"
        }
    }

    /// ui-1 live-activity: black, white and grey only (the card is always on a dark surface).
    static func tint(_ kind: QuestLiveActivityKind, mode: QuestLiveActivityMode?) -> Color { .white }
}

struct QuestLiveActivityGlyphView: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var body: some View {
        Image(systemName: state.arrived == true ? "mappin.and.ellipse" : QuestLiveActivityGlyph.symbol(attributes.kind, mode: state.mode))
            .foregroundStyle(QuestLiveActivityGlyph.tint(attributes.kind, mode: state.mode))
            .accessibilityLabel(Text(QuestLiveActivityTitles.key(attributes.kind, mode: state.mode)))
    }
}

enum QuestLiveActivityTitles {
    static func key(_ kind: QuestLiveActivityKind, mode: QuestLiveActivityMode?) -> LocalizedStringKey {
        switch kind {
        case .roam: return "liveActivity.roam.title"
        case .play:
            switch mode {
            case .orientation: return "liveActivity.orientation.title"
            case .explore: return "liveActivity.explore.title"
            case nil: return "liveActivity.play.title"
            }
        case .story: return "liveActivity.story.title"
        case .event: return "liveActivity.event.title"
        }
    }
}

/// Expanded centre: the next stop for play, the clip for story audio, nothing for roam.
struct QuestLiveActivityIslandCenter: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var body: some View {
        switch attributes.kind {
        case .play:
            if let name = state.stopName {
                Label {
                    if state.arrived == true {
                        Text("liveActivity.play.arrived") + Text(verbatim: " · " + name)
                    } else {
                        Text(verbatim: name)
                    }
                } icon: {
                    Image(systemName: state.arrived == true ? "checkmark.seal.fill" : "mappin.and.ellipse")
                        .foregroundStyle(state.arrived == true ? Color.white : Color.secondary)
                }
                .font(.subheadline)
                .lineLimit(1)
            }
        case .event:
            if let place = attributes.place {
                Label {
                    Text(verbatim: place).lineLimit(1)
                } icon: {
                    Image(systemName: "mappin.and.ellipse")
                }
                .font(.subheadline)
            }
        case .story:
            if let title = state.mediaTitle ?? attributes.title {
                Text(verbatim: title).font(.subheadline).lineLimit(1)
            }
        case .roam:
            EmptyView()
        }
    }
}

struct QuestLiveActivityLockScreenView: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    let isStale: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                QuestLiveActivityHeader(attributes: attributes, state: state)
                Spacer()
                QuestLiveActivityClock(attributes: attributes, state: state, isStale: isStale)
                    .font(.title2.monospacedDigit())
                    .multilineTextAlignment(.trailing)
            }
            QuestLiveActivityMetrics(attributes: attributes, state: state, isStale: isStale)
            QuestLiveActivityActionRow(attributes: attributes, state: state, isStale: isStale)
        }
    }
}

/// ui-1 live-activity: a running card older than 7.5 h (`QuestLiveActivityPolicy.runStaleAfter`) may be out of date.
enum QuestLiveActivityStale {
    static func shows(_ attributes: QuestLiveActivityAttributes, _ state: QuestLiveActivityContent, isStale: Bool) -> Bool {
        isStale && QuestLiveActivityPolicyView.isRun(attributes.kind) && state.status != .finished
    }
}

/// The widget extension does not compile `QuestLiveActivityMapping.swift`; the run kinds are repeated here.
enum QuestLiveActivityPolicyView {
    static func isRun(_ kind: QuestLiveActivityKind) -> Bool { kind == .play || kind == .roam }
}

/// ui-1 live-activity: compact leading reads stop n/m for a run with stops, else the activity's glyph.
struct QuestLiveActivityCompactLeading: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var body: some View {
        if attributes.kind == .play, state.status != .finished, let stop = QuestLiveActivityText.stop(state) {
            Text(verbatim: stop)
                .font(.caption.weight(.semibold).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(Color.white)
                .contentTransition(.numericText())
                .accessibilityLabel(Text("liveActivity.play.progress"))
                .accessibilityValue(Text(verbatim: stop))
        } else {
            QuestLiveActivityGlyphView(attributes: attributes, state: state)
        }
    }
}

/// ui-1 live-activity: minimal is the run timer while it runs; the glyph otherwise (paused, untimed, stale, no run).
struct QuestLiveActivityMinimal: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    let isStale: Bool
    var body: some View {
        if QuestLiveActivityPolicyView.isRun(attributes.kind), !isStale, let interval = state.timerInterval {
            Text(timerInterval: interval, countsDown: false)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 40)
                .foregroundStyle(Color.white)
        } else {
            QuestLiveActivityGlyphView(attributes: attributes, state: state)
        }
    }
}

struct QuestLiveActivityHeader: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                if let title = attributes.title {
                    Text(verbatim: title).lineLimit(1)
                } else {
                    // i18n r1: "Orientation run" / "Free explore" may need two lines in the narrow leading region.
                    Text(QuestLiveActivityTitles.key(attributes.kind, mode: state.mode))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: QuestLiveActivityGlyph.symbol(attributes.kind, mode: state.mode))
                    .foregroundStyle(QuestLiveActivityGlyph.tint(attributes.kind, mode: state.mode))
            }
            .font(.headline)
            switch state.status {
            case .paused where attributes.kind == .story: Text("liveActivity.story.paused").font(.caption).foregroundStyle(.secondary)
            case .active where attributes.kind == .event:
                if let place = attributes.place {
                    Text(verbatim: place).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            case .paused: Text("liveActivity.status.paused").font(.caption).foregroundStyle(.secondary)
            case .finished: Text("liveActivity.status.finished").font(.caption).foregroundStyle(.secondary)
            case .active: EmptyView()
            }
        }
    }
}

/// Running: system timer that keeps counting while the app is suspended. Paused or finished: frozen value.
/// Components r1 C1: an event counts down to its start (`countsDown: true`), then reads 已开始.
struct QuestLiveActivityClock: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    let isStale: Bool
    var body: some View {
        if attributes.kind == .event {
            if !isStale, let interval = state.startInterval(now: Date()) {
                Text(timerInterval: interval, countsDown: true)
                    .foregroundStyle(QuestLiveActivityGlyph.tint(.event, mode: nil))
            } else {
                Text("liveActivity.event.started")
            }
        } else if let interval = state.timerInterval {
            Text(timerInterval: interval, countsDown: false)
        } else if state.elapsedSeconds != nil {
            Text(verbatim: QuestLiveActivityText.elapsed(state.elapsedSeconds))
        } else {
            EmptyView()
        }
    }
}

struct QuestLiveActivityMetrics: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    let isStale: Bool
    var body: some View {
        if QuestLiveActivityStale.shows(attributes, state, isStale: isStale) {
            // ui-1 live-activity: after 7.5 h the values may be old; the card asks to open the app instead.
            Label("liveActivity.stale.openApp", systemImage: "arrow.up.forward.app")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            kindMetrics
        }
    }

    @ViewBuilder private var kindMetrics: some View {
        switch attributes.kind {
        case .roam:
            HStack {
                QuestLiveActivityMetric(label: "liveActivity.roam.distance", value: QuestLiveActivityText.distance(state.distanceMeters))
                Spacer()
                QuestLiveActivityMetric(label: "liveActivity.roam.places", value: state.placesRevealed.map(String.init) ?? "—")
            }
        case .play:
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("liveActivity.play.stop").font(.caption).foregroundStyle(.secondary)
                        if let name = state.stopName {
                            Text(verbatim: name).font(.body).lineLimit(1)
                        }
                        if state.stopIndex != nil {
                            Text(verbatim: QuestLiveActivityText.fraction(state.stopIndex, state.stopCount))
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if state.nextDistanceMeters != nil {
                        QuestLiveActivityMetric(label: "liveActivity.play.nextDistance", value: QuestLiveActivityText.distance(state.nextDistanceMeters))
                        Spacer()
                    }
                    QuestLiveActivityMetric(label: "liveActivity.play.clues", value: QuestLiveActivityText.fraction(state.cluesSolved, state.cluesTotal))
                    if let team = QuestLiveActivityText.team(state) {
                        Spacer()
                        QuestLiveActivityMetric(label: "liveActivity.play.team", value: team)
                    }
                }
                QuestLiveActivityProgress(attributes: attributes, state: state)
                QuestLiveActivityRunExtras(state: state)
            }
        case .story:
            HStack {
                Label {
                    Text(state.mediaPlaying == true ? "liveActivity.story.playing" : "liveActivity.story.paused")
                } icon: {
                    Image(systemName: state.mediaPlaying == true ? "speaker.wave.2.fill" : "pause.fill")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Spacer()
            }
        case .event:
            QuestLiveActivityJoinRow(state: state, isStale: isStale, ticketID: attributes.ticketID)
        }
    }
}

/// G-088: system progress bar for the stops (or, without stops, the clues), tinted like the keyline.
struct QuestLiveActivityProgress: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var body: some View {
        let stops = QuestLiveActivityText.progress(state.stopIndex, state.stopCount)
        if let progress = stops ?? QuestLiveActivityText.progress(state.cluesSolved, state.cluesTotal) {
            ProgressView(value: progress.value, total: progress.total)
                .tint(QuestLiveActivityGlyph.tint(attributes.kind, mode: state.mode))
                .accessibilityLabel(Text(stops == nil ? "liveActivity.play.clues" : "liveActivity.play.progress"))
                .accessibilityValue(Text(verbatim: stops == nil
                    ? QuestLiveActivityText.fraction(state.cluesSolved, state.cluesTotal)
                    : QuestLiveActivityText.fraction(state.stopIndex, state.stopCount)))
        }
    }
}

struct QuestLiveActivityMetric: View {
    let label: LocalizedStringKey
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // i18n r1: English metric labels ("To next stop") wrap instead of truncating; the value stays one line.
            Text(label).font(.caption).foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: value).font(.body.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                // G6 polish: distance / clues / score roll between updates instead of jumping (system-animated,
                // so it follows Reduce Motion).
                .contentTransition(.numericText())
        }
        // VoiceOver reads "Distance, 1.2 km" as one element instead of two unrelated texts.
        .accessibilityElement(children: .combine)
    }
}

/// Compact trailing slot: the running timer when there is one (orientation run, roam walk, story audio elapsed),
/// otherwise distance (roam), distance to the next stop or clue progress (play), or the paused glyph (story).
struct QuestLiveActivityCompactValue: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    let isStale: Bool
    var body: some View {
        if attributes.kind == .event {
            if !isStale, let interval = state.startInterval(now: Date()) {
                Text(timerInterval: interval, countsDown: true)
                    .frame(maxWidth: 52)
            } else {
                Image(systemName: "ticket.fill")
                    .accessibilityLabel(Text("liveActivity.event.started"))
            }
        } else if state.arrived == true {
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(Color.white)
                .accessibilityLabel(Text("liveActivity.play.arrived"))
        } else if let interval = state.timerInterval {
            Text(timerInterval: interval, countsDown: false)
                .frame(maxWidth: 52)
        } else {
            switch attributes.kind {
            // i18n r1: "0.3 mi" / "1.2 km" in the compact slot: one line, shrink the number rather than clip it.
            case .roam: Text(verbatim: QuestLiveActivityText.distance(state.distanceMeters))
                .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: 52)
                .contentTransition(.numericText())
            case .play:
                if state.nextDistanceMeters != nil {
                    Text(verbatim: QuestLiveActivityText.distance(state.nextDistanceMeters))
                        .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: 52)
                        .contentTransition(.numericText())
                } else {
                    Text(verbatim: QuestLiveActivityText.fraction(state.cluesSolved, state.cluesTotal))
                        .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: 52)
                        .contentTransition(.numericText())
                }
            case .story:
                Image(systemName: state.mediaPlaying == true ? "speaker.wave.2.fill" : "pause.fill")
                    .accessibilityLabel(Text(state.mediaPlaying == true ? "liveActivity.story.playing" : "liveActivity.story.paused"))
            case .event:
                EmptyView()
            }
        }
    }
}

// MARK: Components r1 C1

/// Run deadline countdown and the player's server score / rank, when known.
struct QuestLiveActivityRunExtras: View {
    let state: QuestLiveActivityContent
    var body: some View {
        let deadline = state.deadlineInterval(now: Date())
        if deadline != nil || state.score != nil || state.rank != nil {
            HStack(alignment: .top) {
                if let deadline {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("liveActivity.play.deadline").font(.caption).foregroundStyle(.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Text(timerInterval: deadline, countsDown: true).font(.body.monospacedDigit())
                    }
                    Spacer()
                }
                if state.score != nil {
                    QuestLiveActivityMetric(label: "liveActivity.play.score", value: state.score.map(String.init) ?? "—")
                    Spacer()
                }
                if state.rank != nil {
                    QuestLiveActivityMetric(label: "liveActivity.play.rank", value: QuestLiveActivityText.rank(state.rank))
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// "Starts in mm:ss · 加入": the countdown to the session start, then 已开始, with the 加入 link to 票夹 (the ticket's pass).
struct QuestLiveActivityJoinRow: View {
    let state: QuestLiveActivityContent
    let isStale: Bool
    /// mp-nav r3 (29): 加入 opens this ticket's pass; nil keeps 票夹.
    var ticketID: Int? = nil
    var body: some View {
        HStack(spacing: 8) {
            if !isStale, let interval = state.startInterval(now: Date()) {
                HStack(spacing: 4) {
                    Text("liveActivity.event.startsIn")
                    Text(timerInterval: interval, countsDown: true)
                        .monospacedDigit()
                        .frame(maxWidth: 72, alignment: .leading)
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            } else {
                Text("liveActivity.event.started").font(.subheadline)
            }
            Spacer()
            Link(destination: QuestWidgetLinks.eventTicket(ticketID)) {
                Label("liveActivity.event.join", systemImage: "ticket.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white))
                    .foregroundStyle(Color.black)
            }
            .accessibilityLabel(Text("liveActivity.event.join"))
        }
    }
}

/// ui-1 live-activity: at most ONE button, 打卡 at the arrived stop (opens the punch sheet), otherwise none.
/// Pause / resume stay in the app (run screen and mini bar); `QuestLiveActivityRunToggleIntent` is kept for placed builds.
struct QuestLiveActivityActionRow: View {
    let attributes: QuestLiveActivityAttributes
    let state: QuestLiveActivityContent
    var isStale = false
    private var checkIn: Bool {
        attributes.kind == .play && state.arrived == true && state.status != .finished
            && !QuestLiveActivityStale.shows(attributes, state, isStale: isStale)
    }
    var body: some View {
        if checkIn {
            Button(intent: QuestLiveActivityCheckInIntent()) {
                Label("liveActivity.action.checkIn", systemImage: "checkmark.seal")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.white)
            .font(.subheadline.weight(.semibold))
            .accessibilityLabel(Text("liveActivity.action.checkIn"))
        }
    }
}

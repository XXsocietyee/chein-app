import CheinDesign
import CheinRoute
import SwiftUI

/// Account entry for 「城市日课」. Hidden outside the signed-in root (no `cityRetention` client).
@MainActor struct CityDailyLessonAccountLink: View {
    @Environment(\.cityRetention) private var retention
    var body: some View {
        // 1.0: daily question, streak and festival calendar are not served (`api/retention/*`, `api/festival/calendar`,
        // CheinUnservedFeature.playExtras).
        if CheinUnservedFeature.playExtras.isShown, let retention, retention.isConfigured {
            NavigationLink { CityDailyLessonView(client: retention).cyPushedChrome() } label: {
                Label("cityLesson.title", systemImage: "calendar.badge.checkmark")
            }
            .accessibilityIdentifier("account.cityLesson")
        }
    }
}

/// r17-L16 §1/§3/§4: today's city question (question → answer → result, the correct option, the teased route and the
/// spoiler-free grid to share), the weekly streak with its earned freezes, and the city festival calendar.
/// Freezes are earned only; there is no purchase here.
@MainActor struct CityDailyLessonView: View {
    let client: CityRetentionClient

    private enum Load<Value: Equatable>: Equatable {
        case loading, loaded(Value), failed
        var value: Value? { if case .loaded(let value) = self { return value }; return nil }
    }

    @State private var question: Load<DailyQuestion> = .loading
    @State private var streak: Load<RetentionStreak> = .loading
    @State private var calendar: Load<FestivalCalendar> = .loading
    @State private var grid: DailyGrid?
    @State private var selected: String?
    @State private var answering = false
    @State private var answerProblem: String?
    @State private var answerFailed = false
    @State private var toast: LocalizedStringKey?

    var body: some View {
        List {
            questionSection
            if let current = question.value, let result = current.result { resultSection(current, result) }
            streakSection
            calendarSection
        }
        .cheinListSkin()
        .navigationTitle(Text("cityLesson.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .cyToast(message: $toast, tone: .info)
        .accessibilityIdentifier("cityLesson.view")
    }

    // MARK: Question

    @ViewBuilder private var questionSection: some View {
        Section {
            switch question {
            case .loading:
                ProgressView().frame(maxWidth: .infinity)
            case .failed:
                Text("cityLesson.question.unavailable").foregroundStyle(.secondary)
                    .accessibilityIdentifier("cityLesson.question.unavailable")
            case .loaded(let current):
                Text(verbatim: current.prompt).font(.headline).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("cityLesson.prompt")
                ForEach(current.options) { option in optionRow(option, in: current) }
                if !current.answered { answerControls(current) }
            }
        } header: {
            if let current = question.value {
                HStack(spacing: 4) {
                    Text("cityLesson.question.header \(current.no)")
                    if let city = current.city { Text(verbatim: "· " + city) }
                }
            }
        }
    }

    @ViewBuilder private func optionRow(_ option: DailyQuestionOption, in current: DailyQuestion) -> some View {
        if let result = current.result {
            let isCorrect = result.correctOptionID == option.id
            let isMine = selected == option.id
            HStack {
                Text(verbatim: option.text)
                Spacer(minLength: 8)
                if isCorrect {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        .accessibilityLabel(Text("cityLesson.result.answer"))
                } else if isMine {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.red).accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            Button { selected = option.id } label: {
                HStack {
                    Text(verbatim: option.text).foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Image(systemName: selected == option.id ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(selected == option.id ? CYColor.brand : Color.secondary)
                        .accessibilityHidden(true)
                }
            }
            .disabled(answering)
            .accessibilityAddTraits(selected == option.id ? .isSelected : [])
            .accessibilityIdentifier("cityLesson.option." + option.id)
        }
    }

    @ViewBuilder private func answerControls(_ current: DailyQuestion) -> some View {
        if let answerProblem {
            Text(verbatim: answerProblem).font(.footnote).foregroundStyle(.red)
        } else if answerFailed {
            Text("cityLesson.answer.failed").font(.footnote).foregroundStyle(.red)
        }
        if client.isSignedIn {
            Button {
                Task { await answer(current) }
            } label: {
                HStack {
                    Spacer()
                    if answering { ProgressView() } else { Text("cityLesson.submit").bold() }
                    Spacer()
                }
            }
            .disabled(selected == nil || answering)
            .accessibilityIdentifier("cityLesson.submit")
        } else {
            Text("cityLesson.signIn").foregroundStyle(.secondary)
        }
    }

    // MARK: Result

    @ViewBuilder private func resultSection(_ current: DailyQuestion, _ result: DailyAnswerResult) -> some View {
        Section {
            Label {
                Text(result.correct ? "cityLesson.result.correct" : "cityLesson.result.wrong").font(.headline)
            } icon: {
                Image(systemName: result.correct ? "checkmark.seal.fill" : "xmark.seal")
                    .foregroundStyle(result.correct ? Color.green : Color.secondary)
            }
            .accessibilityIdentifier("cityLesson.result")
            if let correct = current.options.first(where: { $0.id == result.correctOptionID }) {
                LabeledContent { Text(verbatim: correct.text) } label: { Text("cityLesson.result.answer") }
            }
            if let topicID = result.teaseTopicID {
                NavigationLink { client.topicDestination(topicID) } label: {
                    Label("cityLesson.tease", systemImage: "map")
                }
                .accessibilityIdentifier("cityLesson.tease")
            }
            if let shared = result.grid ?? grid {
                let text = DailyGridFormatter.shareText(shared, no: current.no)
                Text(verbatim: text).font(.body.monospaced()).textSelection(.enabled)
                    .accessibilityIdentifier("cityLesson.grid")
                ShareLink(item: text) { Label("cityLesson.share", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("cityLesson.share")
                Button {
                    LocalPasteboard.copy(text)
                    toast = "cityLesson.copied"
                } label: { Label("cityLesson.copy", systemImage: "doc.on.doc") }
                .accessibilityIdentifier("cityLesson.copy")
            }
        }
    }

    // MARK: Streak

    @ViewBuilder private var streakSection: some View {
        if client.isSignedIn {
            Section("cityLesson.streak") {
                switch streak {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity)
                case .failed:
                    Text("cityLesson.streak.unavailable").foregroundStyle(.secondary)
                case .loaded(let value):
                    LabeledContent { Text("cityLesson.streak.weeks \(value.current)").monospacedDigit() } label: {
                        Text("cityLesson.streak.current")
                    }
                    LabeledContent { Text("cityLesson.streak.weeks \(value.best)").monospacedDigit() } label: {
                        Text("cityLesson.streak.best")
                    }
                    LabeledContent { Text(verbatim: RetentionStreakFormatter.freezeText(value)).monospacedDigit() } label: {
                        Text("cityLesson.streak.freezes")
                    }
                    weekRow(value)
                    Text(value.thisWeekDone ? "cityLesson.streak.thisWeek.done" : "cityLesson.streak.thisWeek.open")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func weekRow(_ value: RetentionStreak) -> some View {
        let kept = RetentionStreakFormatter.row(value).filter { $0 == .done || $0 == .frozen }.count
        return HStack(spacing: 6) {
            ForEach(Array(RetentionStreakFormatter.row(value).enumerated()), id: \.offset) { _, state in
                weekCell(state)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("cityLesson.streak.row \(kept)"))
        .accessibilityIdentifier("cityLesson.streak.row")
    }

    @ViewBuilder private func weekCell(_ state: RetentionWeekState?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        ZStack {
            switch state {
            case .done?: shape.fill(Color.green)
            case .frozen?: shape.fill(Color.cyan.opacity(0.35)); Image(systemName: "snowflake").font(.caption).foregroundStyle(.cyan)
            case .miss?: shape.fill(Color.secondary.opacity(0.25))
            case .open?: shape.strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3]))
            case nil: shape.fill(Color.secondary.opacity(0.08))
            }
        }
        .frame(width: 26, height: 26)
    }

    // MARK: Calendar

    @ViewBuilder private var calendarSection: some View {
        Section("cityLesson.calendar") {
            switch calendar {
            case .loading:
                ProgressView().frame(maxWidth: .infinity)
            case .failed:
                Text("cityLesson.calendar.unavailable").foregroundStyle(.secondary)
            case .loaded(let value):
                if value.active == nil && value.upcoming.isEmpty {
                    Text("cityLesson.calendar.empty").foregroundStyle(.secondary)
                }
                if let active = value.active {
                    festivalRow(active, active: true)
                }
                ForEach(value.upcoming, id: \.key) { festivalRow($0, active: false) }
            }
        }
    }

    private func festivalRow(_ window: FestivalWindow, active: Bool) -> some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                if let range = FestivalCalendarFormatter.dayRange(window) { Text(verbatim: range).monospacedDigit() }
                if active, let left = FestivalCalendarFormatter.daysLeft(window) {
                    Text("cityLesson.calendar.daysLeft \(left)").font(.caption).foregroundStyle(.secondary)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: window.name)
                if active {
                    Text("cityLesson.calendar.now").font(.caption.weight(.semibold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(CYColor.brand.opacity(0.15), in: Capsule())
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cityLesson.festival." + window.key)
    }

    // MARK: Loading

    private func load() async {
        let nextQuestion = try? await client.dailyQuestion()
        let nextCalendar = try? await client.calendar()
        var nextStreak: RetentionStreak?
        var nextGrid: DailyGrid?
        if client.isSignedIn {
            nextStreak = try? await client.streak()
            nextGrid = try? await client.grid()
        }
        if Task.isCancelled { return }
        if let nextQuestion { question = .loaded(nextQuestion) } else { question = .failed }
        if let nextCalendar { calendar = .loaded(nextCalendar) } else { calendar = .failed }
        if let nextStreak { streak = .loaded(nextStreak) } else { streak = .failed }
        grid = nextGrid
    }

    private func answer(_ current: DailyQuestion) async {
        guard let option = selected, !answering else { return }
        answering = true; answerProblem = nil; answerFailed = false
        defer { answering = false }
        do {
            let result = try await client.answer(date: current.date, optionID: option)
            question = .loaded(current.answering(result))
            if let next = result.grid { grid = next }
            if let next = try? await client.streak() { streak = .loaded(next) }
        } catch is CancellationError {
            return
        } catch {
            if let message = (error as? CityRetentionFailure)?.serverMessage { answerProblem = message } else { answerFailed = true }
        }
    }
}

import Foundation
import CheinRoute
import L04Passport
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// r17-L16 城市日课 for the 探索目标 page: `api/retention/daily-question`, `/streak` and `api/festival/calendar`.
/// The page draws nothing while this build may not send these routes (`CityRetentionClient.opens`).
extension L04PassportLive {
    private var lessonClient: CityRetentionClient? {
        // 1.0: daily question, streak and festival calendar follow the launch switch (CheinUnservedFeature.playExtras).
        guard CheinUnservedFeature.playExtras.isShown, let session else { return nil }
        let client = CityRetentionBridge.client(for: session)
        return client.isSignedIn && client.opens(CityRetentionRoute.dailyQuestion) ? client : nil
    }

    func l04Lesson() async -> L04LiveLesson? {
        guard let client = lessonClient else { return nil }
        let question = try? await client.dailyQuestion()
        let streak = try? await client.streak()
        let calendar = try? await client.calendar()
        let lesson = L04LiveLesson(question: question.map(Self.question), streak: streak.map(Self.streak), festivals: calendar.map(Self.festivals) ?? [])
        return lesson.isEmpty ? nil : lesson
    }

    func l04AnswerLesson(date: String, optionID: String) async -> L04LessonAnswer {
        guard let client = lessonClient else { return .failed(message: "") }
        do {
            let result = try await client.answer(date: date, optionID: optionID)
            return .answered(Self.result(result, number: 0))
        } catch {
            return .failed(message: PlayerSafeMessage.display((error as? CityRetentionFailure)?.serverMessage) ?? "")
        }
    }

    static func question(_ value: DailyQuestion) -> L04LessonQuestion {
        L04LessonQuestion(date: value.date, number: value.no, prompt: value.prompt,
                          options: value.options.map { L04LessonOption(id: $0.id, text: $0.text) },
                          result: value.result.map { result($0, number: value.no) })
    }

    static func result(_ value: DailyAnswerResult, number: Int) -> L04LessonResult {
        // Without the day's number only the server's own line is shared.
        let share = value.grid.flatMap { grid in number > 0 || !grid.text.isEmpty ? DailyGridFormatter.shareText(grid, no: number) : nil }
        return L04LessonResult(correct: value.correct, correctOptionID: value.correctOptionID, topicID: value.teaseTopicID, shareText: share)
    }

    static func streak(_ value: RetentionStreak) -> L04LessonStreak {
        let weeks = RetentionStreakFormatter.row(value).map { state -> L04LessonWeek in
            switch state {
            case .done?: return .done
            case .frozen?: return .frozen
            case .miss?: return .missed
            case .open?: return .open
            case nil: return .unknown
            }
        }
        return L04LessonStreak(current: value.current, best: value.best, freezes: value.freezes, freezeMax: value.freezeMax, weeks: weeks)
    }

    static func festivals(_ value: FestivalCalendar) -> [L04LessonFestival] {
        ([value.active].compactMap { $0 } + value.upcoming).compactMap { window in
            guard let days = FestivalCalendarFormatter.dayRange(window) else { return nil }
            return L04LessonFestival(id: window.key, name: window.name, days: days, daysLeft: FestivalCalendarFormatter.daysLeft(window))
        }
    }
}

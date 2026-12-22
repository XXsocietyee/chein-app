import CheinDesign
import CheinRoute
import SwiftUI

// r17-L16 城市日课 on the existing 探索目标 page (the mini program puts it on the same page). One card: today's question,
// then its result; the weekly streak with freezes that are only earned; the festival days. No page of its own.

public struct L04LessonOption: Sendable, Equatable, Identifiable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// The server sends the right option only after the answer.
public struct L04LessonResult: Sendable, Equatable {
    public let correct: Bool
    public let correctOptionID: String?
    /// The route the question is about; nil when the server names none.
    public let topicID: Int?
    /// Right / wrong squares for the week. Never the question or the answer.
    public let shareText: String?

    public init(correct: Bool, correctOptionID: String?, topicID: Int?, shareText: String?) {
        self.correct = correct
        self.correctOptionID = correctOptionID
        self.topicID = topicID
        self.shareText = shareText
    }
}

public struct L04LessonQuestion: Sendable, Equatable {
    public let date: String
    public let number: Int
    public let prompt: String
    public let options: [L04LessonOption]
    public let result: L04LessonResult?

    public init(date: String, number: Int, prompt: String, options: [L04LessonOption], result: L04LessonResult?) {
        self.date = date
        self.number = number
        self.prompt = prompt
        self.options = options
        self.result = result
    }
}

public enum L04LessonWeek: Sendable, Equatable {
    case done, frozen, missed, open, unknown
}

public struct L04LessonStreak: Sendable, Equatable {
    public let current: Int
    public let best: Int
    public let freezes: Int
    public let freezeMax: Int
    /// The last eight weeks, oldest first.
    public let weeks: [L04LessonWeek]

    public init(current: Int, best: Int, freezes: Int, freezeMax: Int, weeks: [L04LessonWeek]) {
        self.current = current
        self.best = best
        self.freezes = freezes
        self.freezeMax = freezeMax
        self.weeks = weeks
    }
}

public struct L04LessonFestival: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    /// "2/17–2/21".
    public let days: String
    /// Whole days left for the one running now; nil for later ones.
    public let daysLeft: Int?

    public init(id: String, name: String, days: String, daysLeft: Int?) {
        self.id = id
        self.name = name
        self.days = days
        self.daysLeft = daysLeft
    }
}

public struct L04LiveLesson: Sendable, Equatable {
    public var question: L04LessonQuestion?
    public let streak: L04LessonStreak?
    public let festivals: [L04LessonFestival]

    public init(question: L04LessonQuestion?, streak: L04LessonStreak?, festivals: [L04LessonFestival]) {
        self.question = question
        self.streak = streak
        self.festivals = festivals
    }

    public var isEmpty: Bool { question == nil && streak == nil && festivals.isEmpty }
}

public enum L04LessonAnswer: Sendable, Equatable {
    case answered(L04LessonResult)
    case failed(message: String)
}

struct L04CityLessonCard: View {
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang
    @Binding var lesson: L04LiveLesson?
    @State private var busyOption: String?

    var body: some View {
        if let lesson, !lesson.isEmpty {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(L04Copy.c("城市日课", "City Daily").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                if let question = lesson.question { questionBlock(question) }
                if let streak = lesson.streak { streakBlock(streak) }
                ForEach(lesson.festivals) { festival in festivalRow(festival) }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @MainActor static func load(into lesson: Binding<L04LiveLesson?>) async {
        guard let data = CheinData.resolve(L04PassportData.self), data.l04SignedIn else { return }
        let next = await data.l04Lesson()
        if !Task.isCancelled, let next { lesson.wrappedValue = next }
    }

    private func answer(_ option: L04LessonOption, in question: L04LessonQuestion) async {
        guard busyOption == nil, let data = CheinData.resolve(L04PassportData.self) else { return }
        busyOption = option.id
        let outcome = await data.l04AnswerLesson(date: question.date, optionID: option.id)
        busyOption = nil
        switch outcome {
        case .answered(let result):
            if result.correct { session.succeed() } else { session.warn() }
            lesson?.question = L04LessonQuestion(date: question.date, number: question.number, prompt: question.prompt, options: question.options, result: result)
            // The streak may have moved with this answer.
            await Self.load(into: $lesson)
        case .failed(let message):
            session.warn()
            session.say(message.isEmpty ? L04Copy.c("没有提交成功", "Couldn't send") : CheinCopy(zh: message, en: message))
        }
    }

    @ViewBuilder
    private func questionBlock(_ question: L04LessonQuestion) -> some View {
        Text(question.prompt)
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .l04Wrap()
        if let result = question.result {
            Text((result.correct ? L04Copy.c("答对了", "Correct") : L04Copy.c("没答对", "Not this time")).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(result.correct ? CheinColor.success : CheinColor.textSecondary)
                .accessibilityIdentifier("goals.lesson.result")
            if let right = question.options.first(where: { $0.id == result.correctOptionID }) {
                Text(L04Copy.c("正确答案：\(right.text)", "Answer: \(right.text)").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
            }
            HStack(spacing: CheinSpace.side) {
                if let topicID = result.topicID {
                    L04Hit(haptic: .light) { session.open(CheinLink.to("topic-detail"), params: ["id": String(topicID)]) } label: {
                        capsule(L04Copy.c("去这条路线", "Go to the route"))
                    }
                }
                if let share = result.shareText {
                    ShareLink(item: share) { capsule(L04Copy.c("分享", "Share")) }
                }
            }
        } else {
            ForEach(question.options) { option in
                CheinButton(option.text, kind: .secondary, enabled: busyOption == nil, haptic: .light, identifier: "goals.lesson.option") {
                    Task { await answer(option, in: question) }
                }
            }
        }
    }

    private func streakBlock(_ streak: L04LessonStreak) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack {
                Text(L04Copy.c("每周连签 \(streak.current) 周", "\(streak.current)-week streak").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(L04Copy.c("最长 \(streak.best) 周 · 冻结卡 \(streak.freezes)/\(streak.freezeMax)", "Best \(streak.best) · Freezes \(streak.freezes)/\(streak.freezeMax)").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            HStack(spacing: CheinRadius.xs) {
                ForEach(Array(streak.weeks.enumerated()), id: \.offset) { _, week in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(color(week))
                        .frame(height: CheinRadius.xs)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("goals.lesson.streak")
    }

    private func color(_ week: L04LessonWeek) -> Color {
        switch week {
        case .done: return CheinColor.success
        case .frozen: return CheinColor.accent
        case .open: return CheinColor.textTertiary
        case .missed, .unknown: return CheinColor.secondaryFill
        }
    }

    private func festivalRow(_ festival: L04LessonFestival) -> some View {
        HStack {
            Text(festival.name)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer()
            Text(festival.daysLeft.map { L04Copy.c("还剩 \($0) 天", "\($0) days left").text(lang) } ?? festival.days)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func capsule(_ title: CheinCopy) -> some View {
        Text(title.text(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}

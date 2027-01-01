#if canImport(UIKit)
import CheinDesign
import SRQuestions
import SRStory
import SwiftUI

/// Branch text stays in the book. The existing shell owns the deadline, outbox and server verdict.
struct StoryInlineChoice: View {
    let scope: String, outbox: any QZOutbox
    let submit: (QZSession.Request) async -> QZSubmitResult
    let finish: (QZFinished) -> Void
    @State private var shell: QZShell
    @State private var record: QZStoryRecord
    @State private var taps = 0
    @State private var optionsHeight = 0.0
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(ask: StoryRunQuestion, scope: String, outbox: any QZOutbox,
         submit: @escaping (QZSession.Request) async -> QZSubmitResult, finish: @escaping (QZFinished) -> Void) {
        self.scope = scope; self.outbox = outbox; self.submit = submit; self.finish = finish
        let saved = outbox.load(scope: scope, questionID: ask.question.id)
        let previous = QZStoryMemory.record(ask.question.id, scope: scope)
        var written = QZStoryRecord(scope: scope)
        if case .story(let step) = ask.question.body {
            written = (previous ?? written).entering(step)
        }
        _record = State(initialValue: written)
        _shell = State(initialValue: QZShell(question: ask.question, scope: scope, missedBefore: ask.missedBefore,
                                            passed: ask.passed, answer: ask.answer, saved: saved, entrance: false))
    }

    private var now: Double { Date().timeIntervalSince1970 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(record.said.enumerated()), id: \.offset) { i, choice in
                Text(verbatim: choice.text).font(.body.weight(.semibold))
                if i + 1 < record.said.count && !choice.after.isEmpty {
                    StoryTextView(text: choice.after, revealed: true, tail: nil)
                }
            }
            if case .story(let step) = shell.session.question.body {
                if !step.terminal && !step.title.isEmpty { Text(verbatim: step.title).font(.headline) }
                if !step.terminal && !step.text.isEmpty { StoryTextView(text: step.text, revealed: true, tail: nil) }
                let reply = shell.storyHint(now)
                if !reply.isEmpty && reply != step.text { Text(verbatim: reply) }
                if shell.session.phase == .unsent {
                    option(StoryStopCopy.retry.text(lang)) { pick(nil, in: step) }
                } else if shell.stage == .reading {
                    VStack(alignment: .leading, spacing: 16) {
                        if !shell.closing.isEmpty { Text(verbatim: shell.closing) }
                        else if step.terminal {
                            if !step.title.isEmpty { Text(verbatim: step.title).font(.headline) }
                            if !step.text.isEmpty { Text(verbatim: step.text) }
                        }
                        option(StoryStopCopy.goOn.text(lang)) {
                            apply(shell.proceed())
                        }
                        .disabled(!shell.canContinue)
                    }
                    .anchorPreference(key: StoryStationAnchor.self, value: .bounds) {
                        .init(bounds: $0, reply: true)
                    }
                } else {
                    ForEach(Array(step.options.enumerated()), id: \.offset) { _, row in
                        option(row.text) { pick(row.id, in: step) }
                    }
                    .disabled(!shell.session.phase.canTouch)
                }
            }
        }
        .foregroundStyle(skin.ink)
        .transformAnchorPreference(key: StoryStationAnchor.self, value: .bounds) { target, bounds in
            if target == nil { target = .init(bounds: bounds, reply: false) }
        }
        // 撤选项时保留原高度，避免系统先把正文夹回底部，再滚到应声。
        .onGeometryChange(for: Double.self) { $0.size.height } action: { height in
            if shell.stage == .live { optionsHeight = height }
        }
        .frame(minHeight: shell.stage == .reading ? optionsHeight : 0, alignment: .top)
        .animation(shell.stage == .reading || reduced ? nil : .easeInOut(duration: 0.2), value: shell.path)
        .sensoryFeedback(.selection, trigger: taps)
        .task {
            shell.startClock(now)
            while !Task.isCancelled, shell.deadline != nil, shell.stage != .closed {
                apply(shell.tick(now))
                guard (try? await Task.sleep(for: .milliseconds(250))) != nil else { break }
            }
        }
    }

    private func option(_ text: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(verbatim: text).font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(skin.ink.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.cheinRow)
        .accessibilityIdentifier("story.choice")
    }

    private func pick(_ option: String?, in step: QZStoryStep) {
        apply(shell.tick(now))
        guard phase == .active, shell.stage == .live, !step.terminal,
              let action = StoryChoiceAction.resolve(option, options: step.options.map(\.id),
                  pending: shell.session.phase == .unsent, busy: shell.session.phase == .sending,
                  current: shell.session.question.body == .story(step)) else { return }
        switch action {
        case .retry: apply(shell.resend())
        case .choose(let id):
            guard let index = step.options.firstIndex(where: { $0.id == id }) else { return }
            apply(shell.handle(.submit(.branch(index: index, optionID: id)), now: now, id: UUID().uuidString))
        }
    }

    private func apply(_ effects: [QZShell.Effect]) {
        for effect in effects {
            switch effect {
            case .save(let value): outbox.save(value)
            case .send(let request):
                if case .branch(let i, let id) = request.payload,
                   case .story(let step) = shell.session.question.body, step.options.indices.contains(i),
                   step.options[i].id == id {
                    let words = step.options[i].text
                    record.pending = QZStorySaid(text: words, after: "", fontSize: 17, lines: [words], dwell: [])
                    QZStoryMemory.save(record, request.questionID)
                }
                taps += 1
                Task { @MainActor in
                    let result = await submit(request)
                    guard shell.session.pending?.id == request.id else { return }
                    let effects = shell.receive(result, for: request.id, now: now)
                    switch result {
                    case .offline: break
                    case .refused: record.pending = nil
                    case .verdict(let verdict):
                        if var choice = record.pending, verdict.outcome != .wrong {
                            if case .next(let next) = verdict.outcome {
                                record.step = next.id
                                choice.after = next.text
                            } else { choice.after = verdict.reply }
                            record.said.append(choice)
                            record.isDone = shell.session.phase.isOver
                        }
                        record.pending = nil
                    }
                    QZStoryMemory.save(record, request.questionID)
                    apply(effects)
                }
            case .erase(let id): outbox.remove(scope: scope, questionID: shell.session.question.id, requestID: id)
            case .watchSettle: apply(shell.overdue())
            case .land: apply(shell.landed())
            case .finished(var result):
                result.path = QZStoryChoice.whole(result.path, written: record.said.map(\.text))
                finish(result)
            case .announce(let text): AccessibilityNotification.Announcement(text).post()
            default: break
            }
        }
    }
}
#endif

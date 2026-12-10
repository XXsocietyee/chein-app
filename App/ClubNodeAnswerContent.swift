import SwiftUI

/// Mini-program topic-story answer sheet: 题面 / 答案 / 提示 / 玩家答错时的反馈 and the club-only notice.
/// Values come from the already validated `.nodeAnswer` read; nothing is cached or sent.
/// pp3 (MP topic-story wxml:122-139): each part is a label over its own block (`ans__label` / `ans__block`), drawn as
/// titled grouped cards; the notice closes the sheet.
struct ClubNodeAnswerContent: View {
    let value: ClubGovernanceValue
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if let question = nonEmpty(value["question"]) {
                    CYGroupedSectionCard("club.gov.field.question") {
                        Text(verbatim: question).cyText(.body).foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    }
                }
                CYGroupedSectionCard("club.gov.field.answerReveal") {
                    if let answer = nonEmpty(value["answerReveal"]) {
                        Text(verbatim: answer).cyText(.body, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    } else { Text("club.story.answer.none").cyText(.body).foregroundStyle(CYDS.Tone.text2) }
                }.accessibilityIdentifier("club.story.answer.reveal")
                let hints = (value["hints"].array ?? []).compactMap { nonEmpty($0) }
                if !hints.isEmpty {
                    CYGroupedSectionCard("club.story.answer.hints") {
                        ForEach(Array(hints.enumerated()), id: \.offset) { index, hint in
                            Text(verbatim: "\(index + 1) · \(hint)").cyText(.body).foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }.accessibilityIdentifier("club.story.answer.hints")
                }
                if let feedback = nonEmpty(value["feedbackText"]) {
                    CYGroupedSectionCard("club.gov.field.feedbackText") {
                        Text(verbatim: feedback).cyText(.body).foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text("club.story.answer.notice").cyText(.meta).foregroundStyle(CYDS.Tone.text2)  // CLB-topic-story-09
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CYDS.Space.pageX)
            }
        }
    }
    private func nonEmpty(_ value: ClubGovernanceValue) -> String? {
        guard let text = value.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

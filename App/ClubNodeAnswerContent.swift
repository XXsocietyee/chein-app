import SwiftUI

/// Mini-program topic-story answer sheet: 题面 / 答案 / 提示 / 玩家答错时的反馈 and the club-only notice.
/// Values come from the already validated `.nodeAnswer` read; nothing is cached or sent.
/// pp3 (MP topic-story wxml:122-139): each part is a label over its own block (`ans__label` / `ans__block`), drawn as
/// titled grouped cards; the notice closes the sheet.
struct ClubNodeAnswerContent: View {
    let value: ClubGovernanceValue
    var body: some View {
        Section {
            // vf 12-11 (MP topic-story wxss:300-345 `.ans__*`): caption-500 text3 label, 12 rpx, then a raised block
            // (radius-md, 26 / 28 rpx padding, 24 rpx below); the answer is section-title 700 in the success colour; the
            // notice is a warning-soft plate (radius-sm, 20 / 24 rpx, caption text).
            VStack(alignment: .leading, spacing: 0) {
                if let question = nonEmpty(value["question"]) {
                    part("club.gov.field.question") {
                        Text(verbatim: question).cyText(.body).foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    }
                }
                part("club.gov.field.answerReveal") {
                    if let answer = nonEmpty(value["answerReveal"]) {
                        Text(verbatim: answer).cyText(.sectionTitle).foregroundStyle(CYDS.Tone.success)
                            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    } else { Text("club.vf.story.answerNone").cyText(.sectionTitle).foregroundStyle(CYDS.Tone.success) }
                }.accessibilityIdentifier("club.story.answer.reveal")
                let hints = (value["hints"].array ?? []).compactMap { nonEmpty($0) }
                if !hints.isEmpty {
                    part("club.story.answer.hints") {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            ForEach(Array(hints.enumerated()), id: \.offset) { index, hint in
                                Text(verbatim: "\(index + 1) · \(hint)").cyText(.body).foregroundStyle(CYDS.Tone.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }.accessibilityIdentifier("club.story.answer.hints")
                }
                if let feedback = nonEmpty(value["feedbackText"]) {
                    part("club.gov.field.feedbackText") {
                        Text(verbatim: feedback).cyText(.body).foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text("club.story.answer.notice").cyText(.caption).foregroundStyle(CYDS.Tone.text)  // CLB-topic-story-09
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, ClubMP.rpx(20))
                    .padding(.horizontal, CYDS.Space.x3)
                    .background(CYDS.Tone.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
                    .padding(.top, CYDS.Space.x2)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x3)
        }
    }
    private func part<Content: View>(_ label: LocalizedStringKey, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            Text(label).cyText(.caption, weight: .medium).foregroundStyle(CYDS.Tone.text3)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, ClubMP.rpx(26))
                .padding(.horizontal, ClubMP.rpx(28))
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        }
        .padding(.bottom, CYDS.Space.x3)
    }
    private func nonEmpty(_ value: ClubGovernanceValue) -> String? {
        guard let text = value.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

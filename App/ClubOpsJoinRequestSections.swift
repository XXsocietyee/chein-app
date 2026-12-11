import SwiftUI

/// Mini-program pages/club/join-requests + pages/club/notify copy. Display only; the existing
/// management/governance owners keep every read, confirmation, dispatch and uncertainty lock.
enum ClubOpsJoinNotifyCopy {
    static let table = "ClubOpsJoinNotify"
    static func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }
    static func people(_ count: Int) -> Text { Text("clubOpsJN.notify.people \(count)", tableName: "ClubOpsJoinNotify") }
}

/// `N 条待审`, or nothing when nothing is pending (MP CU-C-96).
struct ClubOpsJoinRequestsIntro: View {
    let count: Int
    var body: some View {
        Group {
            // MP join-requests/index.js:41-46 (CU-C-96): only 「N 条待审」; nothing when none are pending.
            if let pending = ClubOpsJoinRequestPresentation.introPendingCount(count) {
                Text("clubOpsJN.join.intro.pending \(pending)", tableName: "ClubOpsJoinNotify")
            }
        }
        // vf 12-11 (MP join-requests wxss:7 `.intro`): label 24 rpx, --cy-text-secondary (= text tertiary).
        .cyText(.meta).foregroundStyle(CYDS.Tone.text3)
        .accessibilityIdentifier("clubOpsJN.join.intro")
    }
}

/// Applicant name with the mini-program "城瘾玩家" fallback. The quoted, decoded join message is
/// `ClubOpsJoinRequestMessage`, under 申请于 (MP join-requests wxml:30-43: name, time, then the message).
struct ClubOpsJoinRequestRowText: View {
    let request: ClubManagementRequest
    var body: some View {
        if let name = ClubOpsJoinRequestPresentation.displayName(request.nickname) { Text(verbatim: name) }
        else { Text("clubOpsJN.join.playerFallback", tableName: "ClubOpsJoinNotify") }
    }
}

/// MP join-requests wxml:43 `request-message`: the quoted, decoded join message, once per card.
struct ClubOpsJoinRequestMessage: View {
    let request: ClubManagementRequest
    var body: some View {
        if let quote = ClubOpsJoinRequestPresentation.quotedMessage(request.joinMessage) {
            // vf 12-11 (MP join-requests wxss:22-26 `.request-message`): full-width body 28 rpx in the primary text
            // colour, leading-normal, no bubble behind it; the card gives it 16 rpx above.
            Text(verbatim: quote)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("clubOpsJN.join.message.\(request.id)")
        }
    }
}

/// vf 12-11 (MP join-requests wxss:29-34 `.request-btn`): the 拒绝 / 通过 row buttons. 88 rpx tall, 32 rpx side
/// padding, radius 24 rpx (`--cy-radius-md`), label 24 rpx. 拒绝 is the neutral outline (2 rpx `--cy-color-border-strong`,
/// `--cy-text-body`); 通过 is the solid `--cy-btn-solid-bg` / `-fg`. Disabled = `--cy-opacity-disabled` 0.4.
struct ClubOpsJoinRequestRowButtonLabel: View {
    let title: Text
    let solid: Bool
    let disabled: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        title
            .cyText(.meta)
            .foregroundStyle(solid ? CYDS.Tone.onAccent : CYDS.Tone.text2)
            .fixedSize()
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: ClubMP.rpx(88))
            .background {
                if solid { shape.fill(CYDS.Tone.accent) }
                else { shape.strokeBorder(Color.white.opacity(0.16), lineWidth: ClubMP.rpx(2)) }
            }
            .contentShape(shape)
            .opacity(disabled ? 0.4 : 1)
    }
}

/// Mini-program confirmation consequences for approve and reject (`club.joinRequest.reject`).
struct ClubOpsJoinReviewNotes: View {
    let action: ClubManagementAction
    var body: some View {
        if action == .approve {
            Text("clubOpsJN.join.approve.body", tableName: "ClubOpsJoinNotify")
        } else {
            Label { Text("clubOpsJN.join.reject.notice", tableName: "ClubOpsJoinNotify") } icon: { Image(systemName: "bell") }
            Label { Text("clubOpsJN.join.reject.reapply", tableName: "ClubOpsJoinNotify") } icon: { Image(systemName: "clock") }
        }
    }
}

/// Optional reject reason, at most 500 characters after trimming (backend limit). Blank sends no reason.
struct ClubOpsJoinRejectReasonField: View {
    @Binding var text: String
    var body: some View {
        Section {
            TextField(text: $text, axis: .vertical) { Text("clubOpsJN.join.reason.placeholder", tableName: "ClubOpsJoinNotify") }
                .lineLimit(3...6)
                .accessibilityIdentifier("clubOpsJN.join.reason")
            HStack {
                if !ClubOpsJoinReviewReason.isValid(text) {
                    Text("clubOpsJN.join.reason.tooLong", tableName: "ClubOpsJoinNotify").foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("clubOpsJN.join.reason.tooLong")
                }
                Spacer()
                Text(verbatim: "\(ClubOpsJoinReviewReason.count(text))/\(ClubOpsJoinReviewReason.maximumUTF16Count)")
                    .monospacedDigit().foregroundStyle(.secondary)
            }.cyText(.meta)
        } header: { Text("clubOpsJN.join.reason.title", tableName: "ClubOpsJoinNotify") }
    }
}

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
        .cyText(.meta).foregroundStyle(.secondary)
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
            Text(verbatim: quote)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x1)
                .background(CYDS.Tone.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .accessibilityIdentifier("clubOpsJN.join.message.\(request.id)")
        }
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

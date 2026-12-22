import CheinRoute
import SwiftUI

/// A normal render is not a new messaging issuance. Keep the exact factory
/// reader until the session object or its authorization-bound view key changes.
/// This does not extend its live permission or replace the reader's own fences.
@MainActor final class SessionMessagingHomeReaderOwner: ObservableObject {
    private weak var session: AppSession?
    private var issuance: String?
    private var retained: MessagingSessionReader?

    func reader(for session: AppSession) -> MessagingSessionReader {
        let current = session.messagingViewIdentity
        if self.session === session, issuance == current, let retained { return retained }
        self.session = session
        issuance = current
        let reader = session.messagingReader
        retained = reader
        return reader
    }
}

/// The full session messaging home, as opened from 我的→消息. Shared so other
/// source entry points (club tab 站内消息 icon) open the identical page.
@MainActor struct SessionMessagingHome: View {
    @ObservedObject var session: AppSession
    @StateObject private var readerOwner = SessionMessagingHomeReaderOwner()
    @StateObject private var inviteReminder = IMInviteReminderController()
    @State private var showsFriends = false
    @State private var showsReportResults = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        MessagingHomeView(reader: readerOwner.reader(for: session), mediaReader: session.socialMessageMediaReader,
            senderForConversation: { session.messageSender(for: $0) }, expanded: session.imExpandedNavigation,
            emptyFeedAction: openDiscoverFeed,
            // K12: 竞猜 inbox row and merchant chrome are merchant-center entries, hidden in Release.
            predictionEntry: PlayerLaunch.merchantCenterEnabled ? { AnyView(SessionMerchantPredictionEntry(session: session)) } : nil,
            merchantChrome: PlayerLaunch.merchantCenterEnabled && session.account?.role == "merchant")
            .id(session.messagingViewIdentity)
            .environment(\.imCoopInviteStrip, IMCoopInviteStripFactory.make(reader: session.cooperationReader))
            // Local preference plus the notification primer. No server write and no push topic.
            .environment(\.imInviteReminder, inviteReminder)
            .environment(\.imReportProgressDestination, { AnyView(SquareReportProgressView(session: session)) })
            // Friends and report results share one … menu so the trailing toolbar stays short.
            // Both stay reachable even when the conversation/history reader is unavailable.
            .toolbar {
                // QA-311: 好友 and 举报结果 are the account's own pages; a guest gets the 登录后查看消息 gate and no ⋯.
                if Self.showsMoreMenu(signedIn: session.account != nil) {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        // 1.0: the server has no friend routes; 好友 is not drawn (举报结果 keeps the menu non-empty).
                        if CheinUnservedFeature.friends.isShown {
                        Button { showsFriends = true } label: {
                            Label { Text("friend.title", tableName: "NativeFriend") } icon: { Image(systemName: "person.2") }
                        }
                        .accessibilityIdentifier("friend.entry")
                        }
                        Button { showsReportResults = true } label: {
                            Label { Text("d7.messagingHome.reportResults") } icon: { Image(systemName: "clock.arrow.circlepath") }
                        }
                        .accessibilityIdentifier("channel.reportRecovery.normalEntry")
                    } label: {
                        Label { Text("d7.messagingHome.more") } icon: { Image(systemName: "ellipsis.circle") }
                    }
                }
                }
            }
            .navigationDestination(isPresented: $showsFriends) { if CheinUnservedFeature.friends.isShown { NativeFriendSessionDestination(session: session) } }
            .navigationDestination(isPresented: $showsReportResults) { NativeChannelReportRecoveryEntry(session: session) }
            // A sign-out while 好友 / 举报结果 is open pops it with the menu.
            .onChange(of: session.account == nil) { _, signedOut in if signedOut { showsFriends = false; showsReportResults = false } }
    }

    /// QA-311: the ⋯ menu (好友, 举报结果) is for a signed-in account only.
    static func showsMoreMenu(signedIn: Bool) -> Bool { signedIn }
}

extension SessionMessagingHome {
    /// MP im/list onEmptyCta (index.js:345-349, 2026-10-29): 去发现找人 = `switchTab` to `pages/talent/list/index` on the
    /// 帖文 feed. Pop the inbox, then hand the same page link to the entry path (俱乐部 tab → 帖文 top tab).
    func openDiscoverFeed() {
        guard let link = MiniProgramPageLink(path: "pages/talent/list/index", query: ["tab": "feed"]) else { return }
        dismiss()
        session.receiveNativeIntent(.miniProgramPage(link))
    }
}

/// 站内消息 bell with the `unread-total` badge. Design hand-off r1 PL-11: the first trailing action on every tab root (was top-left, P-13).
/// Only for a signed-in account; the badge stays hidden unless its read is granted.
@MainActor struct SessionMessagingToolbarEntry: ViewModifier {
    @ObservedObject var session: AppSession
    func body(content: Content) -> some View {
        content.toolbar {
            // Design hand-off r1 PL-11: 消息 is the first trailing action, in the same place on all five tab roots.
            ToolbarItem(placement: .topBarTrailing) {
                if session.account != nil {
                    NavigationLink { SessionMessagingHome(session: session).cyPushedChrome() } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "bell")
                            IMUnreadEntryBadge(reader: session.imUnreadTotalReader)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text("im.entry.inbox"))
                    }
                    .accessibilityIdentifier("im.entry.toolbar")
                }
            }
        }
    }
}

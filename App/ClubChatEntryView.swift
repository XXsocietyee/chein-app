import SwiftUI
import CheinRoute
import CheinDesign

@MainActor private final class ClubChatViewModel: ObservableObject {
    @Published var phase: ClubChatPhase = .idle
    let owner: ClubChatCoordinator
    init(_ owner: ClubChatCoordinator) { self.owner = owner }
    func observe() { owner.onChange = { [weak self] in self?.phase = self?.owner.visiblePhase ?? .stale }; phase = owner.visiblePhase }
}
@MainActor struct SessionClubChatView: View {
    let clubID: Int
    @ObservedObject var session: AppSession
    var body: some View {
        Group {
            if let owner = session.clubChatCoordinator(clubID: clubID) {
                ClubChatEntryView(owner: owner, session: session)
            } else {
                ClubChatUnavailableView()
            }
        }
    }
}
@MainActor private struct ClubChatEntryView: View {
    @StateObject private var model: ClubChatViewModel
    @ObservedObject var session: AppSession
    /// One automatic resolve per appearance of the screen the member opened. A second `onAppear`
    /// must not dispatch another club-group create while the first is still idle.
    @State private var didBeginEnter = false
    /// `session.messagingReader` builds a new reader on every access. Passing it straight into the
    /// history made every re-render of this page (the push itself runs `suspend()` → `onChange`, and
    /// any AppSession publish) a new reader identity, so the history restarted its read and the
    /// composer stayed locked on 请先成功加载此会话 while the user typed and tapped Send (F-09).
    /// Keep one reader per issuance, exactly as the messaging home does.
    @StateObject private var readerOwner = SessionMessagingHomeReaderOwner()
    init(owner: ClubChatCoordinator, session: AppSession) { _model = StateObject(wrappedValue: ClubChatViewModel(owner)); self.session = session }
    var body: some View {
        phaseBody
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(showsHistory ? Color.clear : CYDS.Tone.bg)
            .modifier(ClubChatGateChrome(showsHistory: showsHistory))
            .privacySensitive()
            .onAppear {
                model.observe()
                beginEnterIfIdle()
            }
            .onDisappear { model.owner.suspend() }
            .cyDomainScreen(.player)
            // QA-168: the club group chat (and its gate states) hides the shell's tab dock;
            // QA-181: only while on screen, so popping the chat brings the dock back.
            .cheinHidesDockWhileVisible()
    }

    private var showsHistory: Bool {
        if case .ready = model.phase { return model.owner.isCurrent }
        return false
    }

    /// The club row already asked to open this chat. The live thread has no second 「进入群聊」 step:
    /// the first idle appearance resolves the same club group, then the history is the chat.
    private func beginEnterIfIdle() {
        guard !didBeginEnter else { return }
        guard model.phase == .idle, model.owner.canEnter else { return }
        didBeginEnter = true
        enter()
    }

    private func enter() {
        Task { await model.owner.enter() }
    }

    private func history(_ conversation: MessagingConversation) -> some View {
        MessagingHistoryView(conversationID: conversation.id, conversation: conversation, reader: readerOwner.reader(for: session),
            sender: session.messageSender(for: conversation.id), mediaReader: session.socialMessageMediaReader, expanded: session.imExpandedNavigation)
            .id(session.messagingViewIdentity)
    }

    @ViewBuilder private var phaseBody: some View {
        if !model.owner.service.isConfigured {
            CYEmptyState("club.chat.disabled", messageIdentifier: "club.chat.disabled")
        } else {
            switch model.phase {
            case .entering:
                chatLoading
            case .idle:
                if model.owner.canEnter {
                    chatLoading
                } else {
                    CYEmptyState("club.chat.disabled", messageIdentifier: "club.chat.disabled")
                }
            case .unknown:
                CYEmptyState(
                    "club.chat.unknown",
                    messageIdentifier: "club.chat.unknown",
                    actionTitle: "club.chat.retry",
                    actionIdentifier: "club.chat.enter",
                    action: { enter() }
                )
            case .rejected:
                if model.owner.canEnter {
                    CYEmptyState(
                        "club.chat.rejected",
                        actionTitle: "club.chat.retry",
                        actionIdentifier: "club.chat.enter",
                        actionStyle: .secondary,
                        action: { enter() }
                    )
                } else {
                    CYEmptyState("club.chat.rejected")
                }
            case .stale:
                CYEmptyState("poll.stale")
            case .ready(let conversation):
                history(conversation)
            }
        }
    }

    private var chatLoading: some View {
        CYSkeleton(variant: .conversation, label: "club.chat.loading")
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

}

/// The gate keeps 俱乐部群聊 as its title. Once the group resolves, the history is the screen
/// and keeps the live thread title (empty nav, name in the hero).
private struct ClubChatGateChrome: ViewModifier {
    let showsHistory: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if showsHistory {
            content
        } else {
            content
                .socialLiquidCanvas()
                .navigationTitle(Text("club.chat.title"))
                .navigationBarTitleDisplayMode(.inline)
                .accessibilityIdentifier("club.chat.screen")
        }
    }
}

/// One title, no enter action: chat is not available for this session.
@MainActor private struct ClubChatUnavailableView: View {
    var body: some View {
        CYEmptyState("club.chat.title", detail: "club.chat.disabled", messageIdentifier: "club.chat.disabled")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CYDS.Tone.bg)
            .navigationTitle(Text("club.chat.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyDomainScreen(.player)
    }
}

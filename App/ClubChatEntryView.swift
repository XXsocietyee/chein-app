import SwiftUI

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
    @State private var conversation: MessagingConversation?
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
            .background(CYDS.Tone.bg)
            .navigationTitle(Text("club.chat.title"))
            .navigationBarTitleDisplayMode(.inline)
            .privacySensitive()
            .accessibilityIdentifier("club.chat.screen")
            .onAppear {
                model.observe()
                beginEnterIfIdle()
            }
            .onDisappear { model.owner.suspend() }
            .onChange(of: model.owner.isCurrent) { _, current in if !current { conversation = nil } }
            .navigationDestination(isPresented: Binding(get: { conversation != nil && model.owner.isCurrent }, set: { if !$0 { conversation = nil } })) {
                if let conversation, model.owner.isCurrent {
                    MessagingHistoryView(conversationID: conversation.id, conversation: conversation, reader: readerOwner.reader(for: session),
                        sender: session.messageSender(for: conversation.id), mediaReader: session.socialMessageMediaReader, expanded: session.imExpandedNavigation).id(session.messagingViewIdentity)
                }
            }
            .cyDomainScreen(.player)
    }

    /// The club row already asked to open this chat. The live thread has no second 「进入群聊」 step:
    /// the first idle appearance resolves the same club group, then the history is the chat.
    private func beginEnterIfIdle() {
        guard !didBeginEnter else { return }
        guard model.phase == .idle, model.owner.canEnter, conversation == nil else { return }
        didBeginEnter = true
        enter()
    }

    private func enter() {
        Task { await model.owner.enter(); if case .ready(let row) = model.owner.visiblePhase { conversation = row } }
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
                    enterControl(title: "club.chat.enter", enabled: false)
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
                        actionTitle: "club.chat.enter",
                        actionIdentifier: "club.chat.enter",
                        actionStyle: .primary,
                        action: { enter() }
                    )
                } else {
                    CYEmptyState("club.chat.rejected")
                }
            case .stale:
                CYEmptyState("poll.stale")
            case .ready:
                enterControl(title: "club.chat.enter", enabled: model.owner.canEnter)
            }
        }
    }

    private var chatLoading: some View {
        CYSkeleton(variant: .conversation, label: "club.chat.loading")
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func enterControl(title: LocalizedStringKey, enabled: Bool) -> some View {
        Button(title) { enter() }
            .buttonStyle(.cy(.primary, fullWidth: false))
            .disabled(!enabled)
            .accessibilityIdentifier("club.chat.enter")
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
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

import SwiftUI

func supportTicketReadText(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: "SupportTicketRead") }
/// mp-mine r3 continue 122: the closed server codes (`SupportTicketReadContracts` sets) read as words in both
/// languages instead of OPEN / PENDING_AGENT / MEMBER; an unknown code still shows as sent.
private let supportTicketReadEnumKeys: Set<String> = [
    "state.OPEN", "state.PENDING_MEMBER", "state.PENDING_AGENT", "state.RESOLVED", "state.CLOSED", "state.REOPENED",
    "sender.MEMBER", "sender.AGENT", "sender.SYSTEM", "sender.BOT",
    "actor.MEMBER", "actor.SUPPORT", "actor.SYSTEM",
    "event.CREATED", "event.REPLY", "event.CLOSE", "event.REOPEN", "event.RATE", "event.REPLY_REJECTED",
    "event.CLOSE_REJECTED", "event.REOPEN_REJECTED", "event.RATE_REJECTED", "event.ASSIGN", "event.RESOLVE",
    "event.CLOSED", "event.SLA_BREACHED", "event.ESCALATED",
    "result.APPLIED", "result.REJECTED", "result.NOT_CAPTURED", "result.UNAVAILABLE"
]
func supportTicketReadEnum(_ group: String, _ raw: String) -> Text {
    let key = group + "." + raw
    if supportTicketReadEnumKeys.contains(key) { return supportTicketReadText(key) }
    return Text(verbatim: raw)
}
/// r463's list and selected details remain in the same screen. No create, message composer or attachment action.
@MainActor struct SupportTicketReadView: View {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var scene
    @State private var identity: AppSession.SupportTicketReadIdentity?
    @State private var flow: SupportTicketReadCoordinator?
    @State private var owner: SupportTicketReadVisit?
    @State private var visible = false
    @State private var resumeNumber: String?
    @State private var task: Task<Void, Never>?
    var body: some View {
        let rendered = readIntent()
        Form {
            Section { supportTicketReadText("boundary").cyText(.bodyCompact) }
            if let flow, flow.isCurrent {
                if let ticket = flow.ticket {
                    Section {
                        Text(verbatim: ticket.subject).textSelection(.enabled)
                        Text(verbatim: ticket.ticket_no).cyText(.meta).textSelection(.enabled)
                        LabeledContent { supportTicketReadEnum("state", ticket.status) } label: { supportTicketReadText("status") }
                        field("category", ticket.category)
                        field("timezone", ticket.timezone); field("created", ticket.create_time)
                        field("sla", ticket.sla_state); field("firstDue", ticket.sla_first_due_at); field("resolveDue", ticket.sla_resolve_due_at)
                        if let reference = ticket.related_reference {
                            supportTicketReadText("reference").cyText(.meta)
                            Text(verbatim: reference.domain_type + " #" + reference.resource_id).cyText(.meta).textSelection(.enabled)
                        }
                    }
                    Section {
                        ForEach(flow.messages) { message in
                            VStack(alignment: .leading, spacing: 6) {
                                supportTicketReadEnum("sender", message.sender_type).cyText(.meta)
                                Text(verbatim: message.content).textSelection(.enabled)
                                Text(verbatim: message.create_time).cyText(.meta)
                                if !message.attachments.isEmpty { supportTicketReadText("attachmentsUnavailable").cyText(.meta) }
                            }
                        }
                        if flow.loaded && flow.messages.isEmpty { ContentUnavailableView { Label { supportTicketReadText("messagesEmpty") } icon: { Image(systemName: "bubble.left.and.bubble.right") } } }
                        if flow.hasMoreMessages { CYPillButton("messagesMore", style: .secondary, tableName: "SupportTicketRead") { run(rendered) { await $0.reloadDetail($1, next: true) } }.disabled(flow.busy) }
                        CYPillButton("reloadDetail", style: .secondary, tableName: "SupportTicketRead") { run(rendered) { await $0.reloadDetail($1) } }.disabled(flow.busy)
                    } header: { supportTicketReadText("messages") }
                    Section {
                        supportTicketReadText("timelineBoundary").cyText(.meta)
                        ForEach(flow.events) { event in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 4) {
                                    supportTicketReadEnum("event", event.event_type)
                                    Text(verbatim: "·").accessibilityHidden(true)
                                    supportTicketReadEnum("actor", event.actor_type)
                                }
                                supportTicketReadEnum("result", event.result_state).cyText(.meta)
                                if let status = event.historical_status { supportTicketReadEnum("state", status).cyText(.meta) }
                                if let reason = event.reason { Text(verbatim: reason).cyText(.meta) }
                                if let sla = event.historical_sla_state { Text(verbatim: sla).cyText(.meta) }
                                Text(verbatim: event.created_at).cyText(.meta)
                            }
                        }
                        if flow.timelineLoaded && flow.events.isEmpty { supportTicketReadText("eventsEmpty") }
                        CYPillButton("loadTimeline", style: .secondary, tableName: "SupportTicketRead") { run(rendered) { await $0.loadTimeline($1) } }.disabled(flow.busy || !flow.reader.allows(.timeline))
                        if flow.hasMoreEvents { CYPillButton("eventsMore", style: .secondary, tableName: "SupportTicketRead") { run(rendered) { await $0.loadTimeline($1, next: true) } }.disabled(flow.busy) }
                    } header: { supportTicketReadText("timeline") }
                } else {
                    Section {
                        ForEach(flow.tickets) { row in
                            Button { run(rendered) { await $0.open(row, intent: $1) } } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(verbatim: row.subject)
                                    HStack(spacing: 4) {
                                        Text(verbatim: row.ticket_no)
                                        Text(verbatim: "·").accessibilityHidden(true)
                                        supportTicketReadEnum("state", row.status)
                                    }.cyText(.meta)
                                }
                            }.disabled(flow.busy || !flow.reader.allows(.detail))
                            .accessibilityIdentifier("support.read.row." + row.ticket_no)
                        }
                        if flow.loaded && flow.tickets.isEmpty {
                            ContentUnavailableView {
                                Label { supportTicketReadText("empty") } icon: { Image(systemName: "tray") }
                            } actions: {
                                CYPillButton("reloadList", style: .secondary, tableName: "SupportTicketRead") { resumeNumber = nil; run(rendered) { await $0.loadHistory($1) } }.disabled(flow.busy || !flow.reader.allows(.history))
                            }
                        }
                        if flow.hasMoreTickets { CYPillButton("listMore", style: .secondary, tableName: "SupportTicketRead") { run(rendered) { await $0.loadHistory($1, next: true) } }.disabled(flow.busy) }
                    } header: { supportTicketReadText("list") }
                }
                if flow.busy { CYLoadingStateView(rows: 1).listRowBackground(Color.clear) }
                if let failure = flow.failure { supportTicketReadText("error.\(failure)").accessibilityIdentifier("support.read.error") }
                if flow.ticket != nil || !(flow.loaded && flow.tickets.isEmpty) {
                    CYPillButton("reloadList", style: .secondary, tableName: "SupportTicketRead") { resumeNumber = nil; run(rendered) { await $0.loadHistory($1) } }.disabled(flow.busy || !flow.reader.allows(.history))
                }
            } else if !session.isSignedIn {
                CYSignInRequiredState(identifier: "support.read.signIn").listRowBackground(Color.clear)
            } else { supportTicketReadText("error.disabled") }
        }
        .navigationTitle(supportTicketReadText("title")).navigationBarTitleDisplayMode(.inline)
        .cyGroupedSurface().privacySensitive().accessibilityIdentifier("support.read.screen")
        .onAppear { visible = true; if identity == nil { identity = session.supportTicketReadIdentity }; start() }
        .onDisappear { visible = false; retire(preserveSelection: true) }
        .onChange(of: scene) { _, phase in retire(preserveSelection: true); if phase == .active { start() } }
        .onChange(of: session.supportTicketReadIdentity) { _, _ in retire(preserveSelection: false) }
    }
    @ViewBuilder private func field(_ key: String, _ value: String?) -> some View {
        if let value { LabeledContent { Text(verbatim: value).textSelection(.enabled) } label: { supportTicketReadText(key) } }
    }
    private func readIntent() -> (SupportTicketReadCoordinator, SupportTicketReadIntent)? {
        guard visible, scene == .active, identity == session.supportTicketReadIdentity,
              let flow, let owner, let intent = flow.capture(owner) else { return nil }; return (flow, intent)
    }
    private func start() {
        guard visible, scene == .active, identity == session.supportTicketReadIdentity else { return }
        retire(preserveSelection: true)
        guard let reader = session.makeSupportTicketReadReader() else { return }
        let value = reader.makeCoordinator(); flow = value; owner = value.begin()
        if let number = resumeNumber { run(readIntent()) { await $0.resumeDetail(number: number, intent: $1) } }
        else { run(readIntent()) { await $0.loadHistory($1) } }
    }
    private func run(_ captured: (SupportTicketReadCoordinator, SupportTicketReadIntent)?, action: @escaping @MainActor (SupportTicketReadCoordinator, SupportTicketReadIntent) async -> Void) {
        guard let (original, intent) = captured, original.accepts(intent) else { return }
        task?.cancel(); task = Task { guard original.accepts(intent) else { return }; await action(original, intent) }
    }
    private func retire(preserveSelection: Bool) {
        if preserveSelection, identity == session.supportTicketReadIdentity { resumeNumber = flow?.ticket?.ticket_no ?? resumeNumber }
        else { resumeNumber = nil }
        task?.cancel(); task = nil; if let owner { flow?.end(owner) }; flow = nil; owner = nil
    }
}

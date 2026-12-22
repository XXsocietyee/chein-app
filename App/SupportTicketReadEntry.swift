import CheinRoute
import Foundation
import L15Account
import SwiftUI

/// Original ordinary Mine destination, without registration/merchant/club creation context.
@MainActor struct SupportTicketReadEntry: View {
    @ObservedObject var session: AppSession
    var body: some View {
        Section {
            NavigationLink { SupportTicketReadView(session: session) } label: {
                Label { supportTicketReadText("title") } icon: { Image(systemName: "questionmark.bubble") }
            }.accessibilityIdentifier("account.supportTickets")
        }
    }
}

// MARK: st-support (ui-1 1222) · 客服记录 live data for CheinUI `support-requests` (L15Account `SupportRequestsData`)

/// Maps Core `SupportTicketReadReader` (r463 read lease, owner-checked, 8 MB cap, POST `api/support/tickets/list` and
/// `api/support/tickets/detail`) into the lane's types. Read-only: no reply, no close, no attachment bytes.
/// No reader (no lease selected, not China, signed out) or a denial / 409 `CS_CAPABILITY_NOT_ENABLED` → `.off`, so the
/// page and its settings entry stay hidden instead of showing an error. Nothing is logged.
@MainActor final class SupportRequestsLive: SupportRequestsData {
    private let session: AppSession
    private var reader: (identity: AppSession.SupportTicketReadIdentity, value: SupportTicketReadReader)?

    init(session: AppSession) { self.session = session }

    var isSignedIn: Bool { session.isSignedIn }

    private func currentReader() -> SupportTicketReadReader? {
        let identity = session.supportTicketReadIdentity
        if let reader, reader.identity == identity, reader.value.isCurrent { return reader.value }
        reader?.value.retire()
        reader = nil
        guard let value = session.makeSupportTicketReadReader() else { return nil }
        reader = (identity, value)
        return value
    }

    func supportRequests(cursor: Int64) async -> SupportRequestsRead<SupportRequestPage> {
        guard session.isSignedIn else { return .signedOut }
        guard let reader = currentReader(), reader.allows(.history) else { return .off }
        do {
            let page = try await reader.history(before: max(0, cursor))
            let rows = page.list.compactMap(Self.summary)
            return .loaded(SupportRequestPage(items: rows, next: page.has_more ? page.next_cursor : nil))
        } catch {
            return SupportRequestsRules.listRead(Self.failure(error))
        }
    }

    func supportRequest(number: String) async -> SupportRequestsRead<SupportRequestDetail> {
        guard session.isSignedIn else { return .signedOut }
        guard SupportTicketReadRoute.validNumber(number), let reader = currentReader(), reader.allows(.detail) else { return .off }
        do {
            let detail = try await reader.detail(number: number)
            guard let summary = Self.summary(detail.ticket) else { return .failed }
            // The member's own words only; staff, bot and system messages are not shown (no staff answers on #438).
            let texts = detail.messages.filter { $0.sender_type == "MEMBER" }.map(\.content)
            var steps: [SupportRequestStep] = []
            if reader.allows(.timeline), let timeline = try? await reader.timeline(number: number) {
                // Events come newest first; the page lists them oldest first.
                steps = timeline.events.reversed().compactMap { event in
                    SupportRequestStepKind.from(actor: event.actor_type, event: event.event_type, result: event.result_state).map {
                        SupportRequestStep(id: String(event.id), kind: $0,
                                           at: SupportRequestsRules.date(event.created_at, zone: detail.ticket.timezone))
                    }
                }
            }
            return .loaded(SupportRequestDetail(summary: summary, texts: texts, steps: steps))
        } catch {
            // Review 12-22: a 404 here means this one request is gone (没有找到这条记录), not that the feature is off.
            return SupportRequestsRules.detailRead(Self.failure(error))
        }
    }

    private static func summary(_ ticket: SupportTicketReadTicket) -> SupportRequestSummary? {
        guard let status = SupportRequestStatus(rawValue: ticket.status) else { return nil }
        return SupportRequestSummary(number: ticket.ticket_no, subject: ticket.subject, status: status, category: ticket.category,
                                     createdAt: SupportRequestsRules.date(ticket.create_time, zone: ticket.timezone))
    }

    /// `.disabled` is a plain 404 (or a lease that no longer allows the read); `.denied` is 401 / 403 / 409.
    private static func failure(_ error: Error) -> SupportRequestsFailure {
        switch error as? SupportTicketReadFailure {
        case .disabled?: return .notOffered
        case .denied?: return .denied
        default: return .other
        }
    }
}

@MainActor enum SupportRequestsLiveRegistration {
    static func register(_ session: AppSession) {
        let support = SupportRequestsLive(session: session)
        CheinData.register(SupportRequestsData.self, support)
        CheinData.register(L15SettingsEntriesData.self, SettingsEntriesLive(support: support))
    }
}

/// The two optional rows of 设置. 客服记录 shows once the server answers the list; a denial, a closed switch or a
/// failed read keeps it hidden. 登录的设备 (st-devices) shows with its count once the device list loads with this
/// phone in it; signed out, denied, switched off, rate limited or a failed read hide it.
@MainActor final class SettingsEntriesLive: L15SettingsEntriesData {
    private let support: SupportRequestsLive

    init(support: SupportRequestsLive) { self.support = support }

    func settingsSignedInDevices() async -> L15SettingsEntryOffer {
        // Resolved by its lane protocol so this file does not depend on the st-devices provider's file.
        guard let devices = CheinData.resolve(SignedInDevicesData.self), devices.isSignedIn,
              case .loaded(let list) = await devices.devicesList(), SignedInDevicesModel.isUsable(list) else { return .hidden }
        return .offered(count: SignedInDevicesModel.rowCount(list))
    }

    func settingsSupportRequests() async -> L15SettingsEntryOffer {
        guard case .loaded = await support.supportRequests(cursor: 0) else { return .hidden }
        return .offered(count: nil)
    }
}

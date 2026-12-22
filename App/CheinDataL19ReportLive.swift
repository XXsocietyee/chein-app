import Foundation
import CheinRoute
import L19Games
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// G6 (docs/games/GAME-HOST-1222.md): sends a game problem report to `POST /api/support/ticket` (chengyin master
/// `ApiSupportController.submitTicket`: plain form fields `type`, `contact`, `orderId`, `content`; `SecurityConfig`
/// permits guests). The signed-in player's own token goes along when there is one, so the server can link the ticket.
/// One call per tap, never retried here (`ReadRetryHTTPTransport` only repeats reads). `.sent` only with a ticket
/// number from the server. Nothing is logged.
@MainActor final class L19GameReportLive: L19GameReportSending {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l19SendReport(_ ticket: L19GameReportTicket) async -> L19GameReportOutcome {
        guard let session, let api = session.regionalConfiguration?.apiConfiguration else { return .failed }
        let token: String? = session.token.flatMap { (value: String) -> String? in AuthRequestBuilder.isValidToken(value) ? value : nil }
        let request = ReviewedSupportTicketRoute.request(baseURL: api.baseURL, ticket: ticket, token: token)
        guard ReviewedSupportTicketRoute.accepts(request, baseURL: api.baseURL) else { return .failed }
        do {
            let (data, status) = try await session.runtimeHTTPTransport.send(request)
            guard (200..<300).contains(status), let number = L19GameReport.ticketNo(from: data) else { return .failed }
            return .sent(ticketNo: number)
        } catch {
            return .failed
        }
    }
}

/// The one request shape the composition transport admits for `api/support/ticket` (`CompositionHTTPTransport`).
enum ReviewedSupportTicketRoute {
    static let path = "api/support/ticket"
    static let contentType = "application/x-www-form-urlencoded; charset=utf-8"
    static let bodyLimit = 16_384

    static func request(baseURL: URL, ticket: L19GameReportTicket, token: String?) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        request.httpBody = Data(ticket.formBody.utf8)
        return request
    }

    /// POST to exactly `<base>/api/support/ticket`, no query, the four fields and nothing else, `type` consult, no
    /// order number, contact 1–120 and content 1–2000 characters (the server's limits). Whether the Authorization header
    /// is the viewer's own token is checked by the transport for every request.
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard request.httpMethod == "POST", request.httpBodyStream == nil,
              let url = request.url, url.query == nil, url.fragment == nil,
              url.absoluteString == baseURL.appendingPathComponent(path).absoluteString,
              request.value(forHTTPHeaderField: "Content-Type") == contentType,
              let body = request.httpBody, !body.isEmpty, body.count <= bodyLimit,
              let text = String(data: body, encoding: .utf8),
              let fields = L19GameReport.formFields(text),
              Set(fields.keys) == ["type", "contact", "orderId", "content"],
              fields["type"] == L19GameReport.type, fields["orderId"] == "",
              let contact = fields["contact"], (1...L19GameReport.contactLimit).contains(contact.utf16.count),
              let content = fields["content"], (1...L19GameReport.contentLimit).contains(content.utf16.count) else { return false }
        // Canonical: the same fields encode to the same body, so nothing rides along unseen.
        let canonical = L19GameReportTicket(type: L19GameReport.type, contact: contact, orderId: "", content: content)
        return canonical.formBody == text
    }
}

@MainActor enum L19GameReportLiveRegistration {
    /// Keep false until BOTH are true (12-22): backend PR #438 (support tickets) is on master, and the privacy text about
    /// problem reports is agreed by the lawyer and live. While it is false no live sender is registered, so 报告游戏问题
    /// is hidden in 关于 and on recover-web.
    static let backendReady = false

    static func register(_ session: AppSession) {
        #if DEBUG
        // DEBUG `--fixture-world`: reports go to the on-device sample sender, never to a server.
        if L19FixtureWorld.launchRequested {
            CheinData.register((any L19GameReportSending).self, L19GameReportSample())
            return
        }
        #endif
        guard backendReady else { return }
        CheinData.register((any L19GameReportSending).self, L19GameReportLive(session: session))
    }
}

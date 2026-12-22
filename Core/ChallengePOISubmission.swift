import Foundation

// MARK: - POI challenge submit (injected writer, gated by default)
// Request shape matches pages/play/poi-challenge/index.js `_submit`:
// POST /api/city/nodes/{id}/complete  { lat, lng, answer, photoUrl, code }.
// Success needs `data.needRedeem` (Bool) in the response, exactly like the mini.
// A `REJECTIONS` message settles a wrong answer. Anything else is unconfirmed and can be sent again.
// The default writer sends nothing.

public struct ChallengePOICompleteRequest: Equatable {
    public let path: String
    public let body: [String: PlayWireValue]

    public init(path: String, body: [String: PlayWireValue]) {
        self.path = path
        self.body = body
    }
}

public enum ChallengePOIWriteOutcome: Equatable {
    /// Server answered code 200; `data` is the response data object.
    case success(data: PlayWireValue)
    /// Server rejected before writing (one of the mini's REJECTIONS messages).
    case rejected(message: String)
    /// Network error or ambiguous server answer.
    case unconfirmed(message: String)

    /// r17 L23 / c7-P2-1: same wording as the mini program's play-unknown-copy (结果确认中，先别重复提交).
    public static var transportUnknownMessage: String {
        W8Text.t("网络不稳，提交结果确认中，先别重复提交", "Connection is unstable. Confirming the result; do not submit again yet.")
    }
    /// No write route or grant in this build.
    case unavailable
}

@MainActor public protocol ChallengePOIWriting {
    func complete(_ request: ChallengePOICompleteRequest) async -> ChallengePOIWriteOutcome
}

public struct GatedChallengePOIWriter: ChallengePOIWriting {
    public init() {}
    public func complete(_ request: ChallengePOICompleteRequest) async -> ChallengePOIWriteOutcome { .unavailable }
}

/// Live HTTP writer for `POST /api/city/nodes/{id}/complete`, ported from `pages/play/poi-challenge/index.js`.
public struct ChallengePOIHTTPWriter: ChallengePOIWriting {
    private let configuration: @Sendable () async -> APIConfiguration?
    private let transport: any HTTPTransport
    private let tokenProvider: @Sendable () async -> String?
    private let isRouteOpen: @Sendable () async -> Bool

    public init(
        configuration: @escaping @Sendable () async -> APIConfiguration?,
        transport: any HTTPTransport,
        tokenProvider: @escaping @Sendable () async -> String?,
        isRouteOpen: @escaping @Sendable () async -> Bool = { true }
    ) {
        self.configuration = configuration
        self.transport = transport
        self.tokenProvider = tokenProvider
        self.isRouteOpen = isRouteOpen
    }

    public func complete(_ request: ChallengePOICompleteRequest) async -> ChallengePOIWriteOutcome {
        guard await isRouteOpen(), let config = await configuration(), let rawToken = await tokenProvider() else {
            return .unavailable
        }
        let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return .unavailable }

        let relativePath = request.path.hasPrefix("/") ? String(request.path.dropFirst()) : request.path
        var fields: [String: String] = [
            "answer": request.body["answer"]?.text ?? "",
            "photoUrl": request.body["photoUrl"]?.text ?? "",
            "code": request.body["code"]?.text ?? "",
        ]
        if let lat = request.body["lat"] {
            if let value = lat.double { fields["lat"] = String(value) }
            else if let text = lat.text { fields["lat"] = text }
        }
        if let lng = request.body["lng"] {
            if let value = lng.double { fields["lng"] = String(value) }
            else if let text = lng.text { fields["lng"] = text }
        }

        let urlRequest: URLRequest
        do {
            urlRequest = try AuthRequestBuilder.makeFormRequest(
                url: config.baseURL.appendingPathComponent(relativePath),
                fields: fields,
                token: token
            )
        } catch {
            return .unavailable
        }

        do {
            let (data, httpStatus) = try await transport.send(urlRequest)
            return Self.classifyHTTPResult(statusCode: httpStatus, data: data)
        } catch {
            // r17 L23 / c7-P2-1: the request may have reached the server. Do not say "retry" next to "do not resubmit".
            return .unconfirmed(message: ChallengePOIWriteOutcome.transportUnknownMessage)
        }
    }

    /// Live `sendRequest` split: HTTP 200 is `success`; any other status is `successStatusAbnormal`; a thrown
    /// transport error is `fail` (handled by `complete`). A receipt is code 200 and a boolean `needRedeem`.
    /// A real rejection is a `REJECTIONS` message. Other success-callback bodies use the fixed unconfirmed sentence.
    public static func classifyHTTPResult(statusCode httpStatus: Int, data: Data) -> ChallengePOIWriteOutcome {
        let root = (try? JSONDecoder().decode(PlayWireValue.self, from: data)) ?? .null
        let code = root["code"].tolerantInteger
        let rawMsg = root["msg"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanMsg = (rawMsg?.isEmpty == false) ? rawMsg : nil
        let payload = root["data"]
        let rejection = cleanMsg.flatMap { ChallengePOIRules.rejectionMessages.contains($0) ? $0 : nil }
        if httpStatus != 200 {
            if let rejection { return .rejected(message: rejection) }
            return .unconfirmed(message: cleanMsg ?? ChallengePOIRules.unconfirmedNotice)
        }
        if code == 200, payload["needRedeem"].bool != nil {
            return .success(data: payload)
        }
        if let rejection { return .rejected(message: rejection) }
        return .unconfirmed(message: ChallengePOIRules.unconfirmedNotice)
    }
}

public enum ChallengePOISubmitState: Equatable {
    case idle
    case submitting
    case done
    case invalid(String)
    case rejected(String)
    case unconfirmed(String)
    case unavailable
}

public enum ChallengePOIRequestBuilder {
    /// Maps the validated coordinator payload onto the mini-program body.
    public static func request(nodeId: Int, payload: [String: PlayWireValue]) -> ChallengePOICompleteRequest {
        var body: [String: PlayWireValue] = [
            "answer": payload["answer"] ?? .string(""),
            "photoUrl": payload["photoUrl"] ?? .string(""),
            "code": .string(""),
        ]
        if let lat = payload["latitude"] { body["lat"] = lat }
        if let lng = payload["longitude"] { body["lng"] = lng }
        return ChallengePOICompleteRequest(path: "/api/city/nodes/\(nodeId)/complete", body: body)
    }
}

@available(macOS 14.0, *)
@MainActor public final class ChallengePOISubmitModel: ObservableObject {
    @Published public private(set) var state: ChallengePOISubmitState = .idle
    private let writer: ChallengePOIWriting

    public init(writer: ChallengePOIWriting) { self.writer = writer }

    public func submit(coordinator: ChallengePOICoordinator, userLat: Double?, userLon: Double?) async {
        guard state != .submitting, !coordinator.submitting else { return }
        let payload: [String: PlayWireValue]
        do { payload = try coordinator.buildCompletionPayload(userLat: userLat, userLon: userLon) }
        catch {
            state = .invalid(error.localizedDescription)
            return
        }
        state = .submitting
        let request = ChallengePOIRequestBuilder.request(nodeId: coordinator.nodeId, payload: payload)
        let interval = JourneySignposts.begin(.submitAction)
        let outcome = await writer.complete(request)
        interval.end()
        switch outcome {
        case .success(let data):
            guard data["needRedeem"].bool != nil else {
                let notice = ChallengePOIRules.unconfirmedNotice
                coordinator.applyCompletionResult(code: 500, data: data, message: notice)
                state = .unconfirmed(notice)
                return
            }
            coordinator.applyCompletionResult(code: 200, data: data, message: nil)
            state = .done
        case .rejected(let message):
            coordinator.applyCompletionResult(code: 1001, data: .null, message: message)
            // MP onPick: the answer passed but the photo was refused → 请重新拍摄照片, back to the photo step.
            if ChallengePOICoordinator.photoRejections.contains(message) {
                coordinator.retakePhoto()
                state = .rejected(coordinator.errorMessage)
            } else {
                state = .rejected(message)
            }
        case .unconfirmed(let message):
            coordinator.applyCompletionResult(code: 500, data: .null, message: message)
            state = .unconfirmed(message)
        case .unavailable:
            state = .unavailable
        }
    }
}

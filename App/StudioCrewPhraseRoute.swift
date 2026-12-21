#if DEBUG
import Foundation

struct StudioCrewPhrase: Decodable, Identifiable, Equatable {
    enum Status: String, Decodable {
        case builtin = "BUILTIN", pending = "PENDING", approved = "APPROVED", rejected = "REJECTED"
    }
    let id: String
    let text: String
    let status: Status

    static let builtins: Set<String> = ["compare-clues", "check-order", "need-hint", "wait-for-me", "my-turn", "ready-next"]

    static func normalized(_ value: String) -> String? {
        guard value.utf16.count <= 160, value.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
        else { return nil }
        let clean = value.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespaces)
        guard (1...40).contains(clean.unicodeScalars.count),
              clean.range(of: #"\A[\p{script=Han}a-zA-Z0-9 ，。！？、；：,.!?;:‘’“”《》（）()…-]+\z"#, options: .regularExpression) != nil,
              clean.rangeOfCharacter(from: .letters) != nil else { return nil }
        let compact = clean.filter { $0 != " " && $0 != "-" }
        guard compact.range(of: #"(?i)[a-z0-9]+\.[a-z]{2,}|[0-9]{7}|微信号|手机号|身份证|银行卡|私信|加微信"#,
                            options: .regularExpression) == nil else { return nil }
        return clean
    }

    static func customID(_ value: String) -> Bool {
        UUID(uuidString: value)?.uuidString.lowercased() == value
    }

    var valid: Bool {
        guard let canonical = Self.normalized(text), text.utf8.elementsEqual(canonical.utf8) else { return false }
        return status == .builtin ? Self.builtins.contains(id) : Self.customID(id)
    }

    var sendable: Bool { valid && (status == .approved || status == .builtin) }

    struct Catalog: Decodable {
        let items: [StudioCrewPhrase]

        var valid: Bool {
            items.count <= 24 && Set(items.map(\.id)).count == items.count &&
                items.filter { $0.status == .rejected }.count <= 6 &&
                items.filter { $0.status == .pending || $0.status == .approved }.count <= 12 &&
                Set(items.filter { $0.status == .builtin }.map(\.id)) == StudioCrewPhrase.builtins &&
                items.allSatisfy(\.valid)
        }

        func confirms(_ phrase: StudioCrewPhrase) -> Bool {
            valid && phrase.sendable && items.contains(phrase)
        }
    }

    struct Receipt: Decodable {
        let messageId: Int

        /// An acknowledgement is not proof that the ordinary IM timeline can show this message.
        func appears(in page: MessagingPage, conversation: Int, viewer: Int, phrase: StudioCrewPhrase) -> Bool {
            guard messageId > 0, conversation > 0, viewer > 0, phrase.sendable,
                  page.blocked != true, page.blockedByMe != true else { return false }
            let matches = page.messages.filter { $0.id == messageId }
            guard matches.count == 1, let row = matches.first else { return false }
            return row.conversationID == conversation && row.senderID == viewer && row.isPayloadVisible &&
                row.type == 1 && row.content?.utf8.elementsEqual(phrase.text.utf8) == true
        }
    }
}

enum StudioCrewPhraseRoute {
    case list
    case suggest(Suggestion)
    case send(Delivery)

    struct Suggestion: Codable {
        let text: String
        let requestId: UUID
    }

    struct Delivery: Codable {
        let teamId, conversationId: Int
        let phraseId: String
        let requestId: UUID

        init?(crew: StudioCrewState.Binding, phrase: StudioCrewPhrase, requestId: UUID, now: Date = Date()) {
            guard crew.teamId > 0, crew.conversationId > 0, crew.expiry > now, phrase.sendable else { return nil }
            teamId = crew.teamId
            conversationId = crew.conversationId
            phraseId = phrase.id
            self.requestId = requestId
        }
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let root = baseURL.appendingPathComponent("api/studio/crew/phrases")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let url: URL, body: Data?
        switch self {
        case .list:
            url = root
            body = nil
        case .suggest(let item):
            guard let clean = StudioCrewPhrase.normalized(item.text), clean.utf8.elementsEqual(item.text.utf8)
            else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("suggest")
            body = try encoder.encode(item)
        case .send(let item):
            guard item.teamId > 0, item.conversationId > 0,
                  StudioCrewPhrase.builtins.contains(item.phraseId) || StudioCrewPhrase.customID(item.phraseId)
            else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("send")
            body = try encoder.encode(item)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpShouldHandleCookies = false
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              (request.httpBody?.count ?? 0) <= 512 else { return false }
        let route: Self
        switch url.lastPathComponent {
        case "phrases": route = .list
        case "suggest":
            guard let body = request.httpBody, let item = try? JSONDecoder().decode(Suggestion.self, from: body)
            else { return false }
            route = .suggest(item)
        case "send":
            guard let body = request.httpBody, let item = try? JSONDecoder().decode(Delivery.self, from: body)
            else { return false }
            route = .send(item)
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return url.absoluteString == expected.url?.absoluteString && request.httpMethod == expected.httpMethod &&
            request.httpBody == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
}
#endif

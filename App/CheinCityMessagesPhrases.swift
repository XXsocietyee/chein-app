import Foundation
import CheinRoute
import L19Games

// Lane city-messages: the quick phrases above the team chat's input (A2). Only phrases the server's catalogue returns,
// sent through their own route to the whole team. The routes come in a later backend draft:
//   GET  /api/play/crew/phrases
//   POST /api/play/crew/phrases/send {teamId, conversationId, phraseId, requestId}
// A 404 or an empty catalogue leaves the row out. Nothing is stored or logged.

struct CheinCityPhrase: Identifiable, Equatable, Sendable {
    /// The server's `phraseId`, as text; `number` keeps it numeric when the server sent a number.
    let id: String
    let number: Int?
    let zh: String
    let en: String?

    func text(english: Bool) -> String { english ? (en ?? zh) : zh }
}

enum CheinCityPhraseSend: Equatable, Sendable {
    case sent
    /// No answer in time: the same `requestId` goes again on the next tap.
    case timeout
    case failed(L19CityPlayFailure)
}

@MainActor
protocol CheinCityPhrasesData: AnyObject {
    /// The catalogue; an empty list for a 404 or an empty answer (the row is left out).
    func cityPhrases() async -> L19CityResult<[CheinCityPhrase]>
    func citySendPhrase(teamID: Int, conversationID: Int, phrase: CheinCityPhrase, requestID: UUID) async -> CheinCityPhraseSend
}

enum CheinCityPhrasesDecode {
    static let maximum = 12

    /// Accepts `{phrases:[…]}`, `{data:{phrases:[…]}}`, `{data:[…]}` and a bare list. Rows without an id or text are left out.
    static func phrases(_ data: Data) -> [CheinCityPhrase]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let rows: [Any]
        if let list = root as? [Any] {
            rows = list
        } else if let object = root as? [String: Any] {
            let inner = object["data"]
            if let list = (inner as? [String: Any])?["phrases"] as? [Any] ?? object["phrases"] as? [Any] ?? inner as? [Any] {
                rows = list
            } else {
                return nil
            }
        } else {
            return nil
        }
        var seen = Set<String>()
        var out: [CheinCityPhrase] = []
        for case let row as [String: Any] in rows {
            guard let phrase = phrase(row), seen.insert(phrase.id).inserted else { continue }
            out.append(phrase)
            if out.count == maximum { break }
        }
        return out
    }

    private static func phrase(_ row: [String: Any]) -> CheinCityPhrase? {
        let raw = row["phraseId"] ?? row["id"]
        var id: String?
        var number: Int?
        if let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
            number = n.intValue
            id = String(n.intValue)
        } else if let s = raw as? String {
            id = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let id, !id.isEmpty, id.utf8.count <= 64 else { return nil }
        guard let zh = clean(row["text"] ?? row["label"]) else { return nil }
        return CheinCityPhrase(id: id, number: number, zh: zh, en: clean(row["textEn"] ?? row["en"]))
    }

    private static func clean(_ value: Any?) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 24 else {
            return nil
        }
        return text
    }
}

/// The row's state for one screen. Each phrase keeps its `requestId` until the server said it was sent.
@MainActor
final class CheinCityMessagesPhrases: ObservableObject {
    @Published private(set) var phrases: [CheinCityPhrase] = []
    @Published private(set) var sending: String?
    @Published private(set) var failed: String?
    /// Light haptic on send.
    @Published private(set) var sentTick = 0

    private let data: (any CheinCityPhrasesData)?
    /// The team whose catalogue was read. Set only after a read that answered; a failed read is tried again when the
    /// screen opens again or the team changes, and another team reads the catalogue again.
    private(set) var loadedFor: Int?
    private var reading: Int?
    private var requests: [String: UUID] = [:]

    init(data: (any CheinCityPhrasesData)? = CheinCityMessagesPhrases.resolve()) {
        self.data = data
    }

    static func resolve() -> (any CheinCityPhrasesData)? {
        if let live = CheinData.resolve((any CheinCityPhrasesData).self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return CheinCityPhrasesSample() }
        #endif
        return nil
    }

    func load(teamID: Int) async {
        guard loadedFor != teamID, reading != teamID, let data else { return }
        if loadedFor != nil {
            // Another team: nothing of the last one's catalogue or requests carries over.
            loadedFor = nil
            phrases = []
            requests = [:]
            failed = nil
        }
        reading = teamID
        let answer = await data.cityPhrases()
        guard reading == teamID else { return }
        reading = nil
        switch answer {
        case .success(let list):
            loadedFor = teamID
            phrases = list
        case .failure:
            phrases = []
        }
    }

    /// The same `requestId` again after a timeout or a failure, a new one once the phrase was sent.
    func requestID(for phrase: CheinCityPhrase) -> UUID {
        if let id = requests[phrase.id] { return id }
        let id = UUID()
        requests[phrase.id] = id
        return id
    }

    func send(_ phrase: CheinCityPhrase, team: L19CityTeam) async {
        guard let data, sending == nil else { return }
        sending = phrase.id
        failed = nil
        sentTick += 1
        let result = await data.citySendPhrase(teamID: team.teamID, conversationID: team.conversationID, phrase: phrase,
                                               requestID: requestID(for: phrase))
        sending = nil
        // The team changed while the reply was out: it says nothing about the new team's catalogue or phrases.
        guard loadedFor == team.teamID else { return }
        switch result {
        case .sent:
            requests[phrase.id] = nil
        case .failed(.off), .failed(.gone):
            // The catalogue or the team is gone: the row goes, and the next team reads the catalogue again.
            requests = [:]
            phrases = []
            loadedFor = nil
        case .timeout, .failed:
            failed = phrase.id
        }
    }
}

#if DEBUG
/// Previews and DEBUG builds without a live session: the four built-in phrases of the contract.
@MainActor
final class CheinCityPhrasesSample: CheinCityPhrasesData {
    var catalogue: L19CityResult<[CheinCityPhrase]> = .success([
        CheinCityPhrase(id: "ready", number: nil, zh: "准备好了", en: "Ready"),
        CheinCityPhrase(id: "wait", number: nil, zh: "等我一下", en: "Wait for me"),
        CheinCityPhrase(id: "here", number: nil, zh: "我到了", en: "I’m here"),
        CheinCityPhrase(id: "help", number: nil, zh: "需要帮忙", en: "Need help"),
    ])
    var answer: CheinCityPhraseSend = .sent
    private(set) var sent: [(phraseID: String, requestID: UUID)] = []

    private(set) var reads = 0

    func cityPhrases() async -> L19CityResult<[CheinCityPhrase]> {
        reads += 1
        return catalogue
    }

    func citySendPhrase(teamID: Int, conversationID: Int, phrase: CheinCityPhrase, requestID: UUID) async -> CheinCityPhraseSend {
        sent.append((phrase.id, requestID))
        return answer
    }
}
#endif

/// The live version of the two routes. Uses the city channel's request rules (`L19CityPlayLive.request` / `result`):
/// https only, a raw token, no cookies, small bodies.
@MainActor
final class CheinCityPhrasesLive: CheinCityPhrasesData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func cityPhrases() async -> L19CityResult<[CheinCityPhrase]> {
        switch await call(.get("api/play/crew/phrases", [])) {
        case .success(let data):
            return CheinCityPhrasesDecode.phrases(data).map { .success($0) } ?? .failure(.failed)
        case .failure(.off):
            return .success([])
        case .failure(let failure):
            return .failure(failure)
        }
    }

    func citySendPhrase(teamID: Int, conversationID: Int, phrase: CheinCityPhrase, requestID: UUID) async -> CheinCityPhraseSend {
        guard teamID > 0, conversationID > 0 else { return .failed(.badRequest) }
        let body: [String: Any] = [
            "teamId": teamID, "conversationId": conversationID,
            "phraseId": phrase.number.map { $0 as Any } ?? phrase.id,
            "requestId": requestID.uuidString.lowercased(),
        ]
        switch await call(.post("api/play/crew/phrases/send", body)) {
        case .success: return .sent
        case .failure(.timeout): return .timeout
        case .failure(let failure): return .failed(failure)
        }
    }

    private func call(_ route: L19CityPlayLive.Route) async -> L19CityResult<Data> {
        guard let session, let token = session.token else { return .failure(.signedOut) }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let request = L19CityPlayLive.request(route, baseURL: base, token: token), let url = request.url else {
            return .failure(.failed)
        }
        if ChinaReviewedRouteCapability.targetsChinaProduction(url), !ChinaReviewedRouteCapability.admitsChinaProductionCall(url) {
            return .failure(.off)
        }
        do {
            let answer = try await session.composition.makeTransport().send(request)
            return L19CityPlayLive.result(data: answer.0, status: answer.1)
        } catch let error as URLError {
            return .failure(L19CityPlayLive.failure(error))
        } catch is CancellationError {
            return .failure(.timeout)
        } catch {
            return .failure(.failed)
        }
    }
}

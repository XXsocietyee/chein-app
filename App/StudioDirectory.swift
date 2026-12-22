#if DEBUG
import Foundation
import CryptoKit

struct StudioPublicReview: Decodable, Equatable {
    enum Status: String, Codable { case none = "NONE", pending = "PENDING", approved = "APPROVED", rejected = "REJECTED", withdrawn = "WITHDRAWN", revoked = "REVOKED", invalidated = "INVALIDATED" }
    let reviewId: Int
    let submissionId: UUID
    let digest: String
    let grantId: Int
    let status: Status
    let reason: String
    let appliedAt: Int64?
    // Only the server can associate an application with a previous operator decision.
    var appealOf: Int? = nil
}
struct StudioPublicPointer: Decodable, Equatable {
    struct Rehearsal: Decodable, Equatable {
        let revision, scenes, paths, visits, turns, cooperative, kitBoards: Int

        var valid: Bool {
            // Bound each operand before using it in arithmetic on untrusted response data.
            (1...Int(Int32.max)).contains(revision) && (1...128).contains(scenes)
                && [1, 2, 4, 8, 16].contains(paths)
                && visits >= max(scenes, paths) && visits <= scenes * paths
                && (0...visits).contains(cooperative) && (0...(visits - cooperative)).contains(kitBoards)
                && turns == visits + cooperative
        }
    }

    let workId: UUID?
    let revision, version, rollout: Int
    let submissionId: UUID?
    let digest, region, reason: String
    let topicId, activityId, reviewId: Int?
    let visible: Bool
    var rehearsal: Rehearsal? = nil
}
struct StudioSigningReadiness: Decodable {
    let proof: String

    func accepts(pin: String?, publicLaunch: Bool) -> Bool {
        if proof == "unsigned" { return !publicLaunch && pin == nil }
        guard let raw = StudioDirectoryRoute.signingKey(pin),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
              let signature = Data(base64Encoded: proof), signature.count == 64,
              signature.base64EncodedString() == proof else { return false }
        return key.isValidSignature(signature, for: Data("chein.studio.test.signer.v1".utf8))
    }
}

enum StudioSigningError: Error {
    case unavailable, mismatch, station

    var message: String {
        switch self {
        case .unavailable: return "暂时无法核对 TEST 签名配置，未发送开局请求。"
        case .mismatch: return "本机与 TEST 签名配置不一致，未发送开局请求。请核对测试公钥。"
        case .station: return "无法验证本场内容。请核对 TEST 公钥和版本，再刷新本队试局。"
        }
    }
}

struct StudioReleaseReport: Decodable, Equatable, Identifiable {
    enum Reason: String, Codable, CaseIterable {
        case unsafe = "UNSAFE_SITE", inappropriate = "INAPPROPRIATE", privacy = "PRIVACY", rights = "RIGHTS", broken = "BROKEN"
        var title: String {
            switch self {
            case .unsafe: "地点安全风险"
            case .inappropriate: "内容不当"
            case .privacy: "隐私风险"
            case .rights: "权利争议"
            case .broken: "无法游玩"
            }
        }
    }
    enum Status: String, Decodable {
        case pending = "PENDING", dismissed = "DISMISSED", revoked = "REVOKED", stale = "STALE"
        var title: String {
            switch self {
            case .pending: "待独立复核"
            case .dismissed: "已驳回"
            case .revoked: "已撤销该版公开许可"
            case .stale: "原发行已失效，已归档"
            }
        }
    }
    let reportId, workId: UUID
    let revision: Int
    let reason: Reason
    let status: Status
    let reportedAt: Int64?
    var id: UUID { reportId }

    func matches(work: UUID, revision expected: Int, prior: Self? = nil) -> Bool {
        guard workId == work, revision == expected, reportedAt == nil else { return false }
        guard let prior else { return true }
        return prior.reportId == reportId && prior.reason == reason &&
            prior.workId == work && prior.revision == expected && (prior.status == .pending || status == prior.status)
    }

    struct Page: Decodable {
        let items: [StudioReleaseReport]
        let hasMore: Bool

        func follows(_ earlier: [StudioReleaseReport]) -> Bool {
            guard items.count <= 20, !hasMore || items.count == 20 else { return false }
            var ids = Set(earlier.map(\.id))
            var versions = Set(earlier.map { "\($0.workId):\($0.revision)" })
            return items.allSatisfy {
                (1...Int(Int32.max)).contains($0.revision) && ($0.reportedAt ?? 0) > 0 &&
                ids.insert($0.id).inserted && versions.insert("\($0.workId):\($0.revision)").inserted
            }
        }
    }
}

enum StudioDirectoryRoute {
    struct Apply: Codable, Equatable {
        let submissionId: UUID
        let digest: String
        let grantId, expectedReviewId: Int
        let materialsAuthorized, privacyAuthorized: Bool
        let requestId: UUID
    }
    struct Withdraw: Codable, Equatable {
        let submissionId: UUID
        let reviewId: Int
        let expectedStatus: StudioPublicReview.Status
        let requestId: UUID
    }
    struct Change: Codable, Equatable {
        let submissionId: UUID
        let digest: String
        let expectedRevision, reviewId, rollout: Int
        let region, reason: String
        let requestId: UUID
    }
    case review(UUID), apply(Apply), withdraw(Withdraw), pointer(UUID), change(Change)
    case report(Report), reportStatus(UUID, Int), reports(UUID?)

    struct Report: Codable, Equatable {
        let workId: UUID
        let revision: Int
        let teamId: Int?
        let roomId: UUID?
        let reason: StudioReleaseReport.Reason
        let requestId: UUID
    }
    case trial(UUID), catalog, signing, browse(String, Int?), history(UUID, Int?), launch(Launch)
    case myClips, clip(teamId: Int, roomId: UUID, revision: Int, scene: Int, offset: Int)

    struct Launch: Codable, Equatable {
        let workId: UUID
        let revision, teamId: Int
        let requestId: UUID
        let capabilities: [String]
    }
}

private func studioDigest(_ text: String) -> Bool {
    text.utf8.count == 64 && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
}

extension StudioPublicReview {
    func matches(_ info: StudioReleaseInfo, after prior: Self? = nil) -> Bool {
        guard info.matches(id: submissionId, digest: digest), reason.unicodeScalars.count <= 200 else { return false }
        if let appealOf, appealOf <= 0 || appealOf >= reviewId { return false }
        if let prior {
            guard prior.submissionId == submissionId, prior.digest == digest, reviewId >= prior.reviewId else { return false }
            if reviewId == prior.reviewId {
                guard appealOf == prior.appealOf, grantId == prior.grantId, appliedAt == prior.appliedAt else { return false }
            }
        }
        if status == .none { return reviewId == 0 && grantId == 0 && reason.isEmpty && appliedAt == nil }
        return reviewId > 0 && grantId > 0 && (appliedAt ?? 0) > 0
    }
}

extension StudioPublicPointer {
    // Visibility can change without a new publication. The frozen version and its walk cannot.
    func follows(_ previous: Self?) -> Bool {
        guard let previous, previous.workId != nil else { return true }
        guard workId == previous.workId, revision >= previous.revision else { return false }
        return revision != previous.revision || (submissionId == previous.submissionId
            && version == previous.version && digest == previous.digest && rehearsal == previous.rehearsal)
    }

    var valid: Bool {
        if let rehearsal {
            guard rollout > 0, rehearsal.revision == revision, rehearsal.valid else { return false }
        }
        if revision == 0 {
            return workId == nil && submissionId == nil && version == 0 && digest.isEmpty && region == "CN"
                && reason.isEmpty && topicId == nil && activityId == nil && reviewId == nil && rollout == 0 && !visible
        }
        return workId != nil && submissionId != nil && (1...Int(Int32.max)).contains(revision) && version > 0 && studioDigest(digest) &&
            (topicId ?? 0) > 0 && (activityId ?? 0) > 0 && (reviewId ?? 0) > 0 &&
            (1...200).contains(reason.unicodeScalars.count) && StudioPublicPanelState.validRegion(region) &&
            (rollout == 0 ? !visible : StudioPublicPanelState.rollouts.contains(rollout))
    }
}

struct StudioDirectoryPage: Decodable {
    struct Card: Decodable, Identifiable {
        let workId: UUID
        let revision, version: Int
        let title: String
        let scenes: Int
        let region: String
        let topicId, activityId: Int
        var source: StudioAdaptationOrigin.Credit? = nil
        var id: UUID { workId }
    }

    let items: [Card]
    let nextBeforeId: Int?

    func matches(region: String, before: Int?) -> Bool {
        guard StudioPublicPanelState.validRegion(region), (before ?? 1) > 0 else { return false }
        if let cursor = nextBeforeId, cursor <= 0 || cursor >= (before ?? Int.max) { return false }
        return items.count <= 20 && Set(items.map(\.id)).count == items.count && items.allSatisfy {
            $0.topicId > 0 && $0.activityId > 0 && (1...Int(Int32.max)).contains($0.revision) && $0.version > 0 &&
            (1...96).contains($0.title.unicodeScalars.count) && (1...128).contains($0.scenes) &&
                ($0.region == "CN" || $0.region == region) &&
                $0.source?.valid != false && $0.source?.workId != $0.workId
        }
    }
}

struct StudioDirectoryHistory: Decodable {
    let items: [StudioPublicPointer]
    let nextBeforeRevision: Int?

    func matches(workId: UUID, before: Int?) -> Bool {
        var previous = before ?? Int.max
        guard items.count <= 20 else { return false }
        for item in items {
            guard item.valid, item.workId == workId, item.revision < previous else { return false }
            previous = item.revision
        }
        return nextBeforeRevision == nil || (items.count == 20 && nextBeforeRevision == previous)
    }
}

extension StudioDirectoryRoute {
    static var signingPin: String? { ProcessInfo.processInfo.environment["STUDIO_TEST_SIGNING_PUBLIC_KEY"] }

    static func signingKey(_ pin: String?) -> Data? {
        guard let pin, let key = Data(base64Encoded: pin), key.count == 32, key.base64EncodedString() == pin,
              key.contains(where: { $0 != 0 }),
              (try? Curve25519.Signing.PublicKey(rawRepresentation: key)) != nil else { return nil }
        return key
    }

    static var canLaunch: Bool { signingKey(signingPin) != nil }

    static var supported: [String] {
        let builtin = ["quiz", "order", "find", "scratch", "fork", "shake", "partners"]
        let fields = StudioField.keys.map { "field." + $0 }
        let games = StudioKitRules.kinds.map { "kit." + $0 }
        return (builtin + fields + games).map { $0 + "@1" }.sorted()
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let path: String, body: Data?
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        switch self {
        case .signing:
            path = "directory/signing"
            body = nil
        case .myClips:
            path = "directory/my-clips"
            body = nil
        case .clip(let team, let room, let revision, let scene, let offset):
            guard team > 0, (0...Int(Int32.max)).contains(revision), (1...128).contains(scene),
                  (0..<StudioClipAssembly.limit).contains(offset), offset.isMultiple(of: StudioClipAssembly.block)
            else { throw APIError.invalidRequest }
            path = "directory/clip?teamId=\(team)&roomId=\(room)&revision=\(revision)&scene=\(scene)&offset=\(offset)"
            body = nil
        case .catalog:
            path = "catalog"
            body = nil
        case .trial(let id):
            path = "trial/status?submissionId=\(id)"
            body = nil
        case .review(let id):
            path = "public-review/status?submissionId=\(id)"
            body = nil
        case .apply(let input):
            guard studioDigest(input.digest), input.grantId > 0, input.expectedReviewId >= 0,
                  input.materialsAuthorized, input.privacyAuthorized else { throw APIError.invalidRequest }
            path = "public-review/apply"
            body = try encoder.encode(input)
        case .withdraw(let input):
            guard input.reviewId > 0, [.pending, .approved].contains(input.expectedStatus)
            else { throw APIError.invalidRequest }
            path = "public-review/withdraw"
            body = try encoder.encode(input)
        case .pointer(let id):
            path = "directory/status?submissionId=\(id)"
            body = nil
        case .history(let id, let before):
            if let before, !(1...Int(Int32.max)).contains(before) { throw APIError.invalidRequest }
            path = "directory/history?submissionId=\(id)" + (before.map { "&beforeRevision=\($0)" } ?? "")
            body = nil
        case .browse(let region, let before):
            guard StudioPublicPanelState.validRegion(region), (before ?? 1) > 0 else { throw APIError.invalidRequest }
            path = "directory/list?region=\(region)" + (before.map { "&beforeId=\($0)" } ?? "")
            body = nil
        case .reports(let before):
            path = "directory/reports" + (before.map { "?before=\($0)" } ?? "")
            body = nil
        case .reportStatus(let work, let revision):
            guard (1...Int(Int32.max)).contains(revision) else { throw APIError.invalidRequest }
            path = "directory/report?workId=\(work)&revision=\(revision)"
            body = nil
        case .report(let report):
            guard (1...Int(Int32.max)).contains(report.revision),
                  (report.roomId == nil) == (report.teamId == nil), (report.teamId ?? 1) > 0 else {
                throw APIError.invalidRequest
            }
            path = "directory/report"
            body = try encoder.encode(report)
        case .change(let change):
            guard studioDigest(change.digest), (0..<Int(Int32.max)).contains(change.expectedRevision),
                  change.reviewId > 0, StudioPublicPanelState.validRegion(change.region),
                  change.rollout == 0 || StudioPublicPanelState.rollouts.contains(change.rollout),
                  change.reason.rangeOfCharacter(from: .controlCharacters) == nil,
                  StudioPublicPanelState.cleanReason(change.reason) == change.reason else { throw APIError.invalidRequest }
            path = "directory/change"
            body = try encoder.encode(change)
        case .launch(let input):
            guard (1...Int(Int32.max)).contains(input.revision), input.teamId > 0, input.capabilities == Self.supported
            else { throw APIError.invalidRequest }
            path = "directory/launch"
            body = try encoder.encode(input)
        }
        let prefix = baseURL.appendingPathComponent("api/studio/").absoluteString
        guard let url = URL(string: prefix + path) else { throw APIError.invalidRequest }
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
        guard !request.httpShouldHandleCookies, request.httpBodyStream == nil, let url = request.url,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              (request.httpBody?.count ?? 0) <= 8192 else { return false }
        let values = (parts.queryItems ?? []).map { $0.value ?? "" }
        let id = values.first.flatMap(UUID.init(uuidString:))
        let tail = values.count == 2 ? Int(values[1]) : nil
        let decoder = JSONDecoder()
        let route: Self
        do {
            switch url.lastPathComponent {
            case "catalog": route = .catalog
            case "signing": route = .signing
            case "my-clips": route = .myClips
            case "clip":
                guard values.count == 5, let team = Int(values[0]), let room = UUID(uuidString: values[1]),
                      let revision = Int(values[2]), let scene = Int(values[3]), let offset = Int(values[4])
                else { return false }
                route = .clip(teamId: team, roomId: room, revision: revision, scene: scene, offset: offset)
            case "status":
                guard let id else { return false }
                switch url.deletingLastPathComponent().lastPathComponent {
                case "directory": route = .pointer(id)
                case "trial": route = .trial(id)
                case "public-review": route = .review(id)
                default: return false
                }
            case "history":
                guard let id else { return false }
                route = .history(id, tail)
            case "list": route = .browse(values.first ?? "", tail)
            case "apply": route = .apply(try decoder.decode(Apply.self, from: request.httpBody ?? Data()))
            case "withdraw": route = .withdraw(try decoder.decode(Withdraw.self, from: request.httpBody ?? Data()))
            case "reports": route = .reports(id)
            case "report":
                if request.httpMethod == "GET" {
                    guard let id, let tail else { return false }
                    route = .reportStatus(id, tail)
                } else {
                    route = .report(try decoder.decode(Report.self, from: request.httpBody ?? Data()))
                }
            case "change": route = .change(try decoder.decode(Change.self, from: request.httpBody ?? Data()))
            case "launch": route = .launch(try decoder.decode(Launch.self, from: request.httpBody ?? Data()))
            default: return false
            }
            let expected = try route.request(baseURL: baseURL, token: token)
            return expected.url?.absoluteString == url.absoluteString && expected.httpMethod == request.httpMethod &&
                expected.httpBody == request.httpBody && expected.allHTTPHeaderFields == request.allHTTPHeaderFields
        } catch { return false }
    }
}
#endif

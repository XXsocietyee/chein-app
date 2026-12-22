import Foundation

/// Device-library metadata, deliberately outside the portable story and the player state.
struct StudioAdaptationOrigin: Codable, Equatable {
    struct Credit: Codable, Equatable {
        let workId: UUID
        let revision, version: Int
        var valid: Bool {
            (1...Int(Int32.max)).contains(revision) && (1...Int(Int32.max)).contains(version)
        }
        var label: String { "\(workId.uuidString) · V\(version) · R\(revision)" }
    }
    let projectId: UUID
    let source: Credit
    var valid: Bool { source.valid && projectId != source.workId }
}

#if DEBUG
/// Both read endpoints must explicitly bind the returned document to its origin lookup.
struct StudioAdaptationLookup: Decodable, Equatable {
    let projectId: UUID
    let source: StudioAdaptationOrigin.Credit?

    func checked(for id: UUID) throws -> StudioAdaptationOrigin? {
        guard projectId == id else { throw APIError.malformedResponse }
        guard let source else { return nil }
        let origin = StudioAdaptationOrigin(projectId: id, source: source)
        guard origin.valid else { throw APIError.malformedResponse }
        return origin
    }
}

struct StudioAdaptationOffer: Decodable, Equatable {
    let workId: UUID
    let revision, version: Int
    let enabled, mayAdopt: Bool
    let licenseRevision: Int
    let credit: StudioAdaptationOrigin.Credit
    let source: StudioAdaptationOrigin.Credit?

    func matches(_ expected: StudioAdaptationOrigin.Credit) -> Bool {
        guard expected.valid, credit == expected, workId == credit.workId, revision == credit.revision,
              version == credit.version, (0...Int(Int32.max)).contains(licenseRevision),
              !enabled || licenseRevision > 0, !mayAdopt || enabled else { return false }
        if let source { return source.valid && source.workId != workId && !enabled }
        return true
    }
}

struct StudioAdaptationCopy: Decodable {
    let projectId, requestId: UUID
    let source: StudioAdaptationOrigin.Credit
    let style: StudioStory.Style
    let layout: [String]

    func project(adopting offer: StudioAdaptationOffer, request: StudioAdaptationRoute.Adopt,
                 count: Int, origin: StudioAdaptationOrigin) throws -> StudioProject {
        guard offer.matches(source), offer.mayAdopt, request.workId == source.workId,
              request.revision == source.revision, request.licenseRevision == offer.licenseRevision,
              requestId == request.requestId, origin.valid, projectId == origin.projectId,
              origin.source == source, (1...128).contains(count), layout.count == count
        else { throw APIError.malformedResponse }
        var scenes: [StudioStory.Scene] = []
        for row in layout {
            let fields = row.split(separator: "/", omittingEmptySubsequences: false)
            guard (2...3).contains(fields.count), let route = StudioStory.Route(rawValue: String(fields[0]))
            else { throw APIError.malformedResponse }
            let name = String(fields[1])
            var scene = StudioStory.Scene(game: .shake, prompt: "", payoff: "", route: route)
            if name == "fork.directed" {
                scene.game = .fork
                scene.clueA = StudioStory.Scene.directedFork
            } else if name.hasPrefix("field."), StudioField.keys.contains(String(name.dropFirst(6))) {
                scene.game = .field
                scene.items = String(name.dropFirst(6))
            } else if name.hasPrefix("kit."), StudioKitRules.kinds.contains(String(name.dropFirst(4))) {
                scene.game = .kit
                scene.items = String(name.dropFirst(4))
            } else if let kind = StudioStory.Game(rawValue: name), kind != .field && kind != .kit {
                scene.game = kind
            } else { throw APIError.malformedResponse }
            if fields.count == 3 {
                guard let ordinal = Int(fields[2].dropFirst(5)), fields[2] == "echo@\(ordinal)",
                      ordinal > 0, ordinal <= scenes.count, scenes[ordinal - 1].game == .fork
                else { throw APIError.malformedResponse }
                scene.echo = .init(source: scenes[ordinal - 1].id, first: "", second: "")
            }
            scenes.append(scene)
        }
        let story = StudioStory(title: "", style: style, scenes: scenes)
        guard story.routeIssue == nil else { throw APIError.malformedResponse }
        return StudioProject(draft: story, adaptation: origin)
    }
}

extension StudioArchive.FrozenCopy {
    func target(in index: StudioVaultIndex, appending project: StudioVaultIndex.Project?) -> UUID? {
        if let project {
            guard index.projects.contains(project), project.latestVersion < 6,
                  adaptation == nil || adaptation?.projectId == project.id else { return nil }
            return project.id
        }
        guard index.projects.count < 3 else { return nil }
        if let adaptation {
            guard adaptation.valid, !index.projects.contains(where: { $0.id == adaptation.projectId }) else { return nil }
            return adaptation.projectId
        }
        return UUID()
    }
}

enum StudioAdaptationRoute {
    struct Status: Codable {
        let workId: UUID
        let revision: Int
        let region: String
    }
    struct Change: Codable {
        let workId: UUID
        let revision: Int
        let submissionId: UUID
        let digest: String
        let expectedRevision: Int
        let enabled: Bool
        let requestId: UUID

        func matches(_ result: StudioAdaptationOffer, prior: StudioAdaptationOffer) -> Bool {
            !prior.mayAdopt && !result.mayAdopt && prior.matches(result.credit) && result.matches(prior.credit) &&
                result.workId == workId && result.revision == revision && prior.source == nil &&
                result.source == nil && prior.enabled != enabled && result.enabled == enabled &&
                prior.licenseRevision == expectedRevision && result.licenseRevision - 1 == expectedRevision
        }
    }
    struct Adopt: Codable {
        let workId: UUID
        let revision: Int
        let region: String
        let licenseRevision: Int
        let requestId: UUID
    }
    private struct Lookup: Codable { let projectId: UUID }
    case status(Status), change(Change), adopt(Adopt), origin(UUID)

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let valid = 1...Int(Int32.max)
        let name: String, body: Data
        switch self {
        case .status(let item):
            guard valid.contains(item.revision), StudioPublicPanelState.validRegion(item.region)
            else { throw APIError.invalidRequest }
            name = "status"
            body = try encoder.encode(item)
        case .change(let item):
            guard valid.contains(item.revision), (0..<Int(Int32.max)).contains(item.expectedRevision),
                  item.digest.utf8.count == 64, item.digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
            else { throw APIError.invalidRequest }
            name = "change"
            body = try encoder.encode(item)
        case .adopt(let item):
            guard valid.contains(item.revision), valid.contains(item.licenseRevision),
                  StudioPublicPanelState.validRegion(item.region) else { throw APIError.invalidRequest }
            name = "adopt"
            body = try encoder.encode(item)
        case .origin(let project):
            name = "origin"
            body = try encoder.encode(Lookup(projectId: project))
        }
        let url = baseURL.appendingPathComponent("api/studio/adaptation/" + name)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = body
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, let body = request.httpBody, body.count <= 512,
              !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization") else { return false }
        let route: Self
        let decoder = JSONDecoder()
        do {
            switch url.lastPathComponent {
            case "status": route = .status(try decoder.decode(Status.self, from: body))
            case "change": route = .change(try decoder.decode(Change.self, from: body))
            case "adopt": route = .adopt(try decoder.decode(Adopt.self, from: body))
            case "origin": route = .origin(try decoder.decode(Lookup.self, from: body).projectId)
            default: return false
            }
            let expected = try route.request(baseURL: baseURL, token: token)
            return url.absoluteString == expected.url?.absoluteString && request.httpMethod == expected.httpMethod &&
                body == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
        } catch { return false }
    }
}
#endif

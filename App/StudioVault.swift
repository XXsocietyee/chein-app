#if DEBUG
import Foundation

struct StudioVaultIndex: Decodable {
    struct Project: Decodable, Equatable, Identifiable {
        let projectId: UUID
        let revision: Int
        let currentVersion: Int
        let latestVersion: Int
        let deleted: Bool
        let title: String
        var id: UUID { projectId }

        var active: Bool {
            !deleted && revision >= latestVersion && revision <= 48 &&
                (1...6).contains(latestVersion) && currentVersion > 0 && currentVersion <= latestVersion &&
                !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && title.unicodeScalars.count <= 96
        }
    }

    let vaultId: UUID
    let expiresAt: Int64
    let projects: [Project]
    var expiry: Date { Date(timeIntervalSince1970: Double(expiresAt) / 1000) }

    var valid: Bool {
        expiresAt > 0 && projects.count <= 3 && projects.allSatisfy(\.active) &&
            Set(projects.map(\.projectId)).count == projects.count
    }

    struct Copy: Decodable {
        let projectId: UUID
        let version: Int
        let document: String
        let adaptation: StudioAdaptationLookup

        // Decodable still requires the server lookup. This initializer represents a local original.
        init(projectId: UUID, version: Int, document: String) {
            self.projectId = projectId
            self.version = version
            self.document = document
            self.adaptation = .init(projectId: projectId, source: nil)
        }

        func localDraft(from project: Project, version requested: Int) throws -> StudioProject {
            guard project.active, project.projectId == projectId, version == requested,
                  version > 0, version <= project.latestVersion else { throw APIError.malformedResponse }
            var story = try StudioStory.decodeDocument(Data(document.utf8))
            guard version != project.currentVersion || story.title == project.title else {
                throw APIError.malformedResponse
            }
            // A download is a new local draft. It must not target any existing scene or bookmark.
            story.reidentify()
            return StudioProject(draft: story, adaptation: try adaptation.checked(for: projectId))
        }
    }
}

enum StudioVaultRoute {
    struct Mutation: Identifiable {
        enum Action { case save(Data), restore(Int), delete }
        let vaultId: UUID
        let projectId: UUID
        let expectedRevision: Int
        let id: UUID
        let action: Action
        var adoptedProjectId: UUID? = nil

        func accepts(_ result: StudioVaultIndex.Project, in previous: StudioVaultIndex) -> Bool {
            let old = previous.projects.first { $0.id == projectId }
            guard previous.vaultId == vaultId, (old?.revision ?? 0) == expectedRevision,
                  projectId == result.id, result.revision == expectedRevision + 1 else { return false }
            switch action {
            case .save(let data):
                return result.active && result.latestVersion == (old?.latestVersion ?? 0) + 1 &&
                    result.currentVersion == result.latestVersion &&
                    result.title == (try? StudioStory.decodeDocument(data).title)
            case .restore(let version):
                return result.active && result.latestVersion == old?.latestVersion && result.currentVersion == version
            case .delete:
                return old != nil && result.deleted && result.currentVersion == 0 && result.latestVersion == 0
            }
        }
    }

    case open
    case read(UUID, UUID, Int)
    case change(Mutation)

    var body: Data? {
        if case .change(let mutation) = self, case .save(let bytes) = mutation.action { return bytes }
        return nil
    }

    func path() throws -> String {
        switch self {
        case .open: return "vault/open"
        case .read(let vault, let project, let version):
            guard (1...6).contains(version) else { throw APIError.invalidRequest }
            return "vault/read?vaultId=\(vault)&projectId=\(project)&version=\(version)"
        case .change(let change):
            guard (0...48).contains(change.expectedRevision) else { throw APIError.invalidRequest }
            let query = "?vaultId=\(change.vaultId)&projectId=\(change.projectId)" +
                "&expectedRevision=\(change.expectedRevision)&requestId=\(change.id)"
            switch change.action {
            case .save:
                guard let id = change.adoptedProjectId else { return "vault/save" + query }
                guard id == change.projectId else { throw APIError.invalidRequest }
                return "vault/save" + query + "&adoptedProjectId=\(id)"
            case .restore(let version):
                guard change.adoptedProjectId == nil, change.expectedRevision > 0, (1...6).contains(version)
                else { throw APIError.invalidRequest }
                return "vault/restore" + query + "&version=\(version)"
            case .delete:
                guard change.adoptedProjectId == nil, change.expectedRevision > 0 else { throw APIError.invalidRequest }
                return "vault/delete" + query
            }
        }
    }

    /// The caller compares the fully reconstructed URL, method, headers and body byte for byte.
    static func parse(_ name: String, _ items: [URLQueryItem], _ body: Data?) -> Self? {
        if name == "open" { return .open }
        let values = items.map { $0.value ?? "" }
        guard values.count >= 3, let vault = UUID(uuidString: values[0]),
              let project = UUID(uuidString: values[1]), let number = Int(values[2]) else { return nil }
        if name == "read" { return .read(vault, project, number) }
        guard values.count >= 4, let request = UUID(uuidString: values[3]) else { return nil }
        let action: Mutation.Action
        var adopted: UUID?
        switch name {
        case "save":
            guard (4...5).contains(items.count) else { return nil }
            if items.count == 5 {
                guard items[4].name == "adoptedProjectId", UUID(uuidString: values[4]) == project else { return nil }
                adopted = project
            }
            guard let body, let story = try? StudioStory.decodeDocument(body),
                  (try? story.encodedFile()) == body else { return nil }
            action = .save(body)
        case "restore":
            guard values.count == 5, let version = Int(values[4]) else { return nil }
            action = .restore(version)
        case "delete": action = .delete
        default: return nil
        }
        return .change(.init(vaultId: vault, projectId: project, expectedRevision: number, id: request,
                             action: action, adoptedProjectId: adopted))
    }
}
#endif

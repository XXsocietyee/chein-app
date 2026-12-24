import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The addresses of the AI features. While `PlayerLaunch.aiFeaturesEnabled` is false none of them is sent, to any host.
/// Whole groups are closed, so a new address in a group is closed too; `kept` names the ones that run no model.
public enum AIFeatureRoutes {
    /// Chats, voice questions, drafts, club plans, template filling, merchant insight and the text precheck; the store
    /// character pages (with voice cloning and generated pictures); the cloned voice of a stop's character.
    static let groups: [[String]] = [
        ["api", "ai"],
        ["api", "merchant", "npc"],
        ["api", "merchant", "chapter-node", "npc", "voice"]
    ]

    /// A person's own chat records (export, delete) and written character lines, which the server only reads from tables.
    static let kept: Set<String> = [
        "api/ai/npc/chat/data/export", "api/ai/npc/chat/data/delete",
        "api/ai/npc/profile", "api/ai/npc/event"
    ]

    /// True for an address of an AI feature, with or without a base path (`/prod-api`) in front.
    public static func contains(path: String) -> Bool {
        let parts = path.lowercased().split(separator: "/").map(String.init)
        return parts.indices.contains { start in
            let rest = Array(parts[start...])
            return groups.contains { rest.starts(with: $0) } && !kept.contains(rest.joined(separator: "/"))
        }
    }

    /// Refuses an AI address with the error every refused route has.
    public static func refuse(_ request: URLRequest, enabled: Bool = PlayerLaunch.aiFeaturesEnabled) throws {
        guard !enabled, let path = request.url?.standardized.path, contains(path: path) else { return }
        throw APIError.notConfigured
    }
}

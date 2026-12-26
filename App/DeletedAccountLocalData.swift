import Foundation
import L05Journey
import L09ClubOffice
import L13Orders

/// What the new pages keep on the phone for an account, removed when its deletion is accepted or completed.
/// A deletion ends the session through `AppSession.expireIfMatching`, which keeps unsent work for a player who signs in
/// again, so the clean-up in `AppSession.logout()` does not run then.
enum DeletedAccountLocalData {
    /// Per-account folders under Application Support: story drafts with their pictures (`Studio2DraftStore`), re-test
    /// plans (`Studio2ResultsPlanStore`), place checks with their photos (`Studio2SiteStore`), the post drafts with their pictures (`L06PostComposeDraftStore`).
    static let studioFolders = ["Studio2Drafts", "Studio2Results", "Studio2Site", "PostComposeDrafts"]

    /// The copies no other member may see: sign-out, account deletion and a changed member (`AppSession.forgetMember`).
    @MainActor static func clearCaches(defaults: UserDefaults = .standard) {
        MyDataCopyCleanup.purge()
        URLCache.shared.removeAllCachedResponses() // photos and answers this member has seen
        PlayNodesFileCache.shared.removeAll()
        QuestCertLabels.clearAll(defaults: defaults)
        LeadGroupOutboxStore.clearAll(defaults: defaults)
        NPCChatRecordsAsks.shared.reset(NPCChatRecordsAnswer(defaults: defaults))
        L13KeptWalletStore.shared.removeAll() // QA-573: the kept 票夹 list of every account on this phone
    }

    @MainActor static func remove(_ accountID: Int, root: URL? = nil, defaults: UserDefaults = .standard) {
        clearCaches(defaults: defaults)
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        for name in studioFolders { try? FileManager.default.removeItem(at: folder(name, accountID, in: base)) }
    }

    private static func folder(_ name: String, _ accountID: Int, in base: URL) -> URL {
        base.appendingPathComponent(name, isDirectory: true).appendingPathComponent(String(accountID), isDirectory: true)
    }
}

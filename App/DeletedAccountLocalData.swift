import Foundation
import L05Journey
import L09ClubOffice

/// What the new pages keep on the phone for an account, removed when its deletion is accepted or completed.
/// A deletion ends the session through `AppSession.expireIfMatching`, which keeps unsent work for a player who signs in
/// again, so the clean-up in `AppSession.logout()` does not run then.
enum DeletedAccountLocalData {
    /// Per-account folders under Application Support: story drafts with their pictures (`Studio2DraftStore`), re-test
    /// plans (`Studio2ResultsPlanStore`), place checks with their photos (`Studio2SiteStore`).
    static let studioFolders = ["Studio2Drafts", "Studio2Results", "Studio2Site"]

    @MainActor static func remove(_ accountID: Int, root: URL? = nil, defaults: UserDefaults = .standard) {
        MyDataCopyCleanup.purge()
        QuestCertLabels.clearAll(defaults: defaults)
        LeadGroupOutboxStore.clearAll(defaults: defaults)
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        for name in studioFolders {
            try? FileManager.default.removeItem(at: base.appendingPathComponent(name, isDirectory: true)
                .appendingPathComponent(String(accountID), isDirectory: true))
        }
    }
}

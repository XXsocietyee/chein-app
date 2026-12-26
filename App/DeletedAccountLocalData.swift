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

    /// The old 常用参与人 list: one for every member of the phone. Nothing reads it any more; `QuestifyApp` also removes it
    /// at launch from phones that still hold it.
    static let sharedParticipantsKey = "cy.member.participants.v1"

    /// What one member answered or chose, kept under one key for the whole phone. The next member is asked again.
    /// - `roamLivePurposeAcceptedV1`: the location purpose of a walk (QA-536).
    /// - `hiddenStampIDsV1`: received stamps this member hid (`RoamHiddenStamps`); `l01.userBg`: the profile background.
    static let memberAnswerKeys = ["roamLivePurposeAcceptedV1", "hiddenStampIDsV1", "l01.userBg"]

    /// The creator's yes to uploading scan pictures and models (`TemplateScanUploadConsent`): one member's own answer.
    static let scanUploadConsentKey = "cy_scan_media_upload_consent"

    /// The copies no other member may see: sign-out, account deletion and a changed member (`AppSession.forgetMember`).
    @MainActor static func clearCaches(defaults: UserDefaults = .standard) {
        MyDataCopyCleanup.purge()
        URLCache.shared.removeAllCachedResponses() // photos and answers this member has seen
        PlayNodesFileCache.shared.removeAll()
        QuestCertLabels.clearAll(defaults: defaults)
        LeadGroupOutboxStore.clearAll(defaults: defaults)
        defaults.removeObject(forKey: sharedParticipantsKey)
        for key in memberAnswerKeys { defaults.removeObject(forKey: key) }
        defaults.removeObject(forKey: scanUploadConsentKey) // QA1226-D-07: the next member is asked again
        NPCChatRecordsAsks.shared.reset(NPCChatRecordsAnswer(defaults: defaults))
        L13KeptWalletStore.shared.removeAll() // QA-573: the kept 票夹 list of every account on this phone
    }

    @MainActor static func remove(_ accountID: Int, root: URL? = nil, defaults: UserDefaults = .standard) {
        clearCaches(defaults: defaults)
        UserMarketMemory.forget(defaults: defaults)
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        for name in studioFolders { try? FileManager.default.removeItem(at: folder(name, accountID, in: base)) }
    }

    private static func folder(_ name: String, _ accountID: Int, in base: URL) -> URL {
        base.appendingPathComponent(name, isDirectory: true).appendingPathComponent(String(accountID), isDirectory: true)
    }
}

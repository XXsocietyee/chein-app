#if DEBUG
import CheinDesign
import CheinRoute
import SwiftUI

// Pictures for 27 (PAGE-STANDARD 12-24): `<page>@live` draws the REAL live view, the one a signed-in player gets, with
// scripted answers. DEBUG only (CheinHost launches each picture in a fresh process with `--page <id> --state live`).
// The answers are made up: no real person, phone, address or place. Every read waits a moment, so the page opens in
// its loading state and the data arrives after it is on screen, as on a phone.
//
// States: settings@live, privacy@live, signed-in-devices@live, profile-edit@live, address-list@live.

@MainActor enum L15HostLive {
    /// The pages that have a `live` picture state.
    nonisolated static let pages: Set<String> = ["settings", "privacy", "signed-in-devices", "profile-edit", "address-list"]

    nonisolated static func requested(pageID: String, state: String) -> Bool {
        state == "live" && pages.contains(pageID)
    }

    private static var installed = false

    /// True when the scripted providers are in place: installed now, or by an earlier init of the same launch (the
    /// live flag is on by then, so `samplesAllowed` alone would say no). Never with a real session: a launch with a
    /// live session has its own providers and samples off before any page is built.
    static func prepare() -> Bool {
        if installed { return true }
        guard CheinData.samplesAllowed else { return false }
        install()
        return true
    }

    /// Registers the scripted providers. Registering turns the live flag on, so the pages draw exactly what a Release
    /// build draws for a signed-in player.
    private static func install() {
        installed = true
        let settings = L15HostLiveSettings()
        CheinData.register(L15SettingsData.self, settings)
        CheinData.register(L15SettingsEntriesData.self, L15HostLiveEntries())
        CheinData.register((any L15LoginPasswordData).self, L15HostLivePassword())
        CheinData.register(PrivacyYourDataSource.self, L15HostLiveYourData())
        CheinData.register(SignedInDevicesData.self, L15HostLiveDevices())
        CheinData.register((any L15AccountProfileData).self, L15HostLiveProfile())
    }

    /// A short wait before an answer (the page shows its loading state first).
    static func answer() async { try? await Task.sleep(for: .seconds(0.6)) }
    /// 你的数据 answers later than the rest of 隐私与定位: the group appears after the page is settled.
    static func lateAnswer() async { try? await Task.sleep(for: .seconds(1.4)) }
}

// MARK: 设置 · 隐私与定位

@MainActor final class L15HostLiveSettings: L15SettingsData {
    var isSignedIn: Bool { true }

    func settingsAccess() async -> L15SettingsAccess {
        await L15HostLive.answer()
        return .ready(isClubLeader: false)
    }

    func settingsClubRoute(isClubLeader: Bool) async -> L15SettingsClubRoute { .apply }
    func settingsCacheBytes() async -> Int64 { 18_874_368 }
    func settingsClearCache() async {}
    func settingsSignOut() async -> Bool { false }

    func settingsAbout() async -> L15SettingsAbout {
        L15SettingsAbout(version: nil, build: nil, filingNumber: nil, contactPhone: nil)
    }

    func settingsLegal(_ kind: L15SettingsLegalKind) async -> CheinLoad<L15SettingsLegalDocument> { .empty }
    func settingsMarketing() async -> CheinLoad<[L15SettingsMerchant]> { .empty }

    func settingsSetMarketing(merchantID: String, coupon: Bool, on: Bool) async -> L15SettingsMarketingWrite {
        .saved([])
    }

    var privacyConsentGranted: Bool { true }
    func privacyAgree() -> Bool { true }
    func privacyDecline() {}

    func privacySettings() async -> L15SettingsPrivacy {
        await L15HostLive.answer()
        return L15SettingsPrivacy(homeCity: true, nearby: false, roam: .agreed)
    }

    func privacySetHomeCity(_ on: Bool) async -> Bool? { on }
    func privacyDisableNearby() async -> Bool { true }
    func privacyWithdrawRoam() async -> Bool { true }

    func privacyMedia(before cursor: String?) async -> CheinLoad<L15SettingsMediaPage> {
        await L15HostLive.answer()
        // Rows as the server sends them, with and without a date (QA-477: an empty list hid a card that was too narrow).
        return .loaded(L15SettingsMediaPage(items: [
            L15SettingsMedia(id: "1", kind: .image, date: "", status: .approved, reason: nil),
            L15SettingsMedia(id: "2", kind: .audio, date: "2026-12-06", status: .reviewing, reason: nil),
            L15SettingsMedia(id: "3", kind: .image, date: "2026-11-30", status: .rejected, reason: "图片中有他人清晰面部"),
        ], nextCursor: nil))
    }

    func deregisterStatus() async -> L15SettingsDeregisterStage { .form(viaApple: false) }
    func deregisterSendCode() async -> L15SettingsCodeResult { .sent(hint: nil) }
    func deregisterSubmit(code: String) async -> L15SettingsDeregisterStage { .failed(message: "") }
    func deregisterCancel() async -> L15SettingsDeregisterStage { .form(viaApple: false) }

    func governanceRecords() async -> L15SettingsGovernanceRead { .loaded([]) }
    func governanceAppeal(recordID: String, reason: String) async -> L15SettingsAppealResult { .failed(message: "") }

    /// China, signed in: every 帮助与反馈 route opens.
    func settingsHelpAvailable(_ route: String) -> Bool { true }

    func settingsChats() -> L15SettingsChatSource { L15HostLiveChats() }
    func settingsChatsAnswer() async -> L15SettingsChatAnswer { .noRecords }
    var settingsChatsLast: Bool? { false }

    func settingsMerchantEntry() -> L15SettingsMerchantEntry { .become }

    func settingsPassport() async -> L15SettingsPassport? {
        await L15HostLive.answer()
        return L15SettingsPassport(stamps: 9, level: 4, avatarURL: nil)
    }
}

@MainActor final class L15HostLiveChats: L15SettingsChatSource {
    func chatRecords() async -> L15SettingsChatRead { .loaded([], retentionDays: nil) }
    func chatCopy() -> Bool { false }
    func chatClear() async -> L15SettingsChatClear { .cleared }
}

@MainActor final class L15HostLiveEntries: L15SettingsEntriesData {
    func settingsSignedInDevices() async -> L15SettingsEntryOffer {
        await L15HostLive.answer()
        return .offered(count: 3)
    }

    func settingsSupportRequests() async -> L15SettingsEntryOffer {
        await L15HostLive.answer()
        return .offered(count: nil)
    }
}

@MainActor final class L15HostLivePassword: L15LoginPasswordData {
    func loginPasswordStatus() async -> L15LoginPasswordStatus? {
        await L15HostLive.answer()
        return L15LoginPasswordStatus(isSet: false)
    }

    func loginPasswordForm(finish: @escaping (L15LoginPasswordResult) -> Void) -> AnyView? { nil }
}

/// 隐私与定位 › 你的数据: the usage switch (off until turned on), 我的资料副本 and 同意记录, answering late.
@MainActor final class L15HostLiveYourData: PrivacyYourDataSource {
    private var usageOn = false

    func privacyUsage() async -> PrivacyUsageRead {
        await L15HostLive.lateAnswer()
        return .ready(on: usageOn)
    }

    func privacyUsageSet(_ on: Bool) async -> PrivacyUsageWrite {
        await L15HostLive.answer()
        usageOn = on
        return .saved(on: on)
    }

    func privacyDataCopyOffered() async -> Bool {
        await L15HostLive.lateAnswer()
        return true
    }

    func consentRecords(before cursor: String?) async -> ConsentRecordRead {
        await L15HostLive.lateAnswer()
        return .page([], next: nil)
    }

    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginalRead { .failed }
}

// MARK: 登录的设备

@MainActor final class L15HostLiveDevices: SignedInDevicesData {
    var isSignedIn: Bool { true }

    func devicesList() async -> SignedInDevicesRead {
        await L15HostLive.answer()
        let now = Date()
        return .loaded([
            SignedInDevice(id: "d1", name: "iPhone 17", kind: .app, system: "iOS 26", signedInAt: now.addingTimeInterval(-86_400 * 12),
                           lastActiveAt: now, current: true),
            SignedInDevice(id: "d2", name: "iPad Air", kind: .app, system: "iPadOS 26", signedInAt: now.addingTimeInterval(-86_400 * 30),
                           lastActiveAt: now.addingTimeInterval(-86_400 * 2), current: false),
            SignedInDevice(id: "d3", name: nil, kind: .miniProgram, system: nil, signedInAt: now.addingTimeInterval(-86_400 * 5),
                           lastActiveAt: now.addingTimeInterval(-3_600 * 5), current: false)
        ])
    }

    func devicesRevoke(deviceID: String) async -> SignedInDevicesRevoke { .revoked(1) }
    func devicesRevokeOthers() async -> SignedInDevicesRevoke { .revoked(2) }
}

// MARK: 个人资料 · 参与人信息

@MainActor final class L15HostLiveProfile: L15AccountProfileData {
    var isSignedIn: Bool { true }

    private let preferences = [L15APreference(id: 1, name: "城市漫步"), L15APreference(id: 2, name: "解谜"), L15APreference(id: 3, name: "夜游")]

    func followPage(followers: Bool, more: Bool) async -> CheinLoad<L15AFollowPage> {
        await L15HostLive.answer()
        return .empty
    }

    func setFollow(memberID: String, follow: Bool) async -> L15AWriteResult { .done }

    func selfProfile() async -> CheinLoad<L15ASelfProfile> {
        await L15HostLive.answer()
        return .loaded(L15ASelfProfile(id: "1", name: "城瘾玩家", avatarURL: nil, intro: "", level: 4, city: nil,
                                       following: 0, followers: 0, likes: 0, interests: preferences.prefix(2).map(\.name)))
    }

    func selfPosts() async -> CheinLoad<[L15APost]> { .empty }

    func editableProfile() async -> CheinLoad<L15AEditableProfile> {
        await L15HostLive.answer()
        return .loaded(L15AEditableProfile(name: "城瘾玩家", intro: "", avatarURL: nil, maskedPhone: "138****0000",
                                           hasContactQR: false, workPictureURLs: [], preferences: Array(preferences.prefix(2))))
    }

    func preferenceOptions() async -> [L15APreference] { preferences }
    func pickPhoto(kind: L15AMediaKind) async -> L15APickResult { .cancelled }
    func uploadPhoto(id: String, crop: L15ACrop?) async -> L15AWriteResult { .notSent }
    func cancelPhoto(id: String) {}
    func stagedPhotos() -> L15AStagedPhotos { .none }
    func discardStagedPhotos() {}
    func saveProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult { .done }

    private let people = [
        L15AParticipant(id: "p1", name: "林一", phone: "139****0001"),
        L15AParticipant(id: "p2", name: "周二", phone: "137****0002")
    ]

    func participants() async -> CheinLoad<[L15AParticipant]> {
        await L15HostLive.answer()
        return .loaded(people)
    }

    func participant(id: String) async -> CheinLoad<L15AParticipant> {
        await L15HostLive.answer()
        guard let person = people.first(where: { $0.id == id }) else { return .empty }
        return .loaded(person)
    }

    func saveParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult { .done }
    func deleteParticipant(id: String) async -> L15AWriteResult { .done }
}
#endif

import XCTest
#if canImport(QuestifyCore)
import QuestifyCore
#endif
@testable import Questify

/// G11-editor (Owner 2026-12-01, player-only v1): all merchant entry points (role switch to merchant,
/// merchant tab bar, merchant workbench links, merchant onboarding / apply-as-merchant entries, and
/// merchant precheck in activity publishing) stay hidden in Release behind `PlayerLaunch.merchantCenterEnabled`.
/// Merchant code stays intact and reachable under DEBUG/TEST for fixtures and future enablement.
@MainActor final class ReleaseMerchantEntryGateTests: XCTestCase {
    private func source(_ relative: String) throws -> String {
        var url = URL(fileURLWithPath: "\(#filePath)")
        url.deleteLastPathComponent()
        url.deleteLastPathComponent()
        url.deleteLastPathComponent()
        return try String(contentsOf: url.appendingPathComponent(relative), encoding: .utf8)
    }

    func testReleaseBuildDisablesMerchantCenterFlag() throws {
        let launch = try source("Core/PlayerLaunch.swift")
        XCTAssertTrue(launch.contains("#if DEBUG || TEST\n    public static let merchantCenterEnabled = true\n    #else\n    public static let merchantCenterEnabled = false\n    #endif"))
        XCTAssertTrue(PlayerLaunch.merchantCenterEnabled, "DEBUG/TEST keeps merchant fixtures reachable")
    }

    func testMerchantPagesHiddenInReleaseWhilePlayerEditorAndPublicStoreStayOpen() {
        let hidden = [
            "pages/merchant/index/index",
            "pages/merchant/apply/index",
            "pages/merchant/ledger/index",
            "pages/merchant/decor/index",
            "pages/merchant/coop-center/index",
            "pages/topic/merchantapply/index",
            "pages/topic/merchantinfo/merchantinfo",
            "pages/coop/list/index",
        ]
        for page in hidden {
            XCTAssertTrue(PlayerLaunch.isHidden(page: page, enabled: false), page)
            XCTAssertFalse(PlayerLaunch.isHidden(page: page, enabled: true), page)
        }
        let open = [
            "pages/merchant/profile/index",
            "pages/publish/fabu/index",
            "pages/publish/temp/index",
            "pages/publish/activity/index",
            "pages/publish/template-intro/index",
        ]
        for page in open {
            XCTAssertFalse(PlayerLaunch.isHidden(page: page, enabled: false), page)
        }
    }

    func testMerchantDeepLinksFallBackToPlayerHomeInRelease() throws {
        let home = try XCTUnwrap(MiniProgramPageLink(path: PlayerLaunch.playerHomePage, query: [:]))
        for path in ["/pages/merchant/index/index", "/pages/merchant/apply/index", "/pages/coop/list/index"] {
            if let intent = NativeNavigationContract.parseInternal(path) {
                XCTAssertEqual(PlayerLaunch.gate(intent, enabled: false), .miniProgramPage(home), path)
            }
        }
    }

    func testMerchantApplyBannerHiddenInRelease() {
        let releaseBanners = HomeIndexParityPresentation.fixedActionBanners.filter {
            !PlayerLaunch.isHidden(page: $0.routePath, enabled: false)
        }
        XCTAssertFalse(releaseBanners.map(\.id).contains("merchant_apply"))
    }

    func testRootSwitchAndEditorMerchantPrecheckReadReleaseGate() throws {
        let rootSwitch = try source("App/HomeSearchTabParityViews.swift")
        XCTAssertTrue(rootSwitch.contains("guard PlayerLaunch.merchantCenterEnabled, isConfigured, isSignedIn, let accountID, accountID > 0 else {"))
        XCTAssertTrue(rootSwitch.contains("guard PlayerLaunch.merchantCenterEnabled else { return false }"))
        let account = try source("App/AccountView.swift")
        XCTAssertTrue(account.contains("if showsMerchant && PlayerLaunch.merchantCenterEnabled && themeDomain != .player { merchantSection }"))
        let publishModes = try source("App/PublishingModesViews.swift")
        XCTAssertTrue(publishModes.contains("ActivityPublishPrecheckGate(merchantHost: PlayerLaunch.merchantCenterEnabled && account?.role == \"merchant\")"))
        XCTAssertTrue(publishModes.contains("merchantHost: PlayerLaunch.merchantCenterEnabled && account?.role == \"merchant\""))
    }
}

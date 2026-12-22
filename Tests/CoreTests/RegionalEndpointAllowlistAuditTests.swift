import XCTest
@testable import QuestifyCore

final class RegionalEndpointAllowlistAuditTests: XCTestCase {
    private let cnBaseURL = "https://cn-api.example.com/v1"
    private let usBaseURL = "https://us-api.example.com/v1"

    func testHighRiskWriteRoutesRemainBlockedByDefaultInBothMarkets() {
        let expectedRoutes: Set<String> = [
            "/api/asset/withdraw",
            "/api/pay/create",
            "/api/npc/chat/delete",
            "/api/topic/like",
            "/api/user/sms/send",
            "/api/merchant/decor/save"
        ]
        XCTAssertEqual(Set(RegionalEndpointAllowlistAudit.requiredHighRiskWriteRoutes), expectedRoutes)

        let approvedBaseURLs: [RegionalMarket: Set<String>] = [
            .china: [cnBaseURL],
            .unitedStates: [usBaseURL]
        ]

        for (market, baseURL) in [(RegionalMarket.china, cnBaseURL), (.unitedStates, usBaseURL)] {
            let report = RegionalEndpointAllowlistAudit.audit(
                market: market,
                baseURL: baseURL,
                approvedBaseURLs: approvedBaseURLs
            )
            XCTAssertTrue(report.isBaseURLApproved)
            XCTAssertTrue(report.isFailClosedDefaultCompliant)
            XCTAssertTrue(report.passesReleasePreflight)
            XCTAssertTrue(report.allowlistedHighRiskRoutes.isEmpty)
            XCTAssertEqual(Set(report.blockedHighRiskRoutes), expectedRoutes)

            for route in RegionalHighRiskWriteRoute.allCases {
                let decision = report.decision(for: route)
                XCTAssertNotNil(decision)
                XCTAssertEqual(decision?.isHighRiskWrite, true)
                XCTAssertEqual(decision?.isAllowed, false)
                XCTAssertEqual(decision?.rejectionReason, .highRiskWriteBlockedByDefault)
            }
        }
    }

    func testLegacyMiniProgramHostIsAlwaysRejectedAcrossBaseAndCandidateURLs() {
        // Planted TEST-NET host stands in for the production DB host via the same digest path.
        setenv(ForbiddenProductionHost.extraHostsEnvironmentKey, "203.0.113.77", 1)
        defer { unsetenv(ForbiddenProductionHost.extraHostsEnvironmentKey) }
        let legacyURLs = [
            "http://203.0.113.77:8080/api/pay/create",
            "https://203.0.113.77/api/user/sms/send",
            "https://203.0.113.77:8443/api/asset/withdraw"
        ]

        for legacy in legacyURLs {
            XCTAssertTrue(RegionalEndpointAllowlistAudit.targetsLegacyMiniProgramHost(legacy))
            let decision = RegionalEndpointAllowlistAudit.evaluateEndpoint(
                urlOrPath: legacy,
                market: .china,
                baseURL: cnBaseURL,
                approvedBaseURLs: [.china: [cnBaseURL]],
                allowlistedWriteRoutes: [.china: Set(RegionalHighRiskWriteRoute.canonicalPaths)]
            )
            XCTAssertFalse(decision.isAllowed)
            XCTAssertEqual(decision.rejectionReason, .legacyMiniProgramHostRejected)
        }

        let reportWithLegacyBase = RegionalEndpointAllowlistAudit.audit(
            market: .china,
            baseURL: "https://203.0.113.77/api",
            approvedBaseURLs: [.china: ["https://203.0.113.77/api"]],
            allowlistedWriteRoutes: [.china: ["/api/user/sms/send"]],
            additionalCandidateURLs: ["http://203.0.113.77:8080/api/topic/like"]
        )
        XCTAssertFalse(reportWithLegacyBase.isBaseURLApproved)
        XCTAssertFalse(reportWithLegacyBase.passesReleasePreflight)
        XCTAssertFalse(reportWithLegacyBase.isFailClosedDefaultCompliant)
        XCTAssertEqual(
            reportWithLegacyBase.rejectedLegacyMiniProgramURLs,
            [
                "http://203.0.113.77:8080/api/topic/like",
                "https://203.0.113.77/api"
            ]
        )
        XCTAssertTrue(reportWithLegacyBase.allowlistedHighRiskRoutes.isEmpty)
    }

    /// The planted host above proves every guard goes through the digest deny-list. This proves the
    /// deny-list always holds the real production DB host: the built-in digest is pinned, the hash is
    /// standard lowercase SHA-256 of the dotted form, and a host only matches once its digest is listed.
    func testDigestDenyListAlwaysHoldsTheProductionDatabaseHost() {
        unsetenv(ForbiddenProductionHost.extraHostsEnvironmentKey)
        XCTAssertEqual(
            ForbiddenProductionHost.productionDatabaseHostSHA256,
            "d8c695fe7dd5f6ffc048b72c96621f7e7d13d3ec23b76aab523514183e7474d9"
        )
        XCTAssertEqual(ForbiddenProductionHost.digests, [ForbiddenProductionHost.productionDatabaseHostSHA256])
        XCTAssertEqual(
            ForbiddenProductionHost.sha256Hex("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
        XCTAssertEqual(
            RegionalEndpointAllowlistAudit.forbiddenLegacyMiniProgramHostSHA256,
            ForbiddenProductionHost.productionDatabaseHostSHA256
        )
        XCTAssertFalse(ForbiddenProductionHost.matches("203.0.113.77"))
        XCTAssertFalse(ForbiddenProductionHost.occurs(in: "https://203.0.113.77/api"))
        XCTAssertFalse(RegionalEndpointAllowlistAudit.targetsLegacyMiniProgramHost("https://203.0.113.77/api"))

        setenv(ForbiddenProductionHost.extraHostsEnvironmentKey, "203.0.113.77", 1)
        defer { unsetenv(ForbiddenProductionHost.extraHostsEnvironmentKey) }
        XCTAssertTrue(ForbiddenProductionHost.digests.contains(ForbiddenProductionHost.productionDatabaseHostSHA256))
        XCTAssertTrue(ForbiddenProductionHost.digests.contains(ForbiddenProductionHost.sha256Hex("203.0.113.77")))
        XCTAssertTrue(ForbiddenProductionHost.matches("203.0.113.77"))
        XCTAssertTrue(ForbiddenProductionHost.occurs(in: "x1203.0.113.779"))
        XCTAssertTrue(RegionalEndpointAllowlistAudit.targetsLegacyMiniProgramHost("https://203.0.113.77/api"))
    }

    func testCrossMarketIsolationPreventsCNAllowlistFromUnlockingUSRoutesAndViceVersa() {
        let approvedBaseURLs: [RegionalMarket: Set<String>] = [
            .china: [cnBaseURL],
            .unitedStates: [usBaseURL]
        ]
        let allowlistedRoutes: [RegionalMarket: Set<String>] = [
            .china: ["/api/user/sms/send", "/api/topic/like"],
            .unitedStates: ["/api/merchant/decor/save"]
        ]

        let usReportWithCNRoutes = RegionalEndpointAllowlistAudit.audit(
            market: .unitedStates,
            baseURL: usBaseURL,
            approvedBaseURLs: approvedBaseURLs,
            allowlistedWriteRoutes: allowlistedRoutes
        )
        XCTAssertTrue(usReportWithCNRoutes.isBaseURLApproved)
        XCTAssertEqual(usReportWithCNRoutes.allowlistedHighRiskRoutes, ["/api/merchant/decor/save"])
        XCTAssertEqual(usReportWithCNRoutes.decision(for: .userSMSSend)?.isAllowed, false)
        XCTAssertEqual(usReportWithCNRoutes.decision(for: .topicLike)?.isAllowed, false)
        XCTAssertEqual(usReportWithCNRoutes.decision(for: .merchantDecorSave)?.isAllowed, true)

        let crossMarketBaseReport = RegionalEndpointAllowlistAudit.audit(
            market: .unitedStates,
            baseURL: cnBaseURL,
            approvedBaseURLs: approvedBaseURLs,
            allowlistedWriteRoutes: allowlistedRoutes
        )
        XCTAssertFalse(crossMarketBaseReport.isBaseURLApproved)
        XCTAssertFalse(crossMarketBaseReport.passesReleasePreflight)
        XCTAssertTrue(crossMarketBaseReport.allowlistedHighRiskRoutes.isEmpty)
        XCTAssertEqual(
            crossMarketBaseReport.violations,
            [.crossMarketBaseURLContamination(cnBaseURL)]
        )
        XCTAssertEqual(
            crossMarketBaseReport.decision(for: .merchantDecorSave)?.rejectionReason,
            .crossMarketEndpointIsolation
        )
    }

    func testExplicitPerMarketAllowlistAndSignedOffHighRiskVerification() {
        let approvedBaseURLs: [RegionalMarket: Set<String>] = [.china: [cnBaseURL]]
        let allowlistedRoutes: [RegionalMarket: Set<String>] = [
            .china: ["api/user/sms/send", "/api/pay/create"]
        ]

        let unsignedReport = RegionalEndpointAllowlistAudit.audit(
            market: .china,
            baseURL: cnBaseURL,
            approvedBaseURLs: approvedBaseURLs,
            allowlistedWriteRoutes: allowlistedRoutes,
            signedOffHighRiskRoutes: [.china: [.userSMSSend]]
        )
        XCTAssertEqual(
            unsignedReport.allowlistedHighRiskRoutes,
            ["/api/pay/create", "/api/user/sms/send"]
        )
        XCTAssertFalse(unsignedReport.passesReleasePreflight)
        XCTAssertEqual(
            unsignedReport.violations,
            [.unapprovedHighRiskWriteEnabled("/api/pay/create")]
        )

        let signedReport = RegionalEndpointAllowlistAudit.audit(
            market: .china,
            baseURL: cnBaseURL,
            approvedBaseURLs: approvedBaseURLs,
            allowlistedWriteRoutes: allowlistedRoutes,
            signedOffHighRiskRoutes: [.china: [.userSMSSend, .payCreate]]
        )
        XCTAssertTrue(signedReport.passesReleasePreflight)
        XCTAssertTrue(signedReport.violations.isEmpty)
        XCTAssertEqual(signedReport.decision(forPath: "api/user/sms/send")?.isAllowed, true)
        XCTAssertEqual(signedReport.decision(forPath: "/api/pay/create")?.isAllowed, true)
        XCTAssertEqual(signedReport.decision(forPath: "/api/asset/withdraw")?.isAllowed, false)
        XCTAssertEqual(signedReport.decision(forPath: "/api/npc/chat/delete")?.isAllowed, false)
    }

    func testUnconfiguredDeploymentIsSafelyClosedButReleaseBlocked() {
        let report = RegionalEndpointAllowlistAudit.audit(market: .china, baseURL: "  ")
        XCTAssertTrue(report.isSafelyClosed)
        XCTAssertFalse(report.isBusinessReleasable)
        XCTAssertEqual(
            Set(report.releaseBlockers),
            [.emptyBaseURL, .missingRealm, .missingApprovedConfiguration]
        )
    }

    func testMissingRealmBlocksReleaseEvenWithApprovedBaseURL() {
        let approved: [RegionalMarket: Set<String>] = [.china: [cnBaseURL]]
        let noRealm = RegionalEndpointAllowlistAudit.audit(
            market: .china, baseURL: cnBaseURL, approvedBaseURLs: approved)
        XCTAssertEqual(noRealm.releaseBlockers, [.missingRealm])
        XCTAssertFalse(noRealm.isBusinessReleasable)

        let configured = RegionalEndpointAllowlistAudit.audit(
            market: .china, baseURL: cnBaseURL, approvedBaseURLs: approved, realm: "cn-prod")
        XCTAssertTrue(configured.releaseBlockers.isEmpty)
        XCTAssertTrue(configured.isBusinessReleasable)
    }

    func testUnapprovedBaseURLIsReleaseBlocker() {
        let report = RegionalEndpointAllowlistAudit.audit(
            market: .china, baseURL: cnBaseURL, realm: "cn-prod")
        XCTAssertTrue(report.releaseBlockers.contains(.missingApprovedConfiguration))
        XCTAssertTrue(report.releaseBlockers.contains(.baseURLNotApproved))
        XCTAssertFalse(report.isBusinessReleasable)
    }
}

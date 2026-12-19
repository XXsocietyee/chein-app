import Foundation

/// mp-home r3 (release-readiness 14, P27): the build-level half of `AppSession.topicSelfPlayFlow`'s guard, without
/// building a flow. False means no player can buy the self-play pass in this build, so topic detail hides the price,
/// 立即解锁 and the bar's buy button instead of opening the "purchase unavailable" sheet.
@MainActor enum TopicSelfPlaySaleGate {
    static let features: [BusinessRuntimeFeature] = [.topicSelfPlayRead, .topicSelfPlayCreate, .topicSelfPlayConsentRead, .topicSelfPlayConsentWrite]

    static func onSale(factory: BusinessRuntimeFactory?, hasAPI: Bool, hasDocument: Bool) -> Bool {
        // Owner 2026-12-01 (v1 without IAP): the self-play pass is a digital good; no buy CTA while payment is closed.
        guard ReleaseMoneyWriteSwitch.paymentEnabled else { return false }
        guard let factory, hasAPI, hasDocument, factory.configuration.selfPlayExternalCheckoutApproved else { return false }
        for feature in features where !factory.permits(feature) { return false }
        return true
    }

    /// Whether a self-play flow may be built for `topic`. Free self-play needs no checkout, so it skips the
    /// external-checkout approval; a paid one still needs it (and the money switch for its payment step).
    nonisolated static func flowApproved(topic: TopicDetail, externalCheckoutApproved: Bool) -> Bool {
        guard topic.selfPlay == 1 else { return false }
        return externalCheckoutApproved || topic.selfPlayPrice == 0
    }
}


/// The 报名信息共享 notice (`activity_host_data_sharing` / `activity_signup`) topic self-play asks consent for.
/// The server stamps its current version on every AGREE and exposes it nowhere else, so this is the deployed catalog
/// version (backend `compliance.doc-versions`); `LatestSignupNoticeDocument` raises it to a newer AGREE on record.
/// `TopicSelfPlayHTTPClient` still requires the AGREE readback to carry exactly this version.
@MainActor struct SignupNoticeDocumentProvider: TopicSelfPlayDocumentProviding {
    static let catalogVersion = "v2.1"
    static let infoKey = "QuestifySignupNoticeURL"
    /// An https URL, or a path the deployment's API base resolves. Empty in Release until the owner supplies the
    /// official notice.
    let notice: String

    /// Nil when the build has no notice, which keeps self-play closed.
    static func configured(_ raw: String? = Bundle.main.object(forInfoDictionaryKey: infoKey) as? String) -> Self? {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : Self(notice: value)
    }

    func currentDocument(context: RuntimeDependencyContext) async throws -> TopicSelfPlayDocument {
        guard let url = Self.noticeURL(notice, baseURL: context.baseURL) else { throw APIError.notConfigured }
        return try TopicSelfPlayDocument(version: Self.catalogVersion, officialURL: url)
    }

    static func noticeURL(_ raw: String, baseURL: URL) -> URL? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let url: URL?
        if value.contains("://") {
            url = URL(string: value)
        } else {
            let parts = value.split(separator: "?", maxSplits: 1).map(String.init)
            var components = URLComponents(url: baseURL.appendingPathComponent(parts[0]), resolvingAgainstBaseURL: false)
            components?.percentEncodedQuery = parts.count > 1 ? parts[1] : nil
            url = components?.url
        }
        guard let url, url.scheme == "https", url.host?.isEmpty == false else { return nil }
        return url
    }

    /// The later of two `vMAJOR.MINOR` versions; a version that does not parse never wins.
    nonisolated static func newer(_ pinned: String, _ recorded: String?) -> String {
        func parts(_ text: String) -> [Int]? {
            guard text.hasPrefix("v") else { return nil }
            let numbers = text.dropFirst().split(separator: ".").map { Int($0) }
            guard !numbers.isEmpty, numbers.allSatisfy({ $0 != nil }) else { return nil }
            return numbers.compactMap { $0 }
        }
        guard let recorded, let new = parts(recorded), let old = parts(pinned) else { return pinned }
        return new.lexicographicallyPrecedes(old) || new == old ? pinned : recorded
    }
}

/// `base`'s notice at the newer of its version and the user's latest signup AGREE (`api/compliance/consents/latest`).
@MainActor struct LatestSignupNoticeDocument: TopicSelfPlayDocumentProviding {
    let base: any TopicSelfPlayDocumentProviding
    let compliance: AccountComplianceService
    let scope: @MainActor () -> ComplianceSession?

    func currentDocument(context: RuntimeDependencyContext) async throws -> TopicSelfPlayDocument {
        let document = try await base.currentDocument(context: context)
        var recorded: String?
        if let session = scope() { recorded = try? await compliance.latest(.signup, session: session)?.docVersion }
        let version = SignupNoticeDocumentProvider.newer(document.version, recorded)
        return try TopicSelfPlayDocument(version: version, officialURL: document.officialURL)
    }
}

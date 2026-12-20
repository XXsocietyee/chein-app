import Foundation

/// Acceptance R2 F-14. Routes the China production backend does not serve yet (true gaps in `RePoint10Routes`) but the
/// TEST backend does: the topic edit-request (publish / cloud-draft) receipts and publish-status. A DEBUG
/// `--e2e-test-host` run names the production base URL and only rewrites it to the TEST host after every route guard has
/// run, so the production route table refused them and the topic review sheet fell back to "发布暂不可用".
///
/// Only the DEBUG E2E composition turns this on (`RegionalLaunchConfiguration.composition`). Release compiles a constant
/// false, so production never admits these paths. No path here moves money.
public enum TestHostOnlyRouteAdmission {
    public static let rawPaths: [String] = [
        "/api/topic/edit-requests/read",
        "/api/topic/edit-requests/submit",
        "/api/topic/edit-requests/resume-post-processing",
        "/api/topic/publish-status"
    ]
    public static let paths: Set<String> = Set(rawPaths.map(ChinaReviewedRouteCapability.normalized))

    #if DEBUG || TEST
    /// DEBUG/TEST only. Off by default; a unit test that turns it on must turn it off again.
    nonisolated(unsafe) public static var testHostActive = false
    #else
    public static let testHostActive = false
    #endif

    /// Owner decisions #50 and #51. Draft backend routes on chengyin PR 446. Production still treats
    /// `/api/external-game/` as a family with no controller; a DEBUG `--e2e-test-host` run may call TEST.
    public static let gamesARImportPaths: Set<String> = [
        "/api/external-game/kinds",
        "/api/external-game/submissions",
        "/api/external-game/submissions/link",
        "/api/external-game/submissions/{}/resubmit-link",
        "/api/external-game/catalog/{}/ar-model",
        "/api/ar-model/formats",
        "/api/ar-model/imports",
        "/api/ar-model/imports/mine",
        "/api/ar-model/imports/{}",
        "/api/ar-model/imports/{}/variants/{}"
    ]

    /// `path` is a `ChinaReviewedRouteCapability.normalized` key.
    public static func admits(_ path: String) -> Bool {
        guard testHostActive else { return false }
        if paths.contains(path) { return true }
        let folded = ChinaReviewedRouteCapability.arModelGrantKey(
            ChinaReviewedRouteCapability.externalGameGrantKey(path))
        return gamesARImportPaths.contains(path) || gamesARImportPaths.contains(folded)
    }

    /// Owner decision #15 (2026-12-19): community reads (feeds, post detail, comments, capabilities) open on the TEST host
    /// for any viewer, as the MP reads them. GET with no body under `api/v1/community/` only; writes keep the player grant.
    /// `relative` is the path below the API base, without a leading slash.
    public static func admitsCommunityRead(relative: String, method: String?, body: Data?) -> Bool {
        testHostActive && method == "GET" && (body?.isEmpty ?? true) && relative.hasPrefix("api/v1/community/")
            && !relative.contains("..") && !relative.contains("//")
    }

    /// QA-078: the request as the app sends it, e.g. `GET https://www.chengyinhub.com/prod-api/api/v1/community/feeds/LATEST?limit=20`
    /// against the `…/prod-api/` base. Same scheme, host and port as the base; the path below the base path is the relative path.
    public static func admitsCommunityRead(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              request.httpBodyStream == nil else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        let relative = String(url.path.dropFirst(base.count + 1))
        return admitsCommunityRead(relative: relative, method: request.httpMethod, body: request.httpBody)
    }
}

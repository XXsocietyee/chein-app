import Foundation

/// Acceptance R2 F-14. Routes the China production backend does not serve yet (true gaps in `RePoint10Routes`) but the
/// TEST backend does: the topic edit-request (publish / cloud-draft) receipts. A DEBUG `--e2e-test-host` run names the
/// production base URL and only rewrites it to the TEST host after every route guard has run, so the production route
/// table refused them and the topic review sheet fell back to "发布暂不可用".
///
/// Only the DEBUG E2E composition turns this on (`RegionalLaunchConfiguration.composition`). Release compiles a constant
/// false, so production never admits these paths. No path here moves money.
///
/// Release route review 12-22: every route here that chengyin `origin/master` serves moved to
/// `ReleaseReviewedRouteAdmission`, which Release admits (publish-status, the QA round 13 signed-in routes, the
/// signed-in community reads, and the five `@Anonymous` guest reads). What stays is what master does not serve, plus the
/// guest read of the other community GETs (owner decision #15 names the TEST host). `Tests/ContractChecks/check_release_routes.py` fails when master starts serving an entry here.
public enum TestHostOnlyRouteAdmission {
    /// Not on chengyin master (no `edit-requests` mapping in any controller; `.missing` in the route table).
    public static let rawPaths: [String] = [
        "/api/topic/edit-requests/read",
        "/api/topic/edit-requests/submit",
        "/api/topic/edit-requests/resume-post-processing"
    ]
    public static let paths: Set<String> = Set(rawPaths.map(ChinaReviewedRouteCapability.normalized))

    #if DEBUG || TEST
    /// DEBUG/TEST only. Off by default; a unit test that turns it on must turn it off again.
    nonisolated(unsafe) public static var testHostActive = false
    #else
    public static let testHostActive = false
    #endif

    /// `path` is a `ChinaReviewedRouteCapability.normalized` key.
    public static func admits(_ path: String) -> Bool {
        testHostActive && paths.contains(path)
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

    /// QA round 13 (12-20) listed signed-in player routes here that the TEST backend serves. Each entry is
    /// `METHOD /normalized/path` (numeric segments are `{}`), admitted only on the TEST host with the signed-in viewer's
    /// own token. All of them are served by chengyin master, so they moved to `ReleaseReviewedRouteAdmission`; a new
    /// entry belongs here only while master does not serve it. No path here may move money.
    ///
    /// Empty since 12-24: the 使用数据 switch (chengyin #469) is on master and moved to `ReleaseReviewedRouteAdmission`.
    /// A new entry needs: `METHOD /path` exactly as the app sends it; a server branch that serves it but is not on chengyin
    /// master (`check_release_routes.py` fails once master serves it); the signed-in member's own token; no money; and an
    /// entry in `release-routes-allowlist.json` with a reason if code that ships in Release names it.
    public static let signedInRawRoutes: [String] = []
    public static let signedInRoutes: Set<String> = Set(signedInRawRoutes.compactMap { entry in
        let parts = entry.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        return parts[0] + " " + ChinaReviewedRouteCapability.normalized(parts[1])
    })

    /// `relative` is the path below the API base, without a leading slash.
    public static func admitsSignedInRoute(relative: String, method: String?) -> Bool {
        guard testHostActive, let method, !relative.contains(".."), !relative.contains("//") else { return false }
        return signedInRoutes.contains(method.uppercased() + " " + ChinaReviewedRouteCapability.normalized(relative))
    }

    /// The request as the app sends it against the production base (rewritten to TEST later). Needs an Authorization header.
    public static func admitsSignedInRoute(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              request.value(forHTTPHeaderField: "Authorization")?.isEmpty == false else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        return admitsSignedInRoute(relative: String(url.path.dropFirst(base.count + 1)), method: request.httpMethod ?? "GET")
    }
}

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

    /// Both TEST routes are lookups. The server creates team channels at team creation/join only.
    public static func admitsTeamChannelRead(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, request.httpBodyStream == nil, !request.httpShouldHandleCookies,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              AuthRequestBuilder.isValidToken(token) else { return false }
        if request.httpMethod == "GET" {
            let prefix = baseURL.appendingPathComponent(InGameChannelService.summaryPath).absoluteString + "?scope=team&team_id="
            guard request.httpBody == nil, url.absoluteString.hasPrefix(prefix) else { return false }
            let id = String(url.absoluteString.dropFirst(prefix.count))
            return Int(id).map { $0 > 0 && String($0) == id } == true
        }
        let prefix = "multipart/form-data; boundary="
        guard request.httpMethod == "POST",
              url.absoluteString == baseURL.appendingPathComponent(InGameChannelService.resolvePath).absoluteString,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let body = request.httpBody, body.count <= 4096, let text = String(data: body, encoding: .utf8),
              let field = text.range(of: "name=\"team_id\"\r\n\r\n"),
              let line = text[field.upperBound...].range(of: "\r\n"),
              let id = Int(text[field.upperBound..<line.lowerBound]), id > 0,
              let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: InGameChannelScope.team(id: id).fields,
                    token: token, boundary: String(type.dropFirst(prefix.count))) else { return false }
        return canonical.httpBody == body
    }
}

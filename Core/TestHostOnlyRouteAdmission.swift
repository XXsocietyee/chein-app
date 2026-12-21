import Foundation

/// Acceptance R2 F-14. Routes the China production backend does not serve yet (true gaps in `RePoint10Routes`) but the
/// TEST backend does: the topic edit-request (publish / cloud-draft) receipts and publish-status. A DEBUG
/// `--e2e-test-host` run names the production base URL and only rewrites it to the TEST host after every route guard has
/// run, so the production route table refused them and the topic review sheet fell back to "发布暂不可用".
///
/// Only the DEBUG E2E composition turns this on (`RegionalLaunchConfiguration.composition`). Release compiles a constant
/// false, so production never admits these paths. No path here moves money.
public enum TestHostOnlyRouteAdmission {
    #if DEBUG
    /// Keep the ordinary production table closed. Only the exact request approved in the
    /// signed-in TEST composition may also cross the inner reviewed transport.
    @TaskLocal static var studioRequest: URLRequest?

    static func admitsStudioRequest(_ request: URLRequest) -> Bool {
        guard testHostActive, let approved = studioRequest, let target = request.url,
              let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL),
              request.httpBodyStream == nil, !request.httpShouldHandleCookies,
              request.url?.absoluteString == approved.url?.absoluteString,
              request.httpMethod == approved.httpMethod, request.httpBody == approved.httpBody,
              request.allHTTPHeaderFields == approved.allHTTPHeaderFields,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              AuthRequestBuilder.isValidToken(token), target.fragment == nil else { return false }
        let urls = request.httpMethod == "GET" ? [
            "api/studio/channel/state", "api/studio/channel/report", "api/studio/vault/read", "api/studio/submissions/status", "api/studio/submissions/copy",
            "api/studio/trial/status", "api/studio/public-review/status", "api/studio/companion/state",
            "api/studio/preview/schema", "api/studio/crew/status", "api/studio/crew/phrases", "api/studio/catalog",
            "api/studio/directory/report", "api/studio/directory/reports",
            "api/studio/directory/my-clips", "api/studio/directory/clip",
            "api/studio/directory/signing", "api/studio/directory/list", "api/studio/directory/status", "api/studio/directory/history",
            "api/studio/publisher/status", "api/studio/publisher/topics", "api/studio/publisher/metrics", "api/studio/retest/plan",
            "api/studio/releases/default", "api/studio/releases/mine", "api/studio/releases/journey", "api/studio/releases/info", "api/studio/sites/status",
            "api/studio/sites/photos", "api/studio/sites/landmarks", "api/studio/submissions/history", "api/studio/submissions/compare"
        ] :
            ["api/studio/public-review/apply", "api/studio/public-review/withdraw", "api/studio/companion/act",
            "api/studio/season/history", "api/studio/season/status", "api/studio/season/claim", "api/studio/season/appeal", "api/studio/season/receipt",
            "api/studio/adaptation/status", "api/studio/adaptation/change",
            "api/studio/adaptation/adopt", "api/studio/adaptation/origin",
            "api/studio/memory/save-card", "api/studio/memory/cards", "api/studio/memory/remove-card",
            "api/studio/memory/share-card", "api/studio/memory/revoke-card",
            "api/studio/memory/read", "api/studio/memory/remember", "api/studio/memory/clear",
            "api/studio/crew/create", "api/studio/crew/join", "api/studio/crew/leave",
            "api/studio/crew/phrases/suggest", "api/studio/crew/phrases/send",
             "api/studio/directory/report", "api/studio/directory/change", "api/studio/directory/launch", "api/studio/publisher/apply", "api/studio/publisher/withdraw",
             "api/studio/preview", "api/studio/channel/start", "api/studio/channel/answer",
             "api/studio/releases/default", "api/studio/releases/launch-default", "api/studio/releases/observation",
             "api/studio/releases/listing", "api/studio/releases/launch", "api/studio/sites/bind", "api/studio/sites/search", "api/studio/retest/save",
             "api/studio/channel/mute", "api/studio/channel/report",
             "api/studio/channel/signal", "api/studio/submissions/submit", "api/studio/submissions/revise", "api/studio/submissions/withdraw",
             "api/studio/vault/open", "api/studio/vault/save", "api/studio/vault/restore", "api/studio/vault/delete"]
        return ["GET", "POST"].contains(request.httpMethod ?? "") && urls.contains {
            target.absoluteString.split(separator: "?", maxSplits: 1).first.map(String.init)
                == base.appendingPathComponent($0).absoluteString
        }
    }
    #endif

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

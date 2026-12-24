import Foundation

// 1.0: the merchant-message opt-in row and its environment key are gone (no 接收商家站内活动消息 in 1.0).
// The file stays because removing it would need a project-file change; it keeps the session's round-4 service,
// which the topic self-supply write still uses (`ProjectOwnedContentViews.swift`).
extension AppSession {
    /// R11-PC-B-3: signed-in round-4 service; the topic self-supply write uses it.
    func makePlayerContentRound4Service() -> PlayerContentRound4Service? {
        guard (account?.id ?? 0) > 0, let token, let api = regionalConfiguration?.apiConfiguration else { return nil }
        return PlayerContentRound4Service(baseURL: api.baseURL, token: { token }, transport: runtimeHTTPTransport)
    }
}

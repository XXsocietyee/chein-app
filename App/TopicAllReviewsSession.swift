import Foundation

extension AppSession {
    /// MP wave2 查看全部 N 条评价: `api/comment/list` (owner_type 1) through the reviewed runtime transport.
    /// Nil when the region does not list the route, so the detail page hides the row.
    var topicAllReviewsReader: ((Int) async -> TopicReviewListClient.Outcome)? {
        guard let configuration = regionalConfiguration?.apiConfiguration,
              regionalConfiguration?.showsRoute("/" + TopicReviewListClient.path) == true else { return nil }
        let transport = runtimeHTTPTransport
        return { [weak self] topicID in
            let token = await MainActor.run { self?.token }
            return await TopicReviewListClient(configuration: configuration, transport: transport).all(topicID: topicID, token: token)
        }
    }
}

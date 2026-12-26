import SwiftUI

@MainActor struct SessionTopicSelfPlayView: View {
    @ObservedObject var session: AppSession
    let topic: TopicDetail
    var ticketSource: TopicClubShareLink? = nil
    @State private var countedOpen = false
    /// Outlasts the rebuild below, so linking a phone keeps the ticket, name and promo code.
    @StateObject private var phoneLink = TopicCheckoutLinkModel()
    var body: some View {
        checkout.task(id: session.sessionRevision) { await phoneLink.refresh(session, topicID: topic.id) }
    }
    @ViewBuilder private var checkout: some View {
        if let flow = session.topicSelfPlayFlow(topic: topic) {
            TopicSelfPlaySheet(flow: flow,
                orders: { AnyView(ProfileOrdersView(reader: session.profileReader, lifecycleCoordinator: session.orderLifecycleCoordinator)) },
                tickets: { AnyView(SessionTicketWalletHost(isPushed: true, focusTopicID: topic.id,
                                                           preferRegistrationID: flow.registrationID).environmentObject(session)) },
                loadQuote: { promo in
                    guard let token = session.token, AuthRequestBuilder.isValidToken(token),
                          let api = session.regionalConfiguration?.apiConfiguration else { throw TopicPurchaseQuoteFailure.failed }
                    let request = try TopicPurchaseQuoteRequest(ownerID: topic.id, promoCode: promo)
                    return try await TopicPurchaseQuoteClient(configuration: api, transport: session.runtimeHTTPTransport).quote(request, token: token)
                },
                loadProducts: {
                    // A failure throws, so the sheet shows 重试 instead of a list without 双人票 / 小队票.
                    guard let api = session.regionalConfiguration?.apiConfiguration else { throw TopicPurchaseQuoteFailure.failed }
                    let token = session.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
                    return try await TopicPurchaseQuoteClient(configuration: api, transport: session.runtimeHTTPTransport).products(token: token)
                },
                loadParticipant: {
                    async let linking = session.phoneLinkOffered()
                    let phone = await session.participantBoundPhone()
                    let rows = (try? await session.participantReader.profileParticipants()) ?? []
                    let chosen = rows.first(where: \.isDefault) ?? rows.first { !$0.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    let name = chosen?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let bound = phone?.trimmingCharacters(in: .whitespacesAndNewlines)
                    // Where linking is offered, only the account's own number counts as linked: the server refuses any other.
                    let saved = await linking ? nil : chosen?.mobilePhone
                    let number = (bound?.isEmpty == false ? bound : nil) ?? saved ?? ""
                    if name.isEmpty, number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
                    return TopicPurchaseParticipant(name: name, phone: number)
                },
                phoneLink: phoneLink)
                .id(session.sessionRevision)
                .onAppear {
                    flow.ticketAttribution = ticketSource?.topicID == topic.id ? ticketSource : nil
                    // r17 L12: a server-lowered price is reviewed before paying only where purchases are on (off on iOS).
                    flow.reviewsLoweredPrice = MPCommerceGate.purchasesEnabled
                    flow.onUsage = { [weak session, id = topic.id] in session?.recordUsage(.checkout($0, topicID: id)) }
                    if !countedOpen { countedOpen = true; session.recordUsage(.checkoutOpened(topicID: topic.id)) }
                }
        } else { TopicSelfPlayUnavailableSheet(topic: topic) }
    }
}

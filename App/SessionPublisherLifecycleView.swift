import SwiftUI

/// Normal project destination. Navigation IDs select a read, never establish authority.
@MainActor struct SessionPublisherLifecycleView: View {
    @ObservedObject var session: AppSession
    let resource: PublishedResource
    @State private var authority: PublisherAuthority?
    @State private var selectedClub: Int?
    @State private var clubNames: [Int: String] = [:]
    @State private var failed = false
    @State private var generation = 0
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        List {
            CYHeroHeader("publisher.host.title")
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            NavigationLink { SessionCreatorProjectsView(session: session) } label: { Text("creatorContent.projects") }
                .accessibilityIdentifier("projectRemote.myProjects")
            if resource.kind == .topic {
                NavigationLink("contextPublish.result.preview") { SessionTopicDetailView(id: resource.value, session: session) }
                    .accessibilityIdentifier("contextPublish.result.preview")
            }
            if let context = session.publisherLifecycleContext {
                if let authority, authority.resource == resource {
                    if resource.kind == .topic, !authority.eligibleClubIDs.isEmpty {
                        Picker("publisher.host.club", selection: $selectedClub) {
                            Text("publisher.host.chooseClub").tag(Int?.none)
                            ForEach(authority.eligibleClubIDs.sorted(), id: \.self) { id in Text(verbatim: clubNames[id] ?? "#\(id)").tag(Optional(id)) }
                        }
                    }
                    PublisherLifecycleProjectLinks(resource: resource, context: context,
                        isOwner: authority.ownerAccountID == session.publishingSession?.accountID,
                        beta: authority.beta, selectedEligibleClubID: selectedClub,
                        selectedClubName: selectedClub.flatMap { clubNames[$0] })
                    if resource.kind == .topic { PublisherXPBudgetSection(topicID: resource.value, client: context.client) }
                } else if failed { Text("publisher.host.unavailable") }
                else { CYSkeleton() }
            } else { Text("publisher.host.unavailable") }
            Text("publisher.host.dormant").cyText(.bodyCompact)
        }
        .cyHeroScreen()
        .task(id: session.publishingSession) { await load() }
        .refreshable { await load() }
        .onChange(of: selectedClub) { _, _ in session.publisherLifecycleContext?.invalidate() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { clear() }
            else { Task { await load() } }
        }
        .onDisappear { clear() }
        .cyDomainScreen(.merchant)
    }
    private func clear() { generation += 1; authority = nil; selectedClub = nil; clubNames = [:]; session.publisherLifecycleContext?.invalidate() }
    private func load() async {
        clear(); failed = false; let stamp = generation
        guard let captured = session.publishingSession else { failed = true; return }
        do {
            let value = try await session.freshPublisherAuthority(resource, session: captured)
            guard !Task.isCancelled, generation == stamp, session.publishingSession == captured else { return }
            authority = value
        } catch { guard generation == stamp else { return }; failed = true; return }
        await loadClubNames(stamp: stamp)
    }
    /// MP lists clubs by name; one `api/club/detail` read per eligible club, as the pricing lineup does.
    private func loadClubNames(stamp: Int) async {
        guard let value = authority, value.resource.kind == .topic,
              let client = session.publisherLifecycleContext?.client else { return }
        for id in value.eligibleClubIDs.sorted() where clubNames[id] == nil {
            guard let name = try? await client.partnerName(type: "club", id: id),
                  generation == stamp, !Task.isCancelled else { continue }
            clubNames[id] = name
        }
    }
}
@MainActor struct PublisherLifecycleNavigationLink: View {
    @ObservedObject var session: AppSession
    let resource: PublishedResource
    var body: some View {
        NavigationLink("publisher.host.title") { SessionPublisherLifecycleView(session: session, resource: resource).id(session.publishingSession?.epoch) }
    }
}

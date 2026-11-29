import SwiftUI

@MainActor struct ProfileFollowListAccountEntry: View {
    @ObservedObject var session: AppSession
    var body: some View {
        NavigationLink {
            ProfileFollowListView(flow: session.makeProfileFollowListFlow(), squareReader: session.squareReader,
                actions: session.socialActionCoordinator).id(session.contentDetailRevision)
        } label: {
            Label { Text("followList.title", tableName: "ProfileFollowList") } icon: { Image(systemName: "person.2") }
        }.accessibilityIdentifier("profile.followList.entry")
    }
}

@MainActor struct ProfileFollowListView: View {
    @Environment(\.themeDomain) private var domain
    @State private var flow: ProfileFollowListFlow
    let squareReader: any SquareReading
    let actions: SocialActionCoordinator?
    @Environment(\.scenePhase) private var scenePhase
    init(flow: ProfileFollowListFlow, squareReader: any SquareReading, actions: SocialActionCoordinator? = nil) {
        _flow = State(initialValue: flow); self.squareReader = squareReader; self.actions = actions
    }
    private func followStateKey(_ isFollow: Bool) -> LocalizedStringKey {
        if !isFollow { return "followList.state.notFollowing" }
        return flow.kind == .followers ? "followList.state.mutual" : "followList.state.following"
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if !flow.isConfigured {
                    // k60 #164 F11: the page's own words plus 返回 / Back (was a bare state with no action).
                    RouteUnavailableState(identifier: "profile.followList.unavailable",
                                          title: Text("followList.unavailable", tableName: "ProfileFollowList"))
                        .listRowBackground(Color.clear)
                } else {
                    Picker(selection: Binding(get: { flow.kind }, set: { flow.selectKind($0) })) {
                        Text("followList.following", tableName: "ProfileFollowList").tag(ProfileFollowListKind.following)
                        Text("followList.followers", tableName: "ProfileFollowList").tag(ProfileFollowListKind.followers)
                    } label: { Text("followList.title", tableName: "ProfileFollowList") }
                    .cyAdaptiveSegmented().accessibilityIdentifier("profile.followList.kind")
                    Text("followList.notFriends", tableName: "ProfileFollowList").font(.footnote).foregroundStyle(.secondary)
                    if let error = flow.error {
                        SocialIssueView(error: error, retry: flow.canRetry ? { flow.retry() } : nil)
                    }
                    ForEach(flow.visibleRows) { member in
                        Button { flow.open(member) } label: {
                            HStack(spacing: 12) {
                                Group {
                                    if let avatar = member.avatar { SquareImage(source: avatar).frame(width: 48, height: 48).clipShape(Circle()) }
                                    else { E3Avatar(seed: SocialText.nonempty(member.nickname) ?? String(member.id), size: 48) }
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    if let name = SocialText.nonempty(member.nickname) { Text(verbatim: name).font(.body).fixedSize(horizontal: false, vertical: true) }
                                    else { Text("square.unknownAuthor").font(.body).fixedSize(horizontal: false, vertical: true) }
                                }
                                Spacer(minLength: 8)
                                // State text (the row itself opens the profile): check when followed, never colour alone.
                                HStack(spacing: 4) {
                                    if member.isFollow { Image(systemName: "checkmark").foregroundStyle(CYColor.successText) }
                                    Text(followStateKey(member.isFollow), tableName: "ProfileFollowList")
                                }
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            }.foregroundStyle(.primary)
                        }.disabled(flow.loading || flow.error != nil)
                        .id(member.id)
                        .accessibilityIdentifier("profile.followList.member.\(member.id)")
                    }
                    if flow.loading && flow.visibleRows.isEmpty {
                        // k60 #164 (P42): the first read is the list's own row skeleton.
                        CYSkeleton(variant: .row, label: "social.loading")
                            .accessibilityIdentifier("profile.followList.loading")
                            .listRowBackground(Color.clear)
                    } else if flow.loading {
                        ProgressView { Text("social.loading") }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                    }
                    else if flow.hasLoaded && flow.visibleRows.isEmpty && flow.error == nil {
                        ContentUnavailableView {
                            Label {
                                Text(flow.kind == .following ? "followList.emptyFollowing" : "followList.emptyFollowers", tableName: "ProfileFollowList")
                            } icon: { Image(systemName: "person.2") }
                        }
                        .accessibilityIdentifier("profile.followList.empty").listRowBackground(Color.clear)
                    }
                    if flow.hasMore && !flow.loading && flow.error == nil {
                        // ADA 11-28 §3: the shared paging row (loads when it scrolls in, MP onReachBottom).
                        CYLoadMoreRow("square.loadMore") { flow.more() }
                            .accessibilityIdentifier("profile.followList.more")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text("followList.title", tableName: "ProfileFollowList")).navigationBarTitleDisplayMode(.inline)
            .privacySensitive().accessibilityIdentifier("profile.followList")
            .refreshable { await flow.refresh() }
            .onAppear { flow.appear(foreground: scenePhase == .active) }
            .onDisappear { flow.suspend() }
            .onChange(of: scenePhase) { _, phase in flow.setForeground(phase == .active) }
            .onChange(of: flow.returnAnchorMemberID) { _, memberID in
                guard let memberID else { return }
                proxy.scrollTo(memberID, anchor: .center)
                flow.didRestoreReturnAnchor(memberID)
            }
            .background {
                if let selection = flow.selection {
                    Color.clear.navigationDestination(item: selectionBinding(selection)) { selected in
                        ProfileFollowListMemberDestination(flow: flow, selected: selected,
                            squareReader: squareReader, actions: actions)
                            .cyPushedChrome()
                    }.id(selection.id)
                }
            }
        }
        .themeDomain(domain)
        .themeDomain(.player)
    }
    private func selectionBinding(_ selected: ProfileFollowListSelection) -> Binding<ProfileFollowListSelection?> {
        Binding(get: { flow.selection == selected ? selected : nil }, set: { value in
            if value == nil { flow.close(selected.id) }
        })
    }
}

/// Keep this reader stable while its profile is covered by the existing review/editor.
@MainActor private struct ProfileFollowListMemberDestination: View {
    let flow: ProfileFollowListFlow
    let selected: ProfileFollowListSelection
    let squareReader: any SquareReading
    let actions: SocialActionCoordinator?
    @State private var reader: ProfilePublicInfoReader?
    var body: some View {
        Group {
            if !flow.owns(selected) {
                RouteUnavailableState(identifier: "profile.followList.member.changed", title: Text("social.changed"))
            }
            else if let reader {
                ProfilePublicInfoHost(reader: reader) { currentReader in
                    SocialPublicProfileView(memberID: selected.memberID, reader: currentReader, squareReader: squareReader,
                        actions: actions, showsStartChat: false, isCurrent: { flow.owns(selected) && currentReader.isCurrent })
                }
            } else { ProgressView { Text("social.loading") } }
        }.onAppear {
            if reader == nil { reader = flow.memberReader(for: selected) }
        }
    }
}

import SwiftUI

/// Normal original CLUB channel detail -> current member-list privacy -> explicit single-person request.
@MainActor struct NativeFriendChannelSourceEntry: View {
    @Environment(\.themeDomain) private var domain
    let channels: any NativeChannelManagementIntegrationContextProviding
    let channelID: NativeChannelManagementID
    let makeFlow: (NativeChannelManagementIntegrationContext) -> NativeFriendChannelSourceFlow?
    // This fresh account-owned destination does not borrow a channel grant or carry private rows.
    var recoveryHome: (() -> AnyView)? = nil
    @State private var flow: NativeFriendChannelSourceFlow?
    @State private var generation: UInt64 = 0
    @Environment(\.scenePhase) private var phase
    var body: some View {
        Group {
            if let flow { NativeFriendChannelSourceView(source: flow).id(ObjectIdentifier(flow)) }
            else {
                ContentUnavailableView {
                    Label("d7.channelMembers.unavailable", systemImage: "person.2.slash")
                } actions: { CYStateActions {
                    Button { Task { await open() } } label: { Text("d7.friendInvite.tryAgain") }.buttonStyle(.cy(.secondary, fullWidth: false))
                } }
            }
        }.cyText(.body)
            .privacySensitive()
        // Outside the optional source subtree: closing the channel source cannot remove this link host.
        .safeAreaInset(edge: .bottom) {
            if let recoveryHome {
                NavigationLink { recoveryHome() } label: {
                    Label { Text("friend.channelRecoveryHome", tableName: "NativeFriend") } icon: { Image(systemName: "person.2") }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .padding(.horizontal)
                .accessibilityIdentifier("friend.channelRecoveryHome")
            }
        }
        .task { await open() }
        .onChange(of: phase) { _, value in if value == .active { Task { await open() } } else { close() } }
        .onDisappear { close() }
        .tint(Theme.Color.accent(in: domain))
    }
    private func close() { generation &+= 1; flow?.deactivate(); flow = nil }
    private func open() async {
        close(); let stamp = generation
        do {
            let captured = try await channels.currentChannelContext(channelID: channelID)
            guard generation == stamp, phase == .active, !Task.isCancelled, channels.contextIsCurrent(captured),
                  captured.ownerType == "CLUB", captured.serverPermissionNames.contains("VIEW_CHANNEL") else { return }
            flow = makeFlow(captured)
        } catch { }
    }
}
@MainActor private struct NativeFriendChannelSourceView: View {
    @Environment(\.themeDomain) private var domain
    let source: NativeFriendChannelSourceFlow
    @StateObject private var navigation: NativeFriendHomeNavigation
    @State private var selected: NativeFriendChannelMember?
    @State private var message = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    init(source: NativeFriendChannelSourceFlow) { self.source = source; _navigation = StateObject(wrappedValue: NativeFriendHomeNavigation(source.friend)) }
    private var friend: NativeFriendFlow { navigation.flow }
    var body: some View {
        List {
            Section {
                if (source.busy || friend.busy) && source.members.isEmpty {
                    CYSkeleton(variant: .row, label: "cy.state.loading")
                        .listRowBackground(Color.clear)
                } else if source.busy || friend.busy { CYLoadingState() }
                if source.unavailable && source.isCurrent {
                    CYStateLayout(kind: .failure, title: Text("d7.channelMembers.loadFailure"),
                                  primary: (title: "action.retry", action: { Task { await source.refresh() } }),
                                  primaryIdentifier: "friend.channelSource.retry")
                        .listRowBackground(Color.clear)
                }
                if !source.isCurrent {
                    CYStateLayout(kind: .generic, title: Text("d7.friendInvite.expired"),
                                  primary: (title: "action.back", action: { dismiss() }),
                                  primaryIdentifier: "friend.channelSource.back")
                        .listRowBackground(Color.clear)
                }
                if friend.pending != nil {
                    Text("friend.unknown", tableName: "NativeFriend")
                    Button { Task { await source.recover() } } label: { Text("friend.recover", tableName: "NativeFriend") }.disabled(!friend.canRecover || !source.isCurrent)
                }
                if let issue = friend.issue { Text(LocalizedStringKey(issue), tableName: "NativeFriend") }
                if let review = friend.lastReview { Text(LocalizedStringKey("friend.review." + review.state.rawValue), tableName: "NativeFriend").cyText(.label) }
                if let relation = friend.relationship, relation.state == .friend { Text("d7.channelMembers.nowFriends") }
            }
            Section {
                ForEach(source.members) { row in
                    HStack(spacing: Theme.Space.s3) {
                        Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(.secondary).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Space.s1) {
                            Text(verbatim: row.displayName).fixedSize(horizontal: false, vertical: true)
                            if row.friendRemark != nil { Text(verbatim: row.nickname).cyText(.label).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        switch row.state {
                        case .friend: Text("friend.friends", tableName: "NativeFriend").foregroundStyle(.secondary)
                        case .pendingOutgoing: Text("d7.channelMembers.requested").foregroundStyle(.secondary)
                        case .pendingIncoming:
                            if row.actionAvailable {
                                Button { selected = row; message = ""; Task { await source.prepareAccept(row) } } label: { Text("friend.accept", tableName: "NativeFriend") }
                                    .buttonStyle(.cy(.text, fullWidth: false)).disabled(!friend.canWrite)
                            }
                        case .none:
                            if row.actionAvailable {
                                Button {
                                    selected = row
                                    // Sent as the request text, so it keeps the original wording; the player can edit it before review.
                                    let channelName = String(String.UnicodeScalarView(source.channelName.unicodeScalars.prefix(36)))
                                    message = appLocalized("d7.channelMembers.metIn \(channelName)", locale: locale)
                                } label: { Text("d7.channelMembers.add") }
                                    .buttonStyle(.cy(.text, fullWidth: false)).disabled(!friend.canWrite)
                            }
                        }
                    }
                }
                if source.canReadMore { CYLoadMoreRow("d7.friendInvite.loadMore", isLoading: source.busy) { Task { await source.reload(more: true) } } }
            }
            if let selected, source.members.contains(selected), selected.state == .none, selected.actionAvailable {
                Section {
                    TextField("d7.channelMembers.message", text: $message, axis: .vertical)
                    Button { source.prepareRequest(selected, message: message) } label: { Text("d7.channelMembers.next") }
                        .disabled(!friend.canWrite || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || message.unicodeScalars.count > 60)
                    Button { self.selected = nil; message = ""; friend.cancelReview() } label: { Text("d7.friendInvite.cancel") }
                } header: { Text("d7.channelMembers.requestTo \(selected.displayName)") }
            }
        }
        .listStyle(.insetGrouped)
        .nativeChannelScreen()
        .appNavigationTitle("d7.channelMembers.title").navigationBarTitleDisplayMode(.inline).privacySensitive()
        .refreshable {
            guard !source.busy, source.isCurrent else { return }
            selected = nil; message = ""; friend.cancelReview(); await source.refresh()
        }
        .task { await source.activate() }
        .onDisappear { selected = nil; message = ""; source.deactivate() }
        .onChange(of: source.isCurrent) { _, current in if !current { selected = nil; message = ""; friend.cancelReview() } }
        .cySheet(isPresented: Binding(get: { source.isCurrent && friend.actionReview != nil }, set: { if !$0 { friend.cancelReview() } })) {
            if let review = friend.actionReview {
                NavigationStack {
                    // Liquid Dark (std-refs): one grouped dark card on the canvas instead of a default Form.
                    ScrollView {
                        CYGroupedCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                Text(verbatim: (selected?.displayName).flatMap { $0.isEmpty ? nil : $0 } ?? "—").cyText(.sectionTitle)
                                if review.command.source != nil {
                                    if !source.channelName.isEmpty {
                                        LabeledContent { Text(verbatim: source.channelName) } label: { Text("d7.channelMembers.via") }
                                    }
                                    Text(verbatim: review.command.message)
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CYDS.Liquid.cardPadding)
                            .padding(.vertical, CYDS.Space.x2)
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x4)
                    }
                    .nativeChannelScreen()
                    .navigationTitle(Text(LocalizedStringKey("friend.confirm." + review.command.action.rawValue), tableName: "NativeFriend"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { friend.cancelReview() } label: { Text("d7.friendInvite.cancel") }
                        }
                    }
                    .questifyBottomAction {
                        Button { Task { await source.confirm(); selected = nil; message = "" } } label: { Text("d7.friendInvite.confirm") }
                            .disabled(!source.isCurrent || !friend.canWrite)
                    }
                }
                .privacySensitive()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
        .tint(Theme.Color.accent(in: domain))
    }
}

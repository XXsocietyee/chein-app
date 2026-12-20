import SwiftUI

/// Wrap the EXISTING normal channel history/composer. It never creates a conversation,
/// send client, grant, URLSession or an independent message list.
@MainActor struct NativeChannelMessageEntry<Content: View>: View {
    @State var coordinator: NativeChannelMessageCoordinator
    @ViewBuilder let originalContent: () -> Content
    var locateOriginalMessage: ((NativeChannelMessageID) -> Void)?
    /// Extra host actions; with any present, pins join them in the … menu.
    var moreActions: AnyView? = nil
    @State private var showingPins = false
    @State private var showingSearch = false
    @State private var pendingLocation:NativeChannelMessageID?
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(spacing: Theme.Space.s2) {
            if coordinator.isCurrent && coordinator.client.allows(.mutations) {
                // ConversationHost filters payloads with canDisplay until the same-response
                // metadata is ready; keep the ORIGINAL failed-read recovery controls reachable.
                if !coordinator.historyReady {
                    CYSkeleton(variant: .conversation, labelText: Text("source.required", tableName: "NativeChannelMessage"))
                        .padding(.horizontal, Theme.Space.pageX)
                }
                originalContent()
            }
            else if !coordinator.isCurrent {
                // Not yet activated (first frame) or retired while backgrounded.
                CYSkeleton(variant: .conversation, labelText: Text("source.required", tableName: "NativeChannelMessage"))
                    .padding(.horizontal, Theme.Space.pageX)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            else {
                RouteUnavailableState(identifier: "channel.chat.unavailable", title: Text("d7.channelChat.unavailable"))
            }
            NativeChannelMessageRecoveryView(coordinator: coordinator)
        }
        .toolbar {
            // At most two actions: search, then pins (or a … menu once the host adds more).
            ToolbarItemGroup(placement: .topBarTrailing) {
                if coordinator.isCurrent && coordinator.client.offers(.search) {
                    Button { showingSearch = true } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel(Text("search.title", tableName: "NativeChannelMessage"))
                }
                let showsPins = coordinator.isCurrent && coordinator.client.offers(.pins)
                if let moreActions {
                    Menu {
                        if showsPins {
                            Button { showingPins = true } label: { Label { Text("pins.title", tableName: "NativeChannelMessage") } icon: { Image(systemName: "pin") } }
                        }
                        moreActions
                    } label: { Label("im.chat.more", systemImage: "ellipsis") }
                } else if showsPins {
                    Button { showingPins = true } label: { Image(systemName: "pin") }
                        .accessibilityLabel(Text("pins.title", tableName: "NativeChannelMessage"))
                }
            }
        }
        .cySheet(isPresented: $showingPins,onDismiss:finishLocation) {
            NavigationStack { NativeChannelMessagePinsView(coordinator: coordinator, locateOriginal: {pendingLocation=$0;showingPins=false}) }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .cySheet(isPresented: $showingSearch,onDismiss:finishLocation) {
            NavigationStack { NativeChannelMessageSearchView(model: coordinator.search, locateOriginal: {pendingLocation=$0;showingSearch=false}) }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .task { await coordinator.activate() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                if coordinator.isCurrent && coordinator.historyReady {
                    do { try await coordinator.synchronizeMutations() }
                    catch { if !coordinator.client.allows(.mutations) { coordinator.retire(); return } }
                }
                do { try await Task.sleep(nanoseconds: 8_000_000_000) } catch { return }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await coordinator.activate() } } else { coordinator.retire() }
        }
        .onChange(of: coordinator.client.identity) { _, _ in coordinator.retire() }
        // Navigation to the original message detail keeps its current source visible.
        // View-task cancellation stops foreground polling; scene/identity changes retire dispatches.
        .onDisappear { coordinator.search.retire(); coordinator.pins.retire() }
        .nativeChannelScreen()
        .privacySensitive()
    }
    private func finishLocation(){guard let id=pendingLocation else{return};pendingLocation=nil;if coordinator.isCurrent{locateOriginalMessage?(id)}}
}

@MainActor struct NativeChannelMessageRecoveryView: View {
    @Environment(\.locale) private var locale
    private var copy: NativeChannelPinLocalization { .init(locale: locale) }
    @Environment(\.themeDomain) private var domain
    @Bindable var coordinator: NativeChannelMessageCoordinator
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s2) {
            switch coordinator.state {
            case .saving, .dispatching, .checking: ProgressView()
            case .unknown:
                Text("request.unknown", tableName: "NativeChannelMessage").nativeChannelNotice(systemImage: "clock")
                Button { Task { await coordinator.recover() } } label: { Text("request.lookup", tableName: "NativeChannelMessage") }
            case .rejected(let code):
                Text("request.rejected", tableName: "NativeChannelMessage")
                if let message = coordinator.lastFailure?.message, !message.isEmpty { Text(verbatim: message).cyText(.bodyCompact).foregroundStyle(.secondary) }
                if code == "MESSAGE_VERSION_CONFLICT" { Text("message.changed", tableName: "NativeChannelMessage").cyText(.bodyCompact).foregroundStyle(.secondary) }
                Button { coordinator.acknowledgeRejected() } label: { Text("request.keepDraft", tableName: "NativeChannelMessage") }
            case .persistenceFailed: Text("request.storage", tableName: "NativeChannelMessage")
            case .applied: Text("d7.channelChat.changeSaved")
            case .accessClosed: Text("access.closed", tableName: "NativeChannelMessage")
            case .idle: EmptyView()
            }
            if coordinator.isCurrent, let pending = coordinator.original,
               pending.operation == .pin || pending.operation == .unpin {
                Label { Text(verbatim: copy.format("p23.pending", pending.requestID, copy.operation(pending.operation), pending.messageID?.rawValue ?? "—")) } icon: { Image(systemName: "clock") }
                    .fixedSize(horizontal: false, vertical: true)
            }
            if coordinator.isCurrent, coordinator.original == nil, let readback = coordinator.pins.appliedReadback {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: copy.format("p23.applied", copy.operation(readback.operation)))
                    Group {
                        switch readback.state {
                        case .reading: Text(copy.text("p23.current.reading"))
                        case .matches: Text(copy.text("p23.current.matches"))
                        case .differs: Text(copy.text("p23.current.differs"))
                        case .failed: Text(copy.text("p23.current.failed"))
                        }
                    }.cyText(.bodyCompact).foregroundStyle(.secondary)
                    Button(copy.text("p23.current.refresh")) { Task { await coordinator.pins.refreshAppliedReadback() } }
                        .disabled(coordinator.busy || readback.state == .reading)
                }.accessibilityIdentifier("ncm47.pin.receiptAndCurrentList")
            }
            NativeChannelMessageEditRecallRecoveryView(coordinator: coordinator)
            if coordinator.historyRefreshFailed {
                Button { Task { await coordinator.refreshHistory() } } label: { Text("history.retry", tableName: "NativeChannelMessage") }
            }
        }.padding(.horizontal, Theme.Space.pageX)
            .cyText(.bodyCompact)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("ncm47.recovery")
    }
}

extension NativeChannelMessageAccess {
    /// An entry is offered only when the access grants it and the backend serves its route; `.missing` routes stay hidden.
    func offers(_ capability: NativeChannelMessageCapability) -> Bool {
        guard allows(capability) else { return false }
        let path: String
        switch capability {
        case .search: path = "api/im/search"
        case .pins: path = "api/im/pins"
        case .mutate(.edit): path = "api/im/message/edit"
        case .mutate(.recall): path = "api/im/message/recall"
        case .mutate(.pin): path = "api/im/pin"
        case .mutate(.unpin): path = "api/im/unpin"
        case .mutate(.sort): path = "api/im/pins/sort"
        default: return true
        }
        return ChinaReviewedRouteCapability.mark(for: path) == .liveInProduction
    }
}

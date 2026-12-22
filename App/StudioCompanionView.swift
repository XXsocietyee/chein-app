#if DEBUG
import SwiftUI
import CheinDesign
import MapKit

@MainActor struct StudioCompanionEntry: View {
    let api: StudioRemoteAPI
    let team: Int
    let room: StudioChannelState
    let current: () -> Bool
    @Environment(\.scenePhase) private var phase
    @State private var selected: Int?
    @State private var expanded = false

    var body: some View {
        if let mine = room.mySlot, let peers = room.peers, let muted = room.mutedSlots {
            let available = peers.filter { $0.slot != mine && !muted.contains($0.slot) }
            if !available.isEmpty && phase == .active && current() {
                DisclosureGroup("本局搭档 · TEST", isExpanded: $expanded) {
                    if expanded {
                        ForEach(available, id: \.slot) { peer in
                            Button(selected == peer.slot ? "收起 \(peer.slot) 号席" : "查看 \(peer.slot) 号席邀请") {
                                selected = selected == peer.slot ? nil : peer.slot
                            }.buttonStyle(.cheinSecondary)
                            if selected == peer.slot {
                                StudioCompanionPanel(api: api, team: team, room: room.roomId, mine: mine,
                                                     peer: peer, current: current)
                                    .id("\(room.roomId)-\(mine)-\(peer.slot)")
                            }
                        }
                    }
                }
            }
        }
    }
}

@MainActor private struct StudioCompanionPanel: View {
    let api: StudioRemoteAPI
    let team: Int
    let room: UUID
    let mine: Int
    let peer: StudioChannelState.Peer
    let current: () -> Bool
    @Environment(\.scenePhase) private var phase
    @State private var view: StudioCompanionState?
    @State private var mutation: Task<Void, Never>?
    @State private var expiry: Task<Void, Never>?
    @State private var generation = UUID()
    @State private var failed = false

    private var active: Bool { phase == .active && current() && api.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if active, let view {
                Text("三项邀请分别确认，仅对该席位和本局有效。拒绝或撤回后本局关闭该项。").font(.footnote)
                control("再搭档", .again, view, detail: "双方表达再合作的意愿，不会加好友或自动开局。")
                control("互认本局角色", .role, view, detail: "双方确认当前 A、B 分工，不读取档案或更改身份。")
                if let role = view.peerRole { Text("已互认 · 对方本局角色 \(role)") }
                control("临时分享区域", .area, view, detail: "双方同意后，才能手动选择并发送一个约 500 米的区域。两分钟内自动失效，不读取定位。")
                if view.area == .mutual {
                    StudioCompanionMap(state: view) { cell in act(view, .area, .mark, cell) }
                        .id(view.scope)
                }
            } else if failed {
                Text("搭档状态未确认。请刷新后再操作，未确认的撤回也需要核对。")
                Button("重新核对") { failed = false; generation = UUID() }
            } else {
                ProgressView()
            }
        }
        .privacySensitive()
        .buttonStyle(.cheinSecondary)
        .disabled(mutation != nil)
        .task(id: generation) {
            let stamp = generation
            while active && !Task.isCancelled && stamp == generation && !failed {
                if mutation == nil { await refresh(stamp) }
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
            }
        }
        .onDisappear {
            generation = UUID()
            mutation?.cancel()
            mutation = nil
            expiry?.cancel()
            view = nil
        }
    }

    @ViewBuilder private func control(_ label: String, _ feature: StudioCompanionRoute.Feature,
                                      _ state: StudioCompanionState, detail: String) -> some View {
        Text(label).font(.headline)
        Text(detail).font(.footnote)
        switch state.status(feature) {
        case .none:
            Button("邀请对方\(label)") { act(state, feature, .offer) }
        case .sent:
            Button("等待回应 · 撤回\(label)") { act(state, feature, .withdraw) }
        case .received:
            Button("同意\(label)") { act(state, feature, .accept) }
            Button("拒绝\(label)", role: .destructive) { act(state, feature, .decline) }
        case .mutual:
            Button("双方已同意 · 撤回\(label)", role: .destructive) { act(state, feature, .withdraw) }
        case .closed:
            Text("本局已关闭")
        }
    }

    private func act(_ state: StudioCompanionState, _ feature: StudioCompanionRoute.Feature,
                     _ action: StudioCompanionRoute.Action, _ cell: StudioCompanionCell? = nil) {
        guard active, mutation == nil, state == view else { return }
        let route = StudioCompanionRoute.act(.init(teamId: team, roomId: room, slot: peer.slot, scope: state.scope,
                                                 expectedRevision: state.revision, feature: feature, action: action, cell: cell))
        let stamp = UUID()
        generation = stamp
        view = nil
        expiry?.cancel()
        mutation = Task { @MainActor in
            defer { if stamp == generation { mutation = nil } }
            do {
                let receipt = try await api.companion(route)
                guard receipt.matches(route, mine: mine, expectedRole: peer.role) else { throw APIError.invalidRequest }
                await refresh(stamp, minimum: receipt)
            } catch {
                if !Task.isCancelled, stamp == generation { failed = true }
            }
        }
    }

    private func refresh(_ stamp: UUID, minimum: StudioCompanionState? = nil) async {
        guard active, !Task.isCancelled, stamp == generation else { return }
        let route = StudioCompanionRoute.state(team, room, peer.slot)
        let start = ContinuousClock().now
        do {
            let next = try await api.companion(route)
            guard active, !Task.isCancelled, stamp == generation else { return }
            guard next.matches(route, mine: mine, expectedRole: peer.role),
                  minimum.map({ next.scope == $0.scope && next.revision >= $0.revision }) ?? true else {
                throw APIError.invalidRequest
            }
            let lifetime = min(7, next.secondsLeft > 0 ? next.secondsLeft : 7)
            let deadline = start.advanced(by: .seconds(lifetime))
            guard deadline > ContinuousClock().now else { throw APIError.invalidRequest }
            view = next
            failed = false
            expiry?.cancel()
            expiry = Task { @MainActor in
                do { try await ContinuousClock().sleep(until: deadline) } catch { return }
                guard !Task.isCancelled, stamp == generation else { return }
                view = nil
            }
        } catch {
            guard !Task.isCancelled, stamp == generation else { return }
            view = nil
            failed = true
        }
    }
}

@MainActor private struct StudioCompanionMap: View {
    let state: StudioCompanionState
    let send: (StudioCompanionCell) -> Void
    @State private var selection: StudioCompanionCell?
    @State private var position: MapCameraPosition = .region(.init(
        center: .init(latitude: 34, longitude: 105), span: .init(latitudeDelta: 42, longitudeDelta: 60)
    ))

    var body: some View {
        VStack(alignment: .leading) {
            Text("本次共享剩余约 \(state.secondsLeft) 秒。蓝色为自己，橙色为搭档。请勿选择住址等私密区域。")
                .font(.footnote)
            MapReader { proxy in
                Map(position: $position, interactionModes: [.pan, .zoom]) {
                    if let mine = (state.myArea ?? selection)?.center {
                        MapCircle(center: mine, radius: 390).foregroundStyle(CheinColor.accent.opacity(0.35))
                    }
                    if let peer = state.peerArea?.center {
                        MapCircle(center: peer, radius: 390).foregroundStyle(Color.orange.opacity(0.4))
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .onTapGesture(coordinateSpace: .local) { point in // native-ok: tap position is game input on a drawing surface (city-play port)
                    guard state.myArea == nil, let cursor = proxy.convert(point, from: .local),
                          let cell = StudioCompanionCell(cursor: cursor) else { return }
                    selection = cell
                    focus(cell)
                }
            }.frame(height: 240)
            if let peer = state.peerArea {
                Button("查看搭档选区") { focus(peer) }
            }
            if let mine = state.myArea {
                Button("查看我的选区") { focus(mine) }
            } else if let selection {
                Button("确认发送所选区域给 \(state.slot) 号席") { send(selection) }
                Button("取消选择") { self.selection = nil }
            } else { Text("在地图上放大并点选区域，确认后才发送。") }
        }
    }

    private func focus(_ cell: StudioCompanionCell) {
        if let center = cell.center {
            position = .region(.init(center: center, latitudinalMeters: 1800, longitudinalMeters: 1800))
        }
    }
}
#endif

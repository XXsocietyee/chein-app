import SwiftUI

/// Native r2 stop arrival unlock (spec §6 "Arrival unlock"): a medium sheet over the map with the store, the
/// unlock rule and one prominent 我已到达. The write is the existing `PlayArrivalService.arrive` (one when-in-use
/// fix, `PlayArrivalPolicy` radius, `/api/play/arrive` through the coordinator); an unknown result re-reads and is
/// never re-sent. Feedback stays in the sheet: a too-far result is a footer line, success is a sealed label plus
/// `.sensoryFeedback(.success)`.
@MainActor struct NativeFreeExploreArrivalSheet: View {
    @Bindable var model: PlayExperienceCoordinator
    @Bindable var arrival: PlayArrivalService
    let nodeID: Int
    let onOpenStore: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var node: PlayNode? {
        guard model.gameplayMode == .freeExploration else { return nil }
        return model.snapshot?.visibleNodes.first { $0.id == nodeID }
    }

    var body: some View {
        NavigationStack {
            List {
                if let node, let snapshot = model.snapshot {
                    Section {
                        LabeledContent {
                            Text(LocalizedStringKey(FreeExplorationPresentation.state(of: node, in: snapshot).titleKey))
                        } label: {
                            FreeExplorationStoreName(name: node.name).font(.headline)
                        }
                        if node.addressHidden != true, let address = node.address, !address.isEmpty {
                            Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                        }
                        if let hours = node.businessTime, !hours.isEmpty {
                            LabeledContent("play.businessTime") { Text(verbatim: hours) }
                        }
                    } header: {
                        if arrival.phase == .succeeded {
                            Label("nativeR2.freeExplore.arrival.unlocked", systemImage: "checkmark.seal.fill")
                                .nativeR2BounceOnAppear()
                        } else {
                            Label("playFree.story.locked", systemImage: "lock.fill")
                                .accessibilityLabel(Text("playFree.story.locked.a11y"))
                        }
                    } footer: {
                        rule(node)
                    }
                    if let hook = node.cardHookLong, !hook.isEmpty {
                        Section { Text(verbatim: hook) }
                    }
                    statusSection
                } else if model.phase == .loading || model.phase == .submitting {
                    CYSkeleton(variant: .detail, label: "playx.loading")
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("nativeR2.freeExplore.arrival.loading")
                } else {
                    CYEmptyState(systemImage: "storefront", "playFree.store.unavailable").listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            // std-refs 12-10 Liquid Dark: black canvas with the ambient glow behind the grouped rows.
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text("nativeR2.freeExplore.arrival.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("nativeR2.freeExplore.close") { dismiss() }
                }
            }
            .cyBottomCTA {
                if node != nil {
                    actions
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CYDS.Tone.bg)
        .sensoryFeedback(.success, trigger: arrival.phase == .succeeded, condition: CYHapticTransition.isOn)
        .accessibilityIdentifier("nativeR2.freeExplore.arrival")
    }

    /// The same rule copy as `FreeExplorationLockCard`.
    @ViewBuilder private func rule(_ node: PlayNode) -> some View {
        if node.visitCheck == .scan {
            Text("playFree.story.scanUnlock")
        } else if node.visitCheck == .online {
            Text("playFree.story.unlock.scan")
        } else {
            Text("playFree.story.unlock.gps \(PlayArrivalPolicy.visitRadiusMeters(configured: node.visitRadius))")
        }
    }

    @ViewBuilder private var statusSection: some View {
        switch arrival.phase {
        case .idle:
            EmptyView()
        case .locating:
            Section { ProgressView("playArrival.locating") }
        case .submitting:
            Section { ProgressView("playArrival.submitting") }
        case .succeeded:
            Section { Label("playArrival.succeeded", systemImage: "checkmark.circle.fill").foregroundStyle(CYColor.successText) }
        case .rejected(let rejection):
            Section {
                if let message = rejection.message, !message.isEmpty {
                    Label { Text(verbatim: message) } icon: { Image(systemName: "exclamationmark.triangle") }
                } else {
                    Label(LocalizedStringKey(rejection.reason.localizationKey), systemImage: "exclamationmark.triangle")
                }
            } footer: {
                if let distance = rejection.distanceMeters { Text("playArrival.distance \(distance)") }
            }
        case .unknown:
            Section {
                Label("playArrival.unknown", systemImage: "questionmark.circle")
                Button("playArrival.reread") { Task { await arrival.reread() } }
            }
        case .unavailable:
            Section { Label("playArrival.unavailable", systemImage: "nosign") }
        case .locationUnavailable:
            Section {
                Label("playArrival.location.unavailable", systemImage: "location.slash")
            } footer: {
                Text("nativeR2.freeExplore.arrival.scanInstead")
            }
        }
    }

    /// The one white primary (std-refs §5): 我已到达 while an arrival is offered, otherwise open the store page
    /// (after success, and for scan / online unlocks and stores that need no arrival). Spinner while the write runs.
    @ViewBuilder private var actions: some View {
        let arriving = arrival.phase != .succeeded && arrival.offer(for: nodeID) != nil
        Button {
            if arriving {
                let context = model.interactionContext
                Task { await arrival.arrive(nodeID: nodeID, context: context) }
            } else {
                dismiss(); onOpenStore()
            }
        } label: {
            if arriving {
                Label("playArrival.action", systemImage: "location.fill")
            } else {
                Text("nativeR2.freeExplore.map.open")
            }
        }
        .buttonStyle(.cy(.primary, fullWidth: true, isLoading: arriving && arrival.isBusy))
        .disabled(arriving && (arrival.isBusy || arrival.phase == .unknown))
        .accessibilityIdentifier(arriving ? "playArrival.action" : "nativeR2.freeExplore.arrival.open")
    }
}

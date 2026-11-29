import SwiftUI

struct FreeExploreBundleReadProvider {
    let revision: UUID
    let available: @MainActor () -> Bool
    let make: @MainActor (ProfileOrder, Int, any ProfileReading) -> FreeExploreBundleReadHost?
}
private struct FreeExploreBundleProviderKey: EnvironmentKey {
    static let defaultValue: FreeExploreBundleReadProvider? = nil
}
extension EnvironmentValues {
    var freeExploreBundleReadProvider: FreeExploreBundleReadProvider? {
        get { self[FreeExploreBundleProviderKey.self] }
        set { self[FreeExploreBundleProviderKey.self] = newValue }
    }
}

@MainActor struct FreeExploreBundleReadEntry: View {
    let order: ProfileOrder
    let requestedID: Int
    let origin: any ProfileReading
    @Environment(\.freeExploreBundleReadProvider) private var provider
    @State private var host: FreeExploreBundleReadHost?
    @State private var presented = false
    @State private var visible = false
    var body: some View {
        Group {
            if provider?.available() == true, origin.isConfigured,
               order.id == requestedID, order.memberID == origin.identity?.accountID {
                Section {
                    Button {
                        guard visible, !presented, let provider, provider.available(),
                              let created = provider.make(order, requestedID, origin) else { return }
                        host = created; presented = true
                    } label: { Text("title", tableName: "FreeExploreBundleLaunch") }
                    .accessibilityIdentifier("freeBundle.open")
                }
            }
        }
        .onAppear { visible = true }
        .onDisappear { visible = false } // a push is NOT retirement
        .onChange(of: order) { _, _ in retire() }
        .onChange(of: requestedID) { _, _ in retire() }
        .onChange(of: origin.identity) { _, _ in retire() }
        .onChange(of: origin.isConfigured) { _, _ in retire() }
        .onChange(of: ObjectIdentifier(origin)) { _, _ in retire() }
        .onChange(of: provider?.revision) { _, _ in retire() }
        .onChange(of: provider?.available() == true) { _, available in if !available { retire() } }
        .onChange(of: presented) { _, value in if !value { retire() } }
        .navigationDestination(isPresented: $presented) {
            if let host { FreeExploreBundleReadDestination(host: host) }
        }
    }
    private func retire() { host?.retire(); host = nil; presented = false }
}

@MainActor private struct FreeExploreBundleReadDestination: View {
    @Bindable var host: FreeExploreBundleReadHost
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Group {
            if !host.current {
                CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "stale", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "freeExploreBundle.read.stale")
            }
            else if let model = host.model { FreeExploreBundleLaunchView(model: model, host: host) }
            else if host.busy { FreeExploreBundleLoadingSkeleton() }
            else if host.legacy {
                CYEmptyState(systemImage: "ticket", "legacy", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "freeExploreBundle.read.legacy")
            }
            else if host.failed {
                CYEmptyState(systemImage: "exclamationmark.triangle", "error", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "freeExploreBundle.read.error", actionTitle: "recover",
                             actionIdentifier: "freeExploreBundle.read.recover", kind: .failure) {
                    Task { await host.load() }
                }
            }
        }
        .task { await host.load() }
        .onChange(of: host.current) { _, current in if !current { host.retire() } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { host.retire() } }
        .onDisappear { host.retire() } // MKT-7-3b action sheets present over this page and do not trigger onDisappear
    }
}

/// k60-states row 64 (P42): the bundle page loads on its own detail skeleton, top-aligned, never a centred spinner.
/// VoiceOver still reads the page's loading words.
struct FreeExploreBundleLoadingSkeleton: View {
    var body: some View {
        CYSkeleton(variant: .detail, label: "freeExploreBundle.loading")
            .padding(.horizontal, CYSpacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

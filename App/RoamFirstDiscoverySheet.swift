import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// ROAM-r11-7: where the 首次发现 options go. Nil (fixtures) keeps the walk without the card.
struct RoamDiscoverDestinations {
    /// 领优惠券 → the coupon wallet (MP `openRoamReward` → game-coupon-wallet).
    let coupons: @MainActor () -> AnyView
    /// 做微任务 → the official task list (MP `openRoamTasks`).
    let tasks: @MainActor () -> AnyView
    /// `GET /api/roam/nearby-exploreday`; nil = no candidate.
    let exploreDay: @MainActor () async -> RoamExploreDay?
    /// MP `openScene('play-activity-detail', {id})`.
    let activity: @MainActor (Int) -> AnyView
    /// MP 主题半屏 查看详情 → `pages/topic/index/index?id=`; nil hides the row.
    var topic: (@MainActor (Int) -> AnyView)? = nil
    /// MP 地点卡 开始挑战 → `pages/play/poi-challenge/index?poiId=` (city nodes only); nil hides the row.
    var challenge: (@MainActor (Int) -> AnyView)? = nil
    /// MP 地点卡 导航 (`navPaceCard` → open-address); nil hides the row.
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var mapsScope = UUID()
}

private struct RoamDiscoverDestinationsKey: EnvironmentKey {
    static let defaultValue: RoamDiscoverDestinations? = nil
}

extension EnvironmentValues {
    var roamDiscoverDestinations: RoamDiscoverDestinations? {
        get { self[RoamDiscoverDestinationsKey.self] }
        set { self[RoamDiscoverDestinationsKey.self] = newValue }
    }
}

/// MP 首次发现商家 sheet (`pages/roam/index.wxml:960-990`, index.js:4643-4733): 选一份见面礼 — 领优惠券, 做微任务 and,
/// when the server recommends one, the nearby explore day; 先继续走 closes it.
@MainActor struct RoamFirstDiscoverySheet: View {
    let place: RoamPlace
    let destinations: RoamDiscoverDestinations
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analyticsEventClient) private var analytics
    @State private var exploreDay: RoamExploreDay?

    var body: some View {
        NavigationStack {
            List {
                // mp-roam r3: MP `dr-content` order is cover (`poi.imgUrl`) → name → 选一份见面礼; the cover shows only
                // when the shop has a safe https image (no grey placeholder slab).
                if let cover = place.coverImage, QuestifyCardArtwork.safeURL(cover) != nil {
                    Section {
                        RoamEntryCover(source: cover)
                            .frame(height: 160)
                            .listRowInsets(EdgeInsets())
                    }
                    .accessibilityIdentifier("roam.discover.cover")
                }
                Section {
                    Text(verbatim: place.name).font(.title3.weight(.semibold))
                    Text("roam.discover.pick").foregroundStyle(.secondary)
                }
                Section {
                    NavigationLink { destinations.coupons() } label: {
                        Label { VStack(alignment: .leading) { Text("roam.discover.coupon"); Text("roam.discover.couponHint").font(.footnote).foregroundStyle(.secondary) } }
                            icon: { Image(systemName: "ticket") }
                    }
                    .simultaneousGesture(TapGesture().onEnded { trackDiscoverReward() })
                    .accessibilityIdentifier("roam.discover.coupon")
                    NavigationLink { destinations.tasks() } label: {
                        Label { VStack(alignment: .leading) { Text("roam.discover.task"); Text("roam.discover.taskHint").font(.footnote).foregroundStyle(.secondary) } }
                            icon: { Image(systemName: "flag") }
                    }
                    .simultaneousGesture(TapGesture().onEnded { trackDiscoverReward() })
                    .accessibilityIdentifier("roam.discover.task")
                    if let exploreDay {
                        NavigationLink { destinations.activity(exploreDay.id) } label: {
                            Label { VStack(alignment: .leading) {
                                if exploreDay.title.isEmpty {
                                    Text("roam.discover.exploreDayFallback")
                                } else {
                                    Text(verbatim: exploreDay.title)
                                }
                                Text("roam.discover.exploreDayHint \(exploreDay.distanceM ?? 0)").font(.footnote).foregroundStyle(.secondary)
                            } } icon: { Image(systemName: "point.topleft.down.to.point.bottomright.curvepath") }
                        }
                        .simultaneousGesture(TapGesture().onEnded { trackExploreDayClick(exploreDay.id) })
                        .onAppear { trackExploreDayShown(exploreDay.id) }
                        .accessibilityIdentifier("roam.discover.exploreDay")
                    }
                }
                Section {
                    Button("roam.discover.skip") { dismiss() }
                        .accessibilityIdentifier("roam.discover.skip")
                }
            }
            .navigationTitle(Text("roam.discover.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task { exploreDay = await destinations.exploreDay() }
    }

    /// `roam_discover_reward_click`. Place id only: no shop name, address, or street.
    private func trackDiscoverReward() {
        MiniProgramAnalytics.track(analytics, "roam_discover_reward_click", bizType: "roam",
            bizID: MiniProgramAnalytics.bizID(place.id), pagePath: "/pages/roam/index")
    }

    /// `roam_exploreday_reco_shown` once per activity id. No title and no meeting point.
    private func trackExploreDayShown(_ activityID: Int) {
        MiniProgramAnalytics.track(analytics, "roam_exploreday_reco_shown", bizType: "roam",
            bizID: MiniProgramAnalytics.bizID(activityID), pagePath: "/pages/roam/index",
            idempotencyKey: "roam_exploreday_reco_shown_\(activityID)")
    }

    /// `roam_exploreday_reco_click`. Activity id only.
    private func trackExploreDayClick(_ activityID: Int) {
        MiniProgramAnalytics.track(analytics, "roam_exploreday_reco_click", bizType: "roam",
            bizID: MiniProgramAnalytics.bizID(activityID), pagePath: "/pages/roam/index")
    }
}

extension AppSession {
    /// ROAM-r11-7: destinations for the 首次发现 card.
    var roamDiscoverDestinations: RoamDiscoverDestinations {
        RoamDiscoverDestinations(
            coupons: { [weak self] in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(AccountCollectionCouponsView(reader: self.accountCollectionReader))
            },
            tasks: { [weak self] in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(RoamOfficialTasksView(roamReader: self.roamExperienceReader, reader: self.officialEventReader,
                                                      actions: self.officialActionCoordinator))
            },
            exploreDay: { [weak self] in
                guard let self else { return nil }
                return try? await self.roamReader.roamExploreDay()
            },
            activity: { [weak self] id in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(MPReviewedPageScreen(page: "pages/activity/detail/index", query: ["id": String(id)]).environmentObject(self))
            },
            topic: { [weak self] id in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(MPReviewedPageScreen(page: "pages/topic/index/index", query: ["id": String(id)]).environmentObject(self))
            },
            challenge: { [weak self] id in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(MPReviewedPageScreen(page: "pages/play/poi-challenge/index", query: ["poiId": String(id)]).environmentObject(self))
            },
            makeExternalMaps: platformConsumers.mapsFactory,
            mapsScope: platformConsumers.scope)
    }
}

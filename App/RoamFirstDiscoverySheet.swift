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

/// MP 首次发现商家 sheet (`pages/roam/index.wxml` 首次发现, `index.js` `_finishVisit` / `closeDiscoverReward`):
/// cover → name → 选一份见面礼 → 领优惠券, 做微任务, and, when the visit was recorded, the nearby explore day.
/// 先继续走 closes it. The cover shows only for a safe https image.
@MainActor struct RoamFirstDiscoverySheet: View {
    let place: RoamPlace
    let destinations: RoamDiscoverDestinations
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analyticsEventClient) private var analytics
    @State private var exploreDay: RoamExploreDay?

    var body: some View {
        NavigationStack {
            // Base `.psheet` grows with its content (capped). Half and full stay so a pushed wallet or task page has room.
            CYSheet("roam.discover.title", detents: [.half, .full]) {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if let cover = place.coverImage, QuestifyCardArtwork.safeURL(cover) != nil {
                        RoamEntryCover(source: cover)
                            .frame(height: 160)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                            .accessibilityIdentifier("roam.discover.cover")
                    }
                    Text(verbatim: place.name)
                        .cyText(.pageTitle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    Text("roam.discover.pick")
                        .cyText(.label)
                        .foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        NavigationLink { destinations.coupons() } label: {
                            option(title: Text("roam.discover.coupon"), hint: Text("roam.discover.couponHint"), systemImage: "ticket")
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded { trackDiscoverReward() })
                        .accessibilityIdentifier("roam.discover.coupon")
                        NavigationLink { destinations.tasks() } label: {
                            option(title: Text("roam.discover.task"), hint: Text("roam.discover.taskHint"), systemImage: "flag")
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded { trackDiscoverReward() })
                        .accessibilityIdentifier("roam.discover.task")
                        if let exploreDay {
                            NavigationLink { destinations.activity(exploreDay.id) } label: {
                                option(
                                    title: exploreDay.title.isEmpty ? Text("roam.discover.exploreDayFallback") : Text(verbatim: exploreDay.title),
                                    hint: Text("roam.discover.exploreDayHint \(exploreDay.distanceM ?? 0)"),
                                    systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                            }
                            .buttonStyle(.plain)
                            .simultaneousGesture(TapGesture().onEnded { trackExploreDayClick(exploreDay.id) })
                            .onAppear { trackExploreDayShown(exploreDay.id) }
                            .accessibilityIdentifier("roam.discover.exploreDay")
                        }
                    }
                }
            } footer: {
                Button { dismiss() } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Text("roam.discover.skip")
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                    }
                }
                .buttonStyle(.cy(.text, .l))
                .accessibilityIdentifier("roam.discover.skip")
            }
        }
        .cyDomainScreen(.player)
        .task { exploreDay = await destinations.exploreDay() }
    }

    private func option(title: Text, hint: Text, systemImage: String) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Image(systemName: systemImage)
                .foregroundStyle(CYColor.brand)
                .accessibilityHidden(true)
            title
                .cyText(.body, weight: .bold)
                .multilineTextAlignment(.center)
            hint
                .cyText(.micro)
                .foregroundStyle(CYColor.textTertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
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

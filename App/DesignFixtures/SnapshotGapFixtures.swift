#if DEBUG
import SwiftUI

/// Plan A8 (cloud-1209 snapshots): fixtures for player pages that had none, so the screenshot harness
/// (`Tests/AppUITests/FixtureScreenshotTests.swift`) can shoot them in zh-Hans, en and the long pseudo-language.
/// Each mounts the REAL page view on synthetic data that already exists in the app (Core fixtures, preview data),
/// written in the UI language, with no placeholder words. Launch with `--design-fixture snap-<id>`; the index
/// is `docs/fixtures/fixture-index.md`.
/// - `snap-orient-score[-empty|-error]`: 定向积分 (`subpackageMember/orient-score/index`)
/// - `snap-badge-3d`: 3D 徽章展台 (`subpackageP3/pages/badge-3d/index`)
/// - `snap-pass-order[-refunded|-error]`: 通行证订单 (`subpackageMember/market/pass-order/index`)
/// - `snap-roam-export[-empty]`: 探索记录导出 (`subpackageTools/exploration-export/index`)
enum SnapshotGapFixtures {
    @MainActor static func make(_ name: String) -> AnyView? {
        switch name {
        case "snap-orient-score":
            return wrap(NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { SnapshotGapData.orientScore })) })
        case "snap-orient-score-empty":
            return wrap(NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { nil })) })
        case "snap-orient-score-error":
            return wrap(NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { throw SnapshotGapFailure() })) })
        case "snap-badge-3d":
            return wrap(NavigationStack { CYBadge3DShowroomView(items: SnapshotGapData.badges) })
        case "snap-pass-order":
            return wrap(NavigationStack { PassOrderDetailView(phase: .ready(SnapshotGapData.passOrder(refunded: false)), onRetry: {}) })
        case "snap-pass-order-refunded":
            return wrap(NavigationStack { PassOrderDetailView(phase: .ready(SnapshotGapData.passOrder(refunded: true)), onRetry: {}) })
        case "snap-pass-order-error":
            return wrap(NavigationStack { PassOrderDetailView(phase: .failed(nil), onRetry: {}) })
        case "snap-roam-export":
            return wrap(NavigationStack { RoamExplorationExportView(tools: RoamPrivateToolsFixture(scenario: .content)) })
        case "snap-roam-export-empty":
            return wrap(NavigationStack { RoamExplorationExportView(tools: RoamPrivateToolsFixture(scenario: .empty)) })
        default:
            return nil
        }
    }

    @MainActor private static func wrap<V: View>(_ view: V) -> AnyView {
        AnyView(view.themeDomain(.player).cyFixtureAppearance(.dark))
    }
}

private struct SnapshotGapFailure: Error {}

/// Synthetic data in the UI language (the launch's `-AppleLanguages`), like `T5PageFixtures`.
private enum SnapshotGapData {
    static func tt(_ en: String, _ zh: String) -> String {
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? zh : en
    }

    /// The `OrientScoreView` preview round: 20 task points, a 3-point late penalty, 17 in total.
    static let orientScore: OrientSessionScore = {
        let json = "{\"sessionId\":9,\"topicId\":3,\"activityId\":0,\"status\":1,\"totalCenti\":1700,"
            + "\"byDimension\":{\"TASK\":2000,\"PUZZLE\":0,\"BONUS\":0,\"PENALTY\":-300,\"ADJUSTMENT\":0},"
            + "\"timeline\":[{\"entryId\":30,\"dimension\":\"TASK\",\"deltaCenti\":2000,\"runningCenti\":2000,\"reasonCode\":\"TASK_DONE\"},"
            + "{\"entryId\":31,\"dimension\":\"PENALTY\",\"deltaCenti\":-300,\"runningCenti\":1700,\"reasonCode\":\"LATE\"}],"
            + "\"settlement\":null,\"appeals\":[],\"disputes\":[]}"
        return try! JSONDecoder().decode(OrientSessionScore.self, from: Data(json.utf8))
    }()

    static var badges: [CYBadge3DShowroomItem] {
        [
            CYBadge3DShowroomItem(
                id: "snap-badge-lantern",
                title: tt("Lantern Night Walker", "灯会夜行者"),
                subtitle: tt("City medal", "城市纪念章"),
                rarityLevel: 4,
                unlockStory: tt("Lit every lantern stop along the old canal in one evening.", "一晚走完老运河沿线的全部灯笼站点。"),
                unlockedDate: tt("Nov 18, 2026", "2026年11月18日"),
                symbolName: "rosette",
                isUnlocked: true
            ),
            CYBadge3DShowroomItem(
                id: "snap-badge-bridges",
                title: tt("Seven Bridges", "七桥行者"),
                subtitle: tt("Roam badge", "漫游徽章"),
                rarityLevel: 2,
                unlockStory: tt("Cross seven historic bridges on your roams.", "在漫游中走过七座老桥即可点亮。"),
                unlockedDate: nil,
                symbolName: "figure.walk",
                isUnlocked: false
            ),
        ]
    }

    static func passOrder(refunded: Bool) -> PlatformPassSubscriptionOrder {
        PlatformPassSubscriptionOrder(
            orderNo: "CP20261102193000017",
            name: tt("Chein 30-day pass", "城瘾30天通行证"),
            sub: tt("30 days · 2026.11.02", "30天 · 2026.11.02"),
            status: refunded ? .refunded : .paid,
            stateText: refunded ? tt("Refunded", "已退款") : tt("Active", "已开通"),
            refundText: refunded ? tt("Refund complete", "退款完成") : "",
            refundDetail: refunded ? .refunded(amount: PlatformPassSubscriptionOrder.yuanFen(1990), time: "2026.11.05") : nil,
            amount: PlatformPassSubscriptionOrder.yuanFen(1990),
            time: "2026.11.02",
            validTo: refunded ? "" : "2026.12.02",
            canResume: false,
            canCancel: false,
            canRefund: !refunded
        )
    }
}
#endif

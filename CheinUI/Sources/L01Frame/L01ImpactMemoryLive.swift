import CheinDesign
import CheinRoute
import SwiftUI

/// 老城记忆 outside the sample world (signed-in or guest session, and every Release build).
///
/// No server stores building years or contributions yet, so the page shows only the approved empty part of
/// `impact-memory@mine-empty` (`P.r5.empty`: seal 年, one line, one action) under the pushed header. The map, legend,
/// era filter, counts, 上海的年轮, 署名方式, 撤回我的全部贡献 and the 贡献怎么被使用 sheet all describe that service, so
/// they are left out; nothing is loaded, so there is no loading or failed state either. The action goes to Discover
/// with the wording and link the app already uses for it (`L13StateCopy.explore` → `topic-list`): the approved
/// 试试「老建筑年份线索」 opens one sample topic, and no live topic of that name is guaranteed.
/// The sample page (`ImpactMemoryPage`) stays for previews, CheinHost and the picture pairs.
struct L01ImpactMemoryLivePage: View {
    @EnvironmentObject private var session: L01Session

    static let title = CheinCopy(zh: "老城记忆", en: "Old City Memory")
    static let emptyTitle = CheinCopy(zh: "还没有贡献年份", en: "No years found yet")
    static let actionTitle = CheinCopy(zh: "去发现", en: "Explore")
    /// Discover's theme list; native when live (`CheinSessionPage.nativeWhenLive`).
    static let destination = "topic-list"

    /// The sample page only where samples are allowed (Debug without a live session); the honest page otherwise.
    /// `live` (CheinHost picture state, host-states.txt) draws this page in the host.
    static func usesSamplePage(samplesAllowed: Bool, state: String) -> Bool {
        samplesAllowed && state != "live"
    }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01PushedHeader(title: Self.title)
                    .padding(.bottom, CheinSpace.side)
                VStack(spacing: CheinSpace.side) {
                    CheinSeal("年", size: 56, rotation: -6).accessibilityHidden(true)
                    L01Text(Self.emptyTitle)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    L01ImpactPill(title: Self.actionTitle, kind: .primary, tall: false) {
                        session.open(Self.destination)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.titleToContent)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

import CheinDesign
import CheinRoute
import SwiftUI

/// Mis-entry for `/pages/playkit/index/index` (proto `gameplay/playkit-holder.js` `.xm-pk`): 页面不存在 in 18 pt semibold,
/// 12 pt under it an auto-width 44 pt primary pill 去首页 (24 pt side padding). No icon. The system back stays (pushed page).
struct PlaykitHolderPage: View {
    @EnvironmentObject private var session: L20Session
    @Environment(\.cheinLang) private var lang

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "") {
            VStack(spacing: CheinRadius.s) {
                Txt("页面不存在", style: .title3, weight: .semibold, align: .center)
                    .frame(maxWidth: .infinity)
                Button {
                    session.open(CheinLink.to("home"))
                } label: {
                    Text(L20Copy.both("去首页", "Go to Home").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.titleToContent)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(CheinPressStyle(.pill))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
    }
}

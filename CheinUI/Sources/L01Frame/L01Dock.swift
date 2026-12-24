import CheinDesign
import SwiftUI

/// The prototype dock's left capsule (`.dock .tabs`): icon over label for 首页 · 漫游 · 俱乐部 · 帖文,
/// the selected tab tinted blue on a dark lens that glides between tabs, and no selection at all
/// while 主页 / 频道 (reached from the avatar) are showing. Built in the lane because
/// `CheinDesign.CheinDock` is text-only, always selected, and the token layer is frozen.
struct L01Dock: View {
    let selection: CheinTab?
    let select: (CheinTab) -> Void
    @Environment(\.cheinLang) private var lang
    @Namespace private var lens
    @State private var taps = 0

    private func symbol(_ tab: CheinTab) -> String {
        switch tab {
        case .home: "house.fill"
        case .roam: "safari"
        case .clubs: "person.2.fill"
        case .posts: "at"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CheinTab.allCases) { tab in
                let on = selection == tab
                Button {
                    taps += 1
                    withAnimation(CheinMotion.glass) { select(tab) }
                } label: {
                    VStack(spacing: CheinRadius.xs / 4) {
                        // `.ti svg` 25 × 25; 帖文 is the prototype's own "@" mark, not SF `at`.
                        Group {
                            if tab == .posts {
                                L01AThreadsMark(size: CheinRadius.card)
                            } else {
                                Image(systemName: symbol(tab))
                                    .font(.chein(.title3))
                            }
                        }
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(height: CheinRadius.card + CheinRadius.xs / 4)
                        .accessibilityHidden(true)
                        Text(tab.title.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? CheinPaper.hot : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 2)
                    .background {
                        if on {
                            Capsule()
                                .fill(CheinColor.ground.opacity(0.55))
                                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5))
                                .matchedGeometryEffect(id: "lens", in: lens)
                        }
                    }
                    .contentShape(.interaction, Rectangle())
                }
                .buttonStyle(L01PressStyle(scale: 0.94))
                #if os(iOS)
                .accessibilityShowsLargeContentViewer()
                #endif
                .accessibilityLabel(Text(tab.title.text(lang)))
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// Where the tab bar and the template + sit above the screen's bottom edge (kit owner's decision, 12-24).
/// With a home indicator the HTML's distances count from the screen edge (`.tabbar{bottom:22px}`,
/// `.dock-plus{bottom:30px}`), so the padding is negative on purpose and reaches into the safe area, as the system tab
/// bar does. Without one (safe area 0) both keep the 16 pt margin.
enum L01DockInset {
    static let barFromEdge: CGFloat = 22
    static let plusFromEdge: CGFloat = 30

    static func barBottom(safeBottom: CGFloat) -> CGFloat {
        safeBottom > 0 ? barFromEdge - safeBottom : CheinSpace.side
    }

    static func plusBottom(safeBottom: CGFloat) -> CGFloat {
        safeBottom > 0 ? plusFromEdge - safeBottom : CheinSpace.side
    }
}

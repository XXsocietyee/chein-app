import SwiftUI

/// Mini-program `subpackageA/pages/infomation` copy: hero line, per-mode tag and description.
extension SocialGuideMode {
    var xcxTagKey: LocalizedStringKey { switch self { case .classic: return "guideXcx.classicTag"; case .free: return "guideXcx.freeTag"; case .roam: return "guideXcx.roamTag" } }
    var xcxDetailKey: LocalizedStringKey { switch self { case .classic: return "guideXcx.classicDetail"; case .free: return "guideXcx.freeDetail"; case .roam: return "guideXcx.roamDetail" } }
}

struct SocialGuideXcxHero: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("guideXcx.heroLead").font(.title2.weight(.bold))
            Text("guideXcx.heroDetail").foregroundStyle(.secondary)
            Text("guideXcx.heroEmphasis").font(.footnote).foregroundStyle(.secondary)
        }.accessibilityElement(children: .combine).accessibilityIdentifier("social.guide.hero")
            .themeDomain(.player)
    }
}

/// Mini-program `gl-mode` card as a Liquid Dark grouped row (std-refs §6): the MP mode icon in a 44 pt circle, the mode
/// name, and 去看看 as the trailing link-blue action. The three rows share one `CYGroupedCard` on the guide page.
struct SocialGuideXcxModeRow: View {
    let mode: SocialGuideMode
    var onOpen: ((SocialGuideDestination) -> Void)?
    @State private var tap = 0
    var body: some View {
        if let onOpen {
            CYGroupedRow(mode.titleKey, systemImage: mode.xcxIcon,
                         value: Text("guideXcx.go").foregroundStyle(CYDS.Tone.link), chevron: true) {
                tap += 1; onOpen(mode.destination)
            }
            .cyHaptic(.selection, trigger: tap)
            .accessibilityIdentifier("social.guide.\(mode.rawValue)")
            .themeDomain(.player)
        } else {
            CYCardRow(systemImage: mode.xcxIcon, title: mode.titleKey).themeDomain(.player)
        }
    }
}

extension SocialGuideMode {
    /// MP infomation.js MODES icons: flag (城市定向) / route (自由探索) / gps (漫游), as SF Symbols.
    var xcxIcon: String {
        switch self {
        case .classic: return "flag"
        case .free: return "point.topleft.down.to.point.bottomright.curvepath"
        case .roam: return "location"
        }
    }
}

import SwiftUI

/// Step identity for `RoamFirstRoamChecklist`. The live 怎么玩 sheet does not show these four lines,
/// so this screen does not draw them.
enum RoamPreflightRule: String, CaseIterable, Identifiable {
    case explore, arrival, finish, privacy
    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .explore: return "roam.live.ruleExploreTitle"
        case .arrival: return "roam.live.ruleArrivalTitle"
        case .finish: return "roam.live.ruleFinishTitle"
        case .privacy: return "roam.live.rulePrivacyTitle"
        }
    }
    var bodyKeys: [String] {
        switch self {
        case .explore: return ["roam.live.ruleExplore"]
        case .arrival: return ["roam.live.ruleArrival"]
        case .finish: return ["roam.live.ruleFinish"]
        case .privacy: return ["roam.live.presencePrivacy", "roam.live.leaveHint"]
        }
    }
    /// G8 R: the live place button now reads MP 确认到点 (pages/roam/index.wxml:409), so the arrival rule is drawn from the
    /// G8 table, which names that button. The body key (and its identifier) stays the same.
    static func g8TableKey(for bodyKey: String) -> String? { bodyKey == "roam.live.ruleArrival" ? "g8jr.rule.arrival" : nil }
    static func bodyText(_ bodyKey: String) -> Text {
        if let key = g8TableKey(for: bodyKey) { return G8JR.text(LocalizedStringKey(key)) }
        return Text(LocalizedStringKey(bodyKey))
    }
}

/// Rules the player opens from 查看玩法说明 / 玩法说明.
/// Live sheet: `chengyinhub-xcx/pages/roam/index.wxml` scene `roam-rules` — 怎么玩, one lede, three rows, one footnote.
/// The metre count is `REVEAL_M` (`pages/roam/index.js`). Reading does not start a roam or change permissions.
@MainActor struct RoamPreflightRulesView: View {
    /// MP `REVEAL_M`. The sheet prints this count; the prototype's 30 is not what the player sees.
    static let revealMeters = 55

    var body: some View {
        RoamPreflightHowToContent(revealMeters: Self.revealMeters)
            .cyPageTitle("roam.howto.title")
            .accessibilityIdentifier("roam.preflightRules.screen")
            .cyDomainScreen(.player)
    }
}

/// Sheet surface for the three live rows. Pushed from the hub, so the title stays the system inline title
/// and the only exit is the system back button (the mini program's ✕).
@MainActor private struct RoamPreflightHowToContent: View {
    @Environment(\.cyPalette) private var palette
    let revealMeters: Int

    var body: some View {
        let sheet = CYSheetModalTokens.sheet(in: palette)
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                Text("roam.howto.lede")
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.preflightRules.lede")

                VStack(alignment: .leading, spacing: 0) {
                    rule(
                        Text("roam.howto.reveal \(revealMeters)"),
                        detail: "roam.howto.revealDetail",
                        symbol: "figure.walk",
                        id: "reveal",
                        titleColor: sheet.title
                    )
                    separator(sheet.divider)
                    rule(
                        Text("roam.howto.photo"),
                        detail: "roam.howto.photoDetail",
                        symbol: "camera",
                        id: "photo",
                        titleColor: sheet.title
                    )
                    separator(sheet.divider)
                    rule(
                        Text("roam.howto.colors"),
                        detail: "roam.howto.colorsDetail",
                        symbol: "person.2",
                        id: "colors",
                        titleColor: sheet.title
                    )
                }
                .background(sheet.card, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))

                Text("roam.howto.mini")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.preflightRules.footnote")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.lg)
        }
    }

    private func separator(_ color: Color) -> some View {
        color
            .frame(height: 1)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private func rule(_ title: Text, detail: LocalizedStringKey, symbol: String, id: String, titleColor: Color) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.md) {
            Image(systemName: symbol)
                .cyText(.body)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                title
                    .cyText(.bodyMedium)
                    .foregroundStyle(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CYSpacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.preflightRules.rule." + id)
    }
}

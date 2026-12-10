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
/// std-refs 12-10 Liquid Dark: the rows are info-card rows in one grouped card (no dividers) on the black canvas.
@MainActor private struct RoamPreflightHowToContent: View {
    let revealMeters: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                Text("roam.howto.lede")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.preflightRules.lede")

                CYGroupedCard {
                    rule("roam.howto.reveal \(revealMeters)", detail: "roam.howto.revealDetail", symbol: "figure.walk", id: "reveal")
                    rule("roam.howto.photo", detail: "roam.howto.photoDetail", symbol: "camera", id: "photo")
                    rule("roam.howto.colors", detail: "roam.howto.colorsDetail", symbol: "person.2", id: "colors")
                }

                Text("roam.howto.mini")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.preflightRules.footnote")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
    }

    private func rule(_ title: LocalizedStringKey, detail: LocalizedStringKey, symbol: String, id: String) -> some View {
        CYInfoRow(systemImage: symbol, title: title, message: detail)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.preflightRules.rule." + id)
    }
}

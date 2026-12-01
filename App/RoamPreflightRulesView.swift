import SwiftUI

/// Reuses the accepted native live rules. Mini-only radius, exchange and presence promises
/// are deliberately not inferred from merely opening the pre-roam guide.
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

/// Pure reading destination, reachable before entering live roaming. No service/device access,
/// permission request, location collection, consent mutation or start/finish action.
@MainActor struct RoamPreflightRulesView: View {
    var body: some View {
        List {
            Section {
                Label("roam.preflightRules.availability", systemImage: "info.circle")
                    .cyText(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.preflightRules.availability")
            }
            RoamFirstRoamChecklist() // R-steps
            ForEach(RoamPreflightRule.allCases) { rule in
                Section {
                    ForEach(rule.bodyKeys, id: \.self) { key in
                        RoamPreflightRule.bodyText(key)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("roam.preflightRules.body." + key)
                    }
                } header: {
                    Text(LocalizedStringKey(rule.titleKey))
                        .accessibilityIdentifier("roam.preflightRules.section." + rule.id)
                }
            }
        }.cyGroupedSurface()
        .cyPageTitle("roam.live.rules")
        .accessibilityIdentifier("roam.preflightRules.screen")
        .cyDomainScreen(.player)
    }
}

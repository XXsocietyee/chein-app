import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// Components r1 R-steps: `CYStepChecklist` where the app walks the player through steps. Each host adds one line; the step
// state comes from the model the host already has, and the copy follows the MP page named on each type.

/// City-orientation run (MP roadmap `play-roadmap.js`: "X / N 已完成", 下一站 / 已完成 / 前路未知): stops as steps.
/// 继续 opens the stop's punch sheet, like the legs row below.
@MainActor struct CityOrientationStepChecklistSection: View {
    let route: PlayRouteMapPresentation
    let onOpen: (Int) -> Void
    @Environment(\.locale) private var locale
    private var steps: [CYChecklistStep] {
        route.stops.map { stop in
            let state: CYChecklistStep.State
            switch stop.state {
            case .completed: state = .done
            case .current: state = .current
            case .available: state = .todo
            case .locked, .unknown: state = .locked
            }
            return CYChecklistStep(id: String(stop.id), title: "\(stop.order) · " + name(stop), state: state,
                                   detail: stop.state == .completed ? stop.address : nil,
                                   thumbnailSymbol: "checkmark.seal.fill", startable: stop.canOpen)
        }
    }
    var body: some View {
        if !route.stops.isEmpty {
            Section {
                CYStepChecklist("nativeR2.city.checklist", systemImage: "flag.checkered", steps: steps, tint: .orange,
                                startTitle: "nativeR2.city.checklist.continue",
                                onStart: { id in if let stopID = Int(id) { onOpen(stopID) } })
                    .accessibilityIdentifier("nativeR2.city.checklist")
            }
        }
    }
    private func name(_ stop: PlayRouteMapPresentation.Stop) -> String {
        if stop.state == .locked { return appLocalized("playRoute.lockedStop", locale: locale) }
        if let name = stop.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        return appLocalized("playRoute.unnamedStop", locale: locale)
    }
}

/// First roam (MP `pages/roam` 怎么玩 sheet): the four rules as steps, read one by one with 知道了. Local view state only —
/// reading the guide grants no consent and starts nothing (see `RoamPreflightRulesView`).
@MainActor struct RoamFirstRoamChecklist: View {
    @State private var read: Set<RoamPreflightRule> = []
    @Environment(\.locale) private var locale
    private var steps: [CYChecklistStep] {
        let current = RoamPreflightRule.allCases.first { !read.contains($0) }
        return RoamPreflightRule.allCases.map { rule in
            CYChecklistStep(id: rule.id, title: appLocalized(String.LocalizationValue(rule.titleKey), locale: locale),
                            state: read.contains(rule) ? .done : rule == current ? .current : .todo,
                            thumbnailSymbol: symbol(rule), startable: rule == current)
        }
    }
    var body: some View {
        Section {
            CYStepChecklist("roam.firstRoam.checklist", systemImage: "figure.walk", steps: steps, tint: .green,
                            startTitle: "roam.firstRoam.gotIt",
                            onStart: { id in if let rule = RoamPreflightRule(rawValue: id) { read.insert(rule) } },
                            onReset: { read = [] }) {
                CYStepChecklistResultCard(title: "roam.firstRoam.ready", systemImage: "figure.walk.motion", tint: .green)
            }
            .accessibilityIdentifier("roam.preflightRules.checklist")
        }
    }
    private func symbol(_ rule: RoamPreflightRule) -> String {
        switch rule {
        case .explore: return "map"
        case .arrival: return "mappin.and.ellipse"
        case .finish: return "flag.checkered"
        case .privacy: return "location.slash"
        }
    }
}


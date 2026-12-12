import CheinDesign
import SwiftUI

public struct L19GamesRoot: View {
    @StateObject private var model: L19Session

    public init(pageID: String, state: String = "normal") {
        _model = StateObject(wrappedValue: L19Session(pageID: pageID, state: state))
    }

    public var body: some View {
        L19Stage()
            .environmentObject(model)
            .cheinHaptic(model.haptic, trigger: model.hapticTick)
    }
}

struct L19Stage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        page
            .sheet(item: $model.sheet) { sheet in
                Group {
                    if sheet == .stop, model.arrived, let stop = model.currentStop {
                        L19NodeKit(stop: stop)
                            .id(stop.id)
                    } else {
                        L19SheetHost(sheet: sheet)
                    }
                }
                .presentationDetents(sheet.prefersLarge || (sheet == .stop && model.arrived) ? Set([.large]) : Set([.medium, .large]))
                .presentationDragIndicator(.visible)
            }
            .overlay {
                if model.sheet == nil, model.dialog != nil {
                    L19DialogCard()
                }
            }
            .overlay(alignment: .bottom) {
                if model.sheet == nil {
                    L19OutcomeBanner()
                }
            }
            .animation(reduceMotion ? nil : CheinMotion.sheet, value: model.outcomeTick)
    }

    @ViewBuilder
    private var page: some View {
        switch model.pageID {
        case "monopoly", "city-fog", "orienteering":
            L19GameShell()
        case "play-session":
            L19PlaySession()
        case "theme-picker":
            L19ThemePicker()
        case "theme-editor":
            L19ThemeEditor()
        case "xmas-intro":
            L19XmasIntro()
        case "xmas-hunt":
            L19XmasHunt()
        default:
            L19Handoff(pageID: model.pageID)
        }
    }
}

#Preview("Themes") {
    L19GamesRoot(pageID: "theme-picker", state: "normal")
}

#Preview("Look") {
    L19GamesRoot(pageID: "theme-editor", state: "normal")
}

#Preview("Monopoly") {
    L19GamesRoot(pageID: "monopoly", state: "normal")
}

#Preview("City fog") {
    L19GamesRoot(pageID: "city-fog", state: "normal")
}

#Preview("Orienteering") {
    L19GamesRoot(pageID: "orienteering", state: "normal")
}

#Preview("Play") {
    L19GamesRoot(pageID: "play-session", state: "intro")
}

#Preview("Play story") {
    L19GamesRoot(pageID: "play-session", state: "normal")
}

#Preview("Play free") {
    L19GamesRoot(pageID: "play-session", state: "free")
}

#Preview("Play done") {
    L19GamesRoot(pageID: "play-session", state: "success")
}

#Preview("Christmas") {
    L19GamesRoot(pageID: "xmas-intro", state: "normal")
}

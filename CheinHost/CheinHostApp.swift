import CheinApp
import CheinDesign
import L19Games
import SwiftUI

/// Review host for the native player UI: only CheinUI, no Questify sources.
/// Launch arguments: `--page <id>` `--state <state>` (`normal+en`, `normal+ax5` or `normal+en+ax5` for a variant) `--en`, and for gameplay `--look themeN` (theme N in its own look)
/// or `--look fam.pal.font.tN` (theme N in an explicit look). The gameplay fixture world
/// (`Resources/DebugFixtures/gameplay-fixture-1220.json`, Debug only) is the data source for themes.
@main
struct CheinHostApp: App {
    private let args = ProcessInfo.processInfo.arguments

    init() {
        L19FixtureWorld.installFromBundle(.main)
        L19LaunchLook.installFromArguments(ProcessInfo.processInfo.arguments)
    }

    private func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// The state id, then its `+en` / `+ax5` variants.
    private var state: [String] {
        (value("--state") ?? "normal").split(separator: "+").map(String.init)
    }

    var body: some Scene {
        WindowGroup {
            CheinAppRoot(previewPage: value("--page") ?? "home", state: state.first ?? "normal",
                         lang: args.contains("--en") || state.contains("en") ? .en : .zh)
                .cheinAccentTint()
                .modifier(CheinHostTextSize(largest: state.contains("ax5")))
        }
    }
}

/// `+ax5`: the largest accessibility text size; otherwise the simulator's own setting.
private struct CheinHostTextSize: ViewModifier {
    let largest: Bool

    func body(content: Content) -> some View {
        if largest { content.dynamicTypeSize(.accessibility5) } else { content }
    }
}

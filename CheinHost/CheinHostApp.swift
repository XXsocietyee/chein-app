import CheinApp
import CheinDesign
import L19Games
import SwiftUI

/// Review host for the native player UI: only CheinUI, no Questify sources.
/// Launch arguments: `--page <id>` `--state <state>` `--en`, and for gameplay `--look themeN` (theme N in its own look)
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

    var body: some Scene {
        WindowGroup {
            CheinAppRoot(previewPage: value("--page") ?? "home", state: value("--state") ?? "normal", lang: args.contains("--en") ? .en : .zh)
                .cheinAccentTint()
        }
    }
}

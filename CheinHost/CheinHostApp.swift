import CheinApp
import CheinDesign
import L19Games
import SwiftUI

/// Review host for the native player UI: only CheinUI, no Questify sources.
/// Launch arguments: `--page <id>` `--state <state>` `--en`, and for gameplay `--look themeN` (theme N in its own look)
/// or `--look fam.pal.font.tN` (theme N in an explicit look). A state ending in `+ax3` (e.g. `--state normal+ax3`, page
/// spec `home@normal+ax3` in host-parity-shots) renders that state at accessibility text size AX3 for the access gate. The gameplay fixture world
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

    private var rawState: String { value("--state") ?? "normal" }
    private var ax3: Bool { rawState.hasSuffix("+ax3") }

    var body: some Scene {
        WindowGroup {
            CheinAppRoot(
                previewPage: value("--page") ?? "home",
                state: ax3 ? String(rawState.dropLast(4)) : rawState,
                lang: args.contains("--en") ? .en : .zh
            )
            .cheinAccentTint()
            .dynamicTypeSize(ax3 ? DynamicTypeSize.accessibility3...DynamicTypeSize.accessibility3 : DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5)
        }
    }
}

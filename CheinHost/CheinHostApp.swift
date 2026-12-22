import CheinApp
import CheinDesign
import L19Games
import SwiftUI

/// Review host for the native player UI: only CheinUI, no Questify sources.
/// Launch arguments: `--page <id>` `--state <state>` `--en`, and for gameplay `--look themeN` (theme N in its own look)
/// or `--look fam.pal.font.tN` (theme N in an explicit look). The gameplay fixture world
/// (`Resources/DebugFixtures/gameplay-fixture-1220.json`, Debug only) is the data source for themes.
/// Access shots: `--look ax3` renders the page at accessibility text size AX3 (host-parity-shots spec `page~ax3`),
/// so the AX3 reflow check runs through the existing shoot loop without a workflow change.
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
                .modifier(HostTextSize(ax3: value("--look") == "ax3"))
        }
    }
}

/// Applies AX3 only when asked, so every other shot keeps the simulator's default text size.
private struct HostTextSize: ViewModifier {
    let ax3: Bool
    func body(content: Content) -> some View {
        if ax3 { content.dynamicTypeSize(.accessibility3) } else { content }
    }
}

#if DEBUG
import CheinApp
import CheinDesign
import L19Games
import SwiftUI

/// DEBUG-only offline review world for the journey UI tests (`Tests/AppUITests/Journeys`, `maestro/journeys`).
///
/// `--cheinui-preview [--page <id>] [--state <state>] [--en]` mounts the same root CheinHost mounts
/// (`CheinAppRoot(previewPage:)`) inside the app bundle: no AppSession, no live providers, so every lane renders its
/// DEBUG samples, and the gameplay fixture world (`Resources/DebugFixtures/gameplay-fixture-1220.json`) is installed
/// as the L19 data source, exactly like `--fixture-world`. No request leaves the process. `--look <value>` works as in
/// CheinHost. Release builds compile none of this.
enum CheinPreviewLaunch {
    static let flag = "--cheinui-preview"

    struct Selection: Equatable {
        let page: String
        let state: String
        let lang: CheinLang
    }

    static func selected(arguments: [String] = ProcessInfo.processInfo.arguments) -> Selection? {
        guard arguments.contains(flag) else { return nil }
        func value(_ name: String) -> String? {
            guard let i = arguments.firstIndex(of: name), arguments.indices.contains(i + 1),
                  !arguments[i + 1].hasPrefix("--") else { return nil }
            return arguments[i + 1]
        }
        return Selection(page: value("--page") ?? "home", state: value("--state") ?? "normal",
                         lang: arguments.contains("--en") ? .en : .zh)
    }

    /// Installs the fixture world and launch look once, before the first frame.
    @MainActor static func installWorld(arguments: [String] = ProcessInfo.processInfo.arguments) {
        L19FixtureWorld.installFromBundle(.main)
        L19LaunchLook.installFromArguments(arguments)
    }
}

/// The preview root: the CheinHost root, tinted the same way.
struct CheinPreviewLaunchRoot: View {
    let selection: CheinPreviewLaunch.Selection

    var body: some View {
        CheinAppRoot(previewPage: selection.page, state: selection.state, lang: selection.lang)
            .cheinAccentTint()
    }
}
#endif

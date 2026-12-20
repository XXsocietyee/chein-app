import CheinApp
import CheinDesign
import SwiftUI

/// Review host for the native player UI: only CheinUI, no Questify sources.
/// Launch arguments: `--page <id>` `--state <state>` `--en`.
@main
struct CheinHostApp: App {
    private let args = ProcessInfo.processInfo.arguments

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

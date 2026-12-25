import CheinDesign
import SwiftUI

/// While a city game's page loads: nothing for the first half second, then the system spinner in white on the games'
/// black ground, gone as soon as the page has loaded (L19GameHapticRelay.drawn). No text on screen; VoiceOver hears
/// 加载中 once. References: HBO Max, Matter (docs/games/GAME-HOST-1222.md). It takes no taps.
struct L19GameLoading: View {
    static let delay: Duration = .milliseconds(500)
    static let spoken = CheinCopy(zh: "加载中", en: "Loading")

    @Environment(\.cheinLang) private var lang
    @State private var shown = false

    var body: some View {
        ZStack {
            if shown {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                    .accessibilityLabel(Text(Self.spoken.text(lang)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .task {
            try? await Task.sleep(for: Self.delay)
            guard !Task.isCancelled else { return }
            shown = true
            #if os(iOS)
            AccessibilityNotification.Announcement(Self.spoken.text(lang)).post()
            #endif
        }
    }
}

import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Prototype photos (`proto/assets/gameplay/*.jpg`) for the hub cards, the orient picker and the replay maps.
/// Falls back to the surface colour when the file is not bundled.
enum FidDMedia {
    static func file(_ name: String) -> URL? {
        let relative = "proto/assets/gameplay/\(name).jpg"
        let starts = [
            URL(fileURLWithPath: #filePath).deletingLastPathComponent(),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        ]
        for start in starts {
            var directory = start
            for _ in 0..<8 {
                let candidate = directory.appendingPathComponent(relative)
                if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
                directory.deleteLastPathComponent()
            }
        }
        return nil
    }
}

struct FidDPhoto: View {
    let name: String

    @ViewBuilder var body: some View {
        ZStack {
            CheinColor.surface
            shot
        }
        .clipped()
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var shot: some View {
        #if canImport(UIKit)
        if let url = FidDMedia.file(name), let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image).resizable().scaledToFill()
        }
        #elseif canImport(AppKit)
        if let url = FidDMedia.file(name), let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFill()
        }
        #endif
    }
}

/// Card press: `.pf-game:active { transform: scale(.985) }` — scale only, no dimming.
struct FidDCardPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.pf-active .dot` — green dot with a 2 s breathing ring; paused runs are orange and still.
struct FidDLiveDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    var paused = false

    @ViewBuilder var body: some View {
        let tint = paused ? CheinColor.warning : CheinColor.success
        let dot = CheinRadius.xs + CheinRadius.xs / 4
        TimelineView(.animation(minimumInterval: nil, paused: paused || reduce)) { context in
            let phase = (paused || reduce) ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2) / 2
            let wave = CGFloat(sin(phase * Double.pi))
            Circle()
                .fill(tint)
                .frame(width: dot, height: dot)
                .background {
                    Circle()
                        .fill(tint.opacity(0.2 * (1 - wave)))
                        .padding(-(dot * 0.4 + dot * 0.4 * wave))
                }
        }
        .frame(width: dot * 2, height: dot * 2)
        .accessibilityHidden(true)
    }
}

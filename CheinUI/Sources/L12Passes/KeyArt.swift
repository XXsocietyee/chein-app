import CheinAssets
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The glass key, played from the prototype's baked frames:
/// - membership hero (`.ticketing-a-gk`): `ticketing-a/glass-key.webp`, a 6 × 4 sprite of 24 frames,
///   one frame per 100 ms (`taGk 2.4s steps(1) infinite`), 96 pt box;
/// - reveal stage: `ticketing-a/key/intro-00…27.webp` every 166 ms, then `idle-00…23.webp` every
///   125 ms on loop, `object-fit: contain` inside the stage. Reduced motion shows `idle-00`.
struct L12KeyArt: View {
    enum Mode {
        /// membership hero sprite, forever
        case spin
        /// reveal: the 28-frame intro, then the idle loop
        case intro
        /// reveal after the intro / active state: the 24-frame idle loop
        case idle
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mode: Mode
    /// Every mode fills the proposed frame: `.spin` draws one sprite cell the width and height of that frame
    /// (`.r2ta-gk{width:100%;aspect-ratio:5/4;background-size:600% 400%}`), so nothing is cut on any phone.
    var size: CGFloat = CheinSpace.rowHeight
    @State private var start = Date()

    static let introFrames = 28
    static let idleFrames = 24
    static let introStep: TimeInterval = 0.166
    static let idleStep: TimeInterval = 0.125
    static let spriteStep: TimeInterval = 0.1
    static let introLength: TimeInterval = Double(introFrames) * introStep

    static func framePath(_ kind: String, _ index: Int) -> String {
        let padded = index < 10 ? "0\(index)" : "\(index)"
        return "ticketing-a/key/\(kind)-\(padded).webp"
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: L12KeyArt.spriteStep / 2, paused: reduceMotion)) { context in
            let elapsed: TimeInterval = reduceMotion ? 0 : max(0, context.date.timeIntervalSince(start))
            content(at: elapsed)
        }
        .accessibilityHidden(true)
        .onAppear { start = Date() }
        .task { preload() }
    }

    @ViewBuilder
    private func content(at elapsed: TimeInterval) -> some View {
        switch mode {
        case .spin:
            GeometryReader { proxy in
                L12KeySprite(index: reduceMotion ? 0 : Int(elapsed / L12KeyArt.spriteStep) % L12KeyArt.idleFrames,
                             cell: proxy.size)
            }
        case .intro, .idle:
            CheinPicture(L12KeyArt.stagePath(mode: mode, elapsed: elapsed, reduce: reduceMotion), mode: .fit)
        }
    }

    static func stagePath(mode: Mode, elapsed: TimeInterval, reduce: Bool) -> String {
        if reduce { return framePath("idle", 0) }
        if mode == .intro && elapsed < introLength {
            let index: Int = min(introFrames - 1, Int(elapsed / introStep))
            return framePath("intro", index)
        }
        let idleTime: TimeInterval = mode == .intro ? elapsed - introLength : elapsed
        return framePath("idle", Int(max(0, idleTime) / idleStep) % idleFrames)
    }

    /// The prototype preloads every frame so the sequence never flashes.
    /// O6: the frames are read and decoded off the main thread (52 pictures for the intro + idle loop), into the shared
    /// picture cache the frames draw from.
    private func preload() {
        let paths: [String]
        switch mode {
        case .spin:
            paths = [L12KeySprite.path]
        case .intro, .idle:
            paths = (0..<L12KeyArt.introFrames).map { L12KeyArt.framePath("intro", $0) }
                + (0..<L12KeyArt.idleFrames).map { L12KeyArt.framePath("idle", $0) }
        }
        Task.detached(priority: .utility) {
            for path in paths { _ = CheinAssets.exists(path) }
        }
    }
}

/// One cell of the 6 × 4 glass-key sprite (`background-size: 600% 400%`): the cell is the frame it is given.
private struct L12KeySprite: View {
    static let path = "ticketing-a/glass-key.webp"
    static let columns = 6
    static let rows = 4
    let index: Int
    let cell: CGSize

    var body: some View {
        let column = CGFloat(index % L12KeySprite.columns)
        let row = CGFloat(index / L12KeySprite.columns)
        return Color.clear
            .frame(width: cell.width, height: cell.height)
            .overlay(alignment: .topLeading) {
                sheet
                    .frame(width: cell.width * CGFloat(L12KeySprite.columns), height: cell.height * CGFloat(L12KeySprite.rows))
                    .offset(x: -column * cell.width, y: -row * cell.height)
            }
            .clipped()
    }

    @ViewBuilder
    private var sheet: some View {
        #if canImport(UIKit)
        if let image = CheinAssets.uiImage(L12KeySprite.path) {
            Image(uiImage: image).resizable()
        } else {
            Color.clear
        }
        #else
        Color.clear
        #endif
    }
}

import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

/// A prototype `<img style="width:100%">`: full width, the picture's own aspect ratio
/// (falls back to 4:3 when the file is missing), clipped to `radius`.
struct L03Photo: View {
    let path: String
    var radius: CGFloat = CheinRadius.s

    private var ratio: CGFloat {
        #if canImport(UIKit)
        if let image = CheinAssets.uiImage(path), image.size.height > 0 {
            return image.size.width / image.size.height
        }
        #endif
        return 4.0 / 3.0
    }

    var body: some View {
        CheinPicture(path)
            .aspectRatio(ratio, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(CheinRadius.continuous(radius))
    }
}

/// A round prototype avatar (`border-radius:50%; object-fit:cover`) with an optional ring.
struct L03Face: View {
    let path: String
    let size: CGFloat
    var ring: Color = .clear
    var ringWidth: CGFloat = 0
    var fill: Color = .clear

    var body: some View {
        CheinPicture(path)
            .frame(width: size, height: size)
            .background(fill)
            .clipShape(Circle())
            .overlay(Circle().stroke(ring, lineWidth: ringWidth))
            .accessibilityHidden(true)
    }
}

/// Prototype `.ro-run`: a nearby explorer on the live map — 34 pt avatar, 2 pt white ring,
/// a 4 pt tinted halo (blue, green for team-mates), soft drop shadow, slow 1.08 breathing pulse.
struct L03RunnerPin: View {
    let runner: L03Runner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    private var size: CGFloat { CheinSpace.sectionTop + L03Measure.tight / 2 }
    private var halo: Color { runner.sameTeam ? CheinColor.success.opacity(0.35) : CheinColor.accent.opacity(0.25) }

    var body: some View {
        L03Face(path: runner.avatar, size: size, ring: CheinColor.primaryFill, ringWidth: L03Measure.tight / 4, fill: CheinColor.surface)
            .padding(L03Measure.tight / 2)
            .background(halo, in: Circle())
            .shadow(color: CheinColor.ground.opacity(0.35), radius: L03Measure.tight / 2 + 1, y: L03Measure.tight / 2)
            .scaleEffect(breathe ? 1.08 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.22).repeatForever(autoreverses: true)) { breathe = true }
            }
    }
}

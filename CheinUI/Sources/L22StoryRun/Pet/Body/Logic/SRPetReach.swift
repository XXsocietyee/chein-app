import Foundation

/// run-duel/engine/reach.js, in projected points. The idle pose stays at
/// 40% of the stage, leaving room for the rival die. Wide poses move inward.
enum SRPetReach {
    static func peng(_ clip: DGPetClip) -> (Double, Double) {
        switch clip {
        case .talk: (0.81, 0.82)
        case .cheer: (0.64, 0.64)
        case .walk: (0.55, 0.51)
        case .walkr: (0.51, 0.55)
        case .walkf: (0.59, 0.57)
        case .walkb: (0.55, 0.54)
        case .walkq: (0.57, 0.44)
        case .sad: (0.52, 0.52)
        case .poke: (0.54, 0.55)
        default: (0.53, 0.53)
        }
    }

    static func fit(width: Double, x: Double, height: Double, clip: DGPetClip,
                    stretch: Double, tilt: Double) -> (x: Double, scale: Double) {
        guard width > 20, height > 0 else { return (x, 1) }
        let (left, right) = peng(clip)
        let scale = max(0.9, min(1, (width - 20) / ((left + right) * height)))
        let h = height * scale, fat = max(1.02, stretch), tip = abs(tilt) * 0.5
        let lo = 10 + (left * fat + tip) * h
        let hi = width - 10 - (right * fat + tip) * h
        return (lo > hi ? (lo + hi) / 2 : min(hi, max(lo, x)), scale)
    }
}

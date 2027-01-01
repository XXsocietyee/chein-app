import Foundation

/// Scene manifest and camera in pages/playrun/components/scene-pic/scene.js.
struct SRGroundPicture: Equatable, Sendable {
    let look: DGLook, palette: DGPalette

    private var fingerprints: [String] {
        switch (look, palette) {
        case (.stardust, .standard): ["c8d5212e", "9ef76aa2", "e27931a7"]
        case (.stardust, .red): ["e536f1c0", "f47a292b", "1c151515"]
        case (.stardust, .yellow): ["629008f1", "a1c57499", "8fdc5271"]
        case (.stardust, .blue): ["818220e8", "fa1e473d", "40e78675"]
        case (.stardust, .white): ["97fe334d", "e94302c7", "4bcbcbf8"]
        case (.paper, .standard): ["35cd8132", "6bae6d79", "a29e3660"]
        case (.paper, .red): ["1490d363", "2c96e0a9", "dbb7c6e3"]
        case (.paper, .yellow): ["639545f5", "cce975b6", "6c3175b0"]
        case (.paper, .blue): ["b1611c27", "e61f529f", "13c845da"]
        case (.paper, .white): ["a713cc21", "17cdb972", "f09cf389"]
        case (.survival, .standard): ["f6fde27c", "b89eb92d", "e0a4f1c4"]
        case (.survival, .red): ["8c315b83", "af7dbe75", "fed97fb1"]
        case (.survival, .yellow): ["34d96964", "538eb962", "b2c596a9"]
        case (.survival, .blue): ["4265fb36", "0f4f121d", "29fd435a"]
        case (.survival, .white): ["72618673", "d32ed2df", "9c4bdc3a"]
        case (.cyber, .standard): ["00bb79b8", "9c838d2e", "84bb0a39"]
        case (.cyber, .red): ["db5c1ca8", "858e2355", "dbbfb644"]
        case (.cyber, .yellow): ["cbd2816d", "3a5cc1d7", "94dbcf12"]
        case (.cyber, .blue): ["60e28d56", "0f0c7d24", "625181ef"]
        case (.cyber, .white): ["4dd4122a", "f56e8dbb", "6c711c77"]
        }
    }

    private var strips: [(top: Double, height: Double, shift: Double)] {
        switch look {
        case .stardust: [(0, 897, 4), (761, 999, 8), (1500, 1600, 12)]
        case .paper: [(0, 1045, 3), (904, 1158, 7), (1908, 1192, 12)]
        case .survival: [(0, 1032, 3), (800, 1358, 7), (1845, 1255, 12)]
        case .cyber: [(0, 1010, 4), (830, 1432, 8), (2090, 1010, 12)]
        }
    }

    var urls: [URL] {
        let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/finale-scene/v1/"
        return zip(["far", "mid", "near"], fingerprints).compactMap { name, hash in
            URL(string: "\(base)\(look.rawValue)-\(palette.rawValue)-\(name)-\(hash).webp")
        }
    }

    struct Box { let x, y, width, height: Double }

    func boxes(_ camera: DGCamera) -> [Box] {
        let w = camera.width, h = camera.height, horizon = camera.horizon
        let z = max(camera.focal / 619.43 / 3.1282, (w + 28) / 1400,
                    (horizon + 10) / 787.4, (h - horizon + 14) / (3100 - 787.4))
        let forward = min(1, max(0, camera.push / 1.2)) / max(1, h - horizon)
        let pan = min(1, max(-1, camera.pan / 4))
        return strips.map { strip in
            let scale = z * (1 + strip.shift * forward)
            return Box(x: w / 2 - 700 * scale - strip.shift * pan,
                       y: horizon + (strip.top - 787.4) * scale,
                       width: 1400 * scale, height: strip.height * scale)
        }
    }
}

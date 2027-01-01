import Foundation

/// 会动的一层：转轴在整张图的哪里（左上角是 0，右下角是 1），这一层占整张图多宽，转轴在这一层自己图里的哪里。
struct SRPetArtPiece: Equatable, Sendable {
    var name: String, x: Double, y: Double, width: Double, pivotX: Double, pivotY: Double
    init(_ name: String, _ x: Double, _ y: Double, _ width: Double, _ pivotX: Double, _ pivotY: Double) {
        self.name = name; self.x = x; self.y = y; self.width = width; self.pivotX = pivotX; self.pivotY = pivotY
    }
}

/// 一样立着的东西。长度的单位和场地一样。
struct SRPetArtThing: Equatable, Sendable {
    /// 底图多宽、多高，中心偏右多少，底边离地多少（图里带着一点脚边，所以是负的）。
    struct Picture: Equatable, Sendable {
        var width: Double, height: Double, x: Double, y: Double
        init(_ width: Double, _ height: Double, _ x: Double, _ y: Double) { self.width = width; self.height = height; self.x = x; self.y = y }
    }
    /// 整个外形多宽、多高，中心偏右多少；摆出来缩到几成；玩的时候算多高；投进去的口有多高；能转的是哪一层。
    var width: Double, height: Double, shift: Double, scale: Double, top: Double, mouth: Double?, spin: String?
    var picture: Picture, layers: [SRPetArtPiece]
    init(width: Double, height: Double, shift: Double, scale: Double, top: Double, mouth: Double? = nil, spin: String? = nil, picture: Picture, layers: [SRPetArtPiece] = []) {
        self.width = width; self.height = height; self.shift = shift; self.scale = scale; self.top = top; self.mouth = mouth; self.spin = spin
        self.picture = picture; self.layers = layers
    }
    /// 一层的转轴离脚底多远：往右、往上为正。手指转的时候绕着它。
    func axis(_ name: String) -> (x: Double, y: Double)? {
        guard let l = layers.first(where: { $0.name == name }) else { return nil }
        return (picture.x + (l.x - 0.5) * picture.width, picture.y + (1 - l.y) * picture.height)
    }
}

/// 一样小东西：宽是高的几倍；放大一倍时多高；图的正中比它自己的原点高多少。
struct SRPetArtSmall: Equatable, Sendable {
    var ratio: Double, height: Double, rise = 0.0
}

/// 每样东西的大小、脚底、会动的层，照小程序 run-pet-mode 的 things.js、parts.js 逐项抄；node/PetArt.mjs 拿那两个文件一项一项对。
enum SRPetArtTable {
    static func has(_ code: String) -> Bool { smalls[code] != nil || thing(code) != nil }
    static func thing(_ code: String) -> SRPetArtThing? { code.hasPrefix("o:") ? things[String(code.dropFirst(2))] : nil }
    static func small(_ code: String) -> SRPetArtSmall? { smalls[code] }
    /// 大钟正面的中心和指针那圈的半径，从脚底量。
    static let clockFace: (x: Double, y: Double, radius: Double)? = things["clock"]?.axis("min").map { ($0.x, $0.y, 3.1) }
    /// 零件举在头顶时多高，按几个身高算；没有图的画成吊牌，用最后那个数。
    static func held(_ part: String) -> Double { heldHeights[part] ?? tagHeld }
    static let tagHeld = 0.368

    static let things: [String: SRPetArtThing] = [
        "gramo": SRPetArtThing(width: 9.8, height: 12.8, shift: 0.2, scale: 1, top: 11, spin: "arm", picture: .init(8.086, 8.134, -0.09, -1.035), layers: [
            .init("shine", 0.421, 0.345, 0.092, 0.501, 0.5),
            .init("horn", 0.452, 0.041, 1.008, 0.598, 0.891),
            .init("arm", 0.994, 0.634, 0.046, 0.52, 0.094),
            .init("grip", 1.064, 0.822, 0.144, 0.5, 0.493)
        ]),
        "telegraph": SRPetArtThing(width: 9.4, height: 5, shift: 0, scale: 1.12, top: 5, picture: .init(13.031, 4.677, -1.284, -0.62), layers: [
            .init("lever", 0.606, 0.302, 0.57, 0.457, 0.613),
            .init("front", 0.586, 0.493, 0.046, 0.5, 0.5),
            .init("lamp", 0.417, 0.086, 0.061, 0.496, 0.501)
        ]),
        "clock": SRPetArtThing(width: 9.4, height: 17.5, shift: 0, scale: 0.82, top: 17, picture: .init(8.026, 18.821, -0.148, -1.105), layers: [
            .init("hour", 0.406, 0.551, 0.034, 0.5, 0.918),
            .init("min", 0.402, 0.552, 0.025, 0.5, 0.924),
            .init("bell", 0.518, 0.334, 0.356, 0.5, 0.845),
            .init("front", 0.437, 0.301, 0.675, 0.5, 0.5)
        ]),
        "rail": SRPetArtThing(width: 17.2, height: 10.8, shift: 0, scale: 0.78, top: 10.5, picture: .init(17.294, 11.816, 0.364, -0.819)),
        "portico": SRPetArtThing(width: 16, height: 14.7, shift: 0, scale: 0.8, top: 14.6, picture: .init(16.77, 16.397, 0.078, -1.357)),
        "camera": SRPetArtThing(width: 6.3, height: 14, shift: 0.6, scale: 1, top: 13, picture: .init(6.969, 15.064, 0.173, -0.917)),
        "frame": SRPetArtThing(width: 9.6, height: 11.8, shift: 0, scale: 1, top: 11.5, picture: .init(9.69, 12.252, 0.01, -0.49)),
        "mailbox": SRPetArtThing(width: 5.8, height: 11.6, shift: 0, scale: 1, top: 11.6, mouth: 8.1, picture: .init(5.816, 12.555, 0, -0.825)),
        "sign": SRPetArtThing(width: 8.5, height: 11.6, shift: 2.9, scale: 1, top: 11.6, spin: "a", picture: .init(2.612, 12.16, -0.006, -0.362), layers: [
            .init("a", 0.479, 0.175, 3.112, 0.102, 0.5),
            .init("b", 0.479, 0.175, 3.112, 0.898, 0.5)
        ]),
        "gate": SRPetArtThing(width: 14, height: 12.6, shift: 0, scale: 0.8, top: 15.5, picture: .init(14.601, 14.056, 0.182, -0.898), layers: [
            .init("left", 0.304, 0.623, 0.176, 0.031, 0.488),
            .init("right", 0.646, 0.639, 0.184, 0.976, 0.503),
            .init("front", 0.465, 0.636, 0.473, 0.5, 0.5)
        ]),
        "tree": SRPetArtThing(width: 10, height: 14.9, shift: 0.1, scale: 0.85, top: 15, picture: .init(4.12, 9.689, 0.085, -0.283), layers: [
            .init("crown", 0.479, 0.971, 2.481, 0.494, 1.873)
        ]),
        "safe": SRPetArtThing(width: 9.6, height: 9.7, shift: 0, scale: 1, top: 9.8, spin: "dial", picture: .init(11.26, 11.361, -0.251, -1.067), layers: [
            .init("wheel", 0.609, 0.45, 0.24, 0.5, 0.5),
            .init("dial", 0.317, 0.444, 0.338, 0.5, 0.5)
        ]),
        "well": SRPetArtThing(width: 9.3, height: 11.3, shift: 0.3, scale: 1, top: 11.4, spin: "arm", picture: .init(9.959, 12.491, -0.133, -0.843), layers: [
            .init("rope", 0.513, 0.274, 0.017, 0.5, 0.001),
            .init("bucket", 0.513, 0.822, 0.229, 0.5, 0.94),
            .init("front", 0.556, 0.597, 0.721, 0.5, 0.5),
            .init("arm", 0.895, 0.254, 0.033, 0.514, 0.061),
            .init("grip", 0.957, 0.391, 0.137, 0.498, 0.495)
        ]),
        "meter": SRPetArtThing(width: 6.6, height: 12.5, shift: 0, scale: 1, top: 12.4, spin: "knob", picture: .init(7.817, 13.276, -0.247, -0.506), layers: [
            .init("mark", 0.353, 0.516, 0.085, 0.502, 0.48),
            .init("knob", 0.425, 0.816, 0.222, 0.5, 0.517)
        ]),
        "radio": SRPetArtThing(width: 11, height: 13.5, shift: 0, scale: 1, top: 10, spin: "knob", picture: .init(12.092, 14.368, -0.049, -0.614), layers: [
            .init("horn", 0.268, 0.697, 0.352, 0.501, 0.499),
            .init("needle", 0.659, 0.625, 0.012, 0.5, 0.498),
            .init("knob", 0.673, 0.826, 0.199, 0.5, 0.5)
        ]),
        "boat": SRPetArtThing(width: 16.4, height: 12.3, shift: 0.5, scale: 0.72, top: 11.5, mouth: 4, picture: .init(17.098, 11.309, 0.608, -0.838), layers: [
            .init("smoke", 0.436, -0.033, 0.119, 0.503, 0.499)
        ]),
        "seal": SRPetArtThing(width: 8.4, height: 8.7, shift: 0, scale: 1, top: 9, picture: .init(8.483, 2.679, -0.004, -1.007), layers: [
            .init("stamp", 0.5, 0.106, 0.533, 0.499, 0.918)
        ]),
        "crate": SRPetArtThing(width: 8.4, height: 5.4, shift: 0, scale: 1, top: 5.4, mouth: 5, picture: .init(10.051, 6.209, -0.286, -0.595)),
        "column": SRPetArtThing(width: 3.4, height: 12, shift: 0, scale: 1, top: 12, picture: .init(4.36, 12.828, -0.077, -0.56)),
        "doll": SRPetArtThing(width: 6.8, height: 10.4, shift: 0, scale: 0.95, top: 10.4, picture: .init(6.906, 11.263, 0, -0.757)),
        "robot": SRPetArtThing(width: 8.6, height: 13.7, shift: 0, scale: 0.82, top: 13.4, spin: "key", picture: .init(6.515, 8.913, -0.091, -0.733), layers: [
            .init("key", 1.134, 0.31, 0.465, 0.426, 0.486),
            .init("left", 0.048, 0.071, 0.267, 0.685, 0.04),
            .init("right", 1.011, 0.084, 0.301, 0.3, 0.037),
            .init("head0", 0.513, -0.209, 0.893, 0.498, 0.676),
            .init("head1", 0.513, -0.209, 0.887, 0.506, 0.676),
            .init("head2", 0.513, -0.209, 0.849, 0.515, 0.677),
            .init("head3", 0.513, -0.209, 0.777, 0.522, 0.678),
            .init("head4", 0.513, -0.209, 0.732, 0.487, 0.679),
            .init("eye", 0.253, -0.249, 0.261, 0.5, 0.5)
        ]),
        "projector": SRPetArtThing(width: 10.8, height: 13.2, shift: 0, scale: 0.82, top: 13, spin: "reel", picture: .init(9.527, 10.713, -0.238, -0.383), layers: [
            .init("beam", 0.139, 0.438, 0.961, 1.001, 0.554),
            .init("reel2", 0.848, 0.067, 0.627, 0.5, 0.5),
            .init("reel", 0.305, -0.009, 0.608, 0.5, 0.5)
        ])
    ]

    /// p 是缺的那块，c 是纸，x 是球、饼干、水滴。
    static let smalls: [String: SRPetArtSmall] = [
        "p:crank": SRPetArtSmall(ratio: 1.371, height: 1.621),
        "p:knob": SRPetArtSmall(ratio: 1.106, height: 1.562),
        "p:hand": SRPetArtSmall(ratio: 0.779, height: 2.513),
        "p:rope": SRPetArtSmall(ratio: 1.067, height: 2.067),
        "p:wing": SRPetArtSmall(ratio: 0.95, height: 1.955),
        "p:film": SRPetArtSmall(ratio: 1.263, height: 2.29),
        "p:lens": SRPetArtSmall(ratio: 1.017, height: 2.009),
        "p:stamp": SRPetArtSmall(ratio: 1.481, height: 1.509),
        "p:key": SRPetArtSmall(ratio: 0.725, height: 2.902),
        "p:ring": SRPetArtSmall(ratio: 0.842, height: 2.009),
        "p:leaf": SRPetArtSmall(ratio: 0.742, height: 2.567),
        "p:bulb": SRPetArtSmall(ratio: 0.717, height: 1.897),
        "p:bucket": SRPetArtSmall(ratio: 0.8, height: 2.12),
        "p:brush": SRPetArtSmall(ratio: 0.708, height: 2.96),
        "p:coin": SRPetArtSmall(ratio: 1.026, height: 1.786),
        "p:windkey": SRPetArtSmall(ratio: 0.875, height: 2.513),
        "p:needle": SRPetArtSmall(ratio: 0.667, height: 1.955),
        "c:note": SRPetArtSmall(ratio: 1.481, height: 1.3),
        "c:ticket": SRPetArtSmall(ratio: 1.481, height: 1.3),
        "c:card": SRPetArtSmall(ratio: 1.481, height: 1.3),
        "c:letter": SRPetArtSmall(ratio: 1.481, height: 1.3),
        "c:poster": SRPetArtSmall(ratio: 0.733, height: 1.7),
        "c:sketch": SRPetArtSmall(ratio: 0.733, height: 1.7),
        "c:notice": SRPetArtSmall(ratio: 1.481, height: 1.3),
        "x:ball-paper": SRPetArtSmall(ratio: 1.132, height: 1.055),
        "x:ball-cyber": SRPetArtSmall(ratio: 1, height: 1.24),
        "x:ball-survival": SRPetArtSmall(ratio: 1, height: 1.24),
        "x:ball-stardust": SRPetArtSmall(ratio: 1.008, height: 1.24),
        "x:cookie": SRPetArtSmall(ratio: 1.026, height: 1.49),
        "x:drop": SRPetArtSmall(ratio: 0.575, height: 1.9, rise: 0.15)
    ]

    static let heldHeights: [String: Double] = [
        "crank": 0.334, "knob": 0.322, "hand": 0.518, "rope": 0.426, "wing": 0.403, "film": 0.472, "lens": 0.414, "stamp": 0.311, "key": 0.598, "ring": 0.414, "leaf": 0.529, "bulb": 0.391, "bucket": 0.437, "brush": 0.61, "coin": 0.368, "windkey": 0.518, "needle": 0.403
    ]
}

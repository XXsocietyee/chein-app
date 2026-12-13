import Foundation

/// Worker C English (play-lead, play-sensor, play-merchant, play-circle). Wired into `L20EN.table`.
enum L20ENFidC {
    static let extra: [String: String] = [
        "正在处理": "Working on it",
        "体感小游戏 · 完成": "Motion game · done",
        "城瘾": "Chein",
        "到站，盖印": "Arrived · stamped",
        "盖了一枚城瘾": "A Chein seal is stamped"
    ]
}

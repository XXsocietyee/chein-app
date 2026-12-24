import Foundation

/// 宠物模式里树、门、钟、零件、纸、球的图放在哪。都是从网页的立体模型拍下来的，和小程序是同一批。
/// 地址只在这里写一次。换图就换一个新前缀，不往旧的上面盖：手机里存着的图是按地址认的。
enum SRPetArtSource {
    static let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261223/ground-1/"

    /// 四套灯光。画在地上的跟着地面走；按钮里和故事页角落头顶那张用 pic。
    enum Lighting: String, CaseIterable, Sendable { case paper, snow, night, pic }
    static func lighting(_ look: DGLook) -> Lighting {
        switch look { case .paper: .paper; case .survival: .snow; case .cyber, .stardust: .night }
    }

    /// 代号「o:clock」对着文件「o-clock」。只认表里有的，写错的、作者自己起名的一律没有图。
    static func file(_ code: String) -> String? {
        guard SRPetArtTable.has(code) else { return nil }
        return code.replacingOccurrences(of: ":", with: "-")
    }
    /// 会动的那一层。两个片盘是同一张图。
    static func file(_ code: String, layer: String) -> String? {
        file(code).map { "\($0)-\(layer == "reel2" ? "reel" : layer)" }
    }
    /// 按钮里那张：分了层的东西另有一张拼好的。球、饼干、水滴没有按钮用的图。
    static func buttonFile(_ code: String) -> String? {
        guard !code.hasPrefix("x:"), let name = file(code) else { return nil }
        return SRPetArtTable.thing(code)?.layers.isEmpty == false ? name + "-all" : name
    }
    static func url(_ file: String, _ lighting: Lighting) -> URL? { URL(string: "\(base)\(lighting.rawValue)/\(file).webp") }

    /// 每一帧都要用，先拼好，不在画的时候拼字。
    static let names: [String: (base: String, layers: [String])] = {
        var out: [String: (base: String, layers: [String])] = [:]
        for code in SRPetArtTable.smalls.keys + SRPetArtTable.things.keys.map({ thing($0) }) {
            guard let base = file(code) else { continue }
            out[code] = (base, (SRPetArtTable.thing(code)?.layers ?? []).compactMap { file(code, layer: $0.name) })
        }
        return out
    }()

    /// 一样东西要用到的全部图，底图在最前。
    static func files(_ code: String) -> [String] {
        guard let n = names[code] else { return [] }
        return n.layers.reduce(into: [n.base]) { if !$0.contains($1) { $0.append($1) } }
    }

    /// 立着的东西、缺的那块、纸各自的代号。纸里没有邮票那一张，邮票算零件。
    static func thing(_ name: String) -> String { "o:" + name }
    static func item(_ name: String) -> String { SRPetArtTable.has("c:" + name) ? "c:" + name : "p:" + name }
    static func ball(_ look: DGLook) -> String { "x:ball-" + look.rawValue }
    static let cookie = "x:cookie", drop = "x:drop"
}

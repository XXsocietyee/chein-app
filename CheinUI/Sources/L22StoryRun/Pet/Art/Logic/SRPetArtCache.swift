import Foundation

/// 图按要画的大小解：原图最长边 480、240、120，用不着那么大就解一半、四分之一，省内存。
enum SRPetArtDetail: Int, Comparable, Sendable {
    case quarter = 4, half = 2, full = 1
    static func < (a: Self, b: Self) -> Bool { a.rawValue > b.rawValue }

    /// 要画 pixels 个像素宽，原图 native 个像素宽。
    static func need(pixels: Double, native: Double) -> SRPetArtDetail {
        guard pixels.isFinite, native > 0 else { return .full }
        return pixels <= native / 4 ? .quarter : pixels <= native / 2 ? .half : .full
    }
    /// 底图有几个像素宽，从最长边倒着算。一样东西的各层跟底图解得一样细，叠起来才一样清楚。
    static func nativeWidth(_ code: String) -> Double {
        if let t = SRPetArtTable.thing(code) { return t.picture.width >= t.picture.height ? 480 : 480 * t.picture.width / t.picture.height }
        guard let s = SRPetArtTable.small(code) else { return 0 }
        let long = code.hasPrefix("x:") ? 120.0 : 240
        return s.ratio >= 1 ? long : long * s.ratio
    }
}

/// 解好的图留到多少为止。超了就放最久没画过的；这一帧正画着的绝不放，免得闪。
struct SRPetArtCache: Equatable, Sendable {
    static let budget = 12_000_000
    private(set) var bytes = 0
    private var held: [String: (bytes: Int, used: Int)] = [:]
    var files: Set<String> { Set(held.keys) }

    mutating func use(_ file: String, frame: Int) { held[file]?.used = frame }
    /// 返回该放掉的。
    mutating func add(_ file: String, bytes size: Int, frame: Int) -> [String] {
        bytes += size - (held[file]?.bytes ?? 0); held[file] = (size, frame)
        return bytes > Self.budget ? drop(before: frame - 1, downTo: Self.budget) : []
    }
    /// 收到内存警告：只留正在画的。
    mutating func trim(frame: Int) -> [String] { drop(before: frame - 1, downTo: 0) }
    mutating func clear() { held = [:]; bytes = 0 }

    private mutating func drop(before frame: Int, downTo limit: Int) -> [String] {
        var out: [String] = []
        for (file, one) in held.filter({ $0.value.used < frame }).sorted(by: { $0.value.used == $1.value.used ? $0.key < $1.key : $0.value.used < $1.value.used }) {
            guard bytes > limit else { break }
            held[file] = nil; bytes -= one.bytes; out.append(file)
        }
        return out
    }
    static func == (a: Self, b: Self) -> Bool { a.bytes == b.bytes && a.files == b.files }
}

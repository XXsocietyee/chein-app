import Foundation
import SRCore

/// 背景里要算的部分：天气、星空、闪电、街景的地址。数值照小程序线上那份（`proto-world.js`、`weather-live.js`、`city-bg.js`）。
/// 全是时间和编号的函数，不存状态：同一刻画多少次都一样，停住、回来都不跳。
public enum SkinScene {
    public struct Cloud: Equatable, Sendable { public var top: RGBA, base: RGBA, cover: Double }
    public struct Weather: Equatable, Sendable {
        public var sky: [RGBA], cloud: Cloud? = nil
        /// 盖在天上的一层，字才看得清：最上面透，四成高以下全盖上。
        public var veil: RGBA
        public var drops = 0, flakes = 0, hasBolt = false, hasSun = false, hasHaze = false
        /// 雨丝斜多少；小雨慢、短。
        public var slant = 0.5, isLight = false
    }

    /// 配色就是天气：黄晴、蓝雪、默认雷暴、红雨、白雾。
    public static func weather(_ skin: Skin) -> Weather? {
        guard skin.look == .survival else { return nil }
        func veil(_ r: Int, _ g: Int, _ b: Int, _ a: Double) -> RGBA { RGBA(UInt32(r << 16 | g << 8 | b), a) }
        func sky(_ hex: UInt32...) -> [RGBA] { hex.map { RGBA($0) } }
        switch skin.palette {
        case .yellow: return Weather(sky: sky(0x2D5A9C, 0x4E7DBC, 0xA6C0E2), veil: veil(13, 31, 66, 0.34), hasSun: true)
        case .blue: return Weather(sky: sky(0xAFC4DF, 0x7D93AF, 0x5C7390), cloud: Cloud(top: RGBA(0xEEF3FA), base: RGBA(0xC9D4E3), cover: 0.34), veil: veil(13, 23, 41, 0.42), flakes: 230)
        case .standard: return Weather(sky: sky(0x1A2233, 0x10172A, 0x090D18), cloud: Cloud(top: RGBA(0x4A5672), base: RGBA(0x161D2E), cover: 0.44), veil: veil(4, 6, 14, 0.22), drops: 170, hasBolt: true)
        case .red: return Weather(sky: sky(0x7C98B6, 0x557290, 0x3D566F), cloud: Cloud(top: RGBA(0xC3CFDC), base: RGBA(0x7A8EA3), cover: 0.3), veil: veil(14, 26, 40, 0.3), drops: 54, slant: 0.16, isLight: true)
        // 雾天的纱 0.6：业主定过，网页的 0.34 字看不清
        case .white: return Weather(sky: sky(0xBDB9AE, 0xC1C5C4, 0x7B8784), veil: veil(240, 242, 240, 0.6), hasHaze: true)
        }
    }

    /// 0～1，同一个编号永远同一个数。
    public static func chance(_ i: Int) -> Double {
        var a = UInt32(truncatingIfNeeded: i &* 0x6D2B79F5 &+ 0x1D872B41)
        a = (a ^ a >> 15) &* (1 | a)
        a = (a &+ (a ^ a >> 7) &* (61 | a)) ^ a
        return Double(a ^ a >> 14) / 4294967296
    }

    /// 从 0 起折回到 0..<span，负数也对。
    public static func wrap(_ v: Double, _ span: Double) -> Double { let m = v.truncatingRemainder(dividingBy: span); return m < 0 ? m + span : m }

    // MARK: 星空

    public static let starCount = 220
    public struct Star: Equatable, Sendable { public var x: Double, y: Double, radius: Double, alpha: Double, isWarm: Bool }
    /// 星星在一个立体盒子里，镜头一直往前飞。往下读得越多飞得越深，读到越后面镜头越低；手机倾斜是四下看。出了画面是 nil。
    public static func star(_ i: Int, width: Double, height: Double, time: Double, scrolled: Double = 0, read: Double = 0, tiltX: Double = 0, tiltY: Double = 0) -> Star? {
        let z = wrap(chance(i) * 3000 - 60 * time - 2 * scrolled, 3000) + 1, born = pow(chance(i + 3000), 3)
        let x = ((chance(i + 1000) - 0.5) * 3200 - tiltX * 150) / z * 300 + width / 2
        let y = ((chance(i + 2000) - 0.5) * 3200 - tiltY * 100 + read * 120) / z * 300 + height / 2
        guard (-20...width + 20).contains(x), (-20...height + 20).contains(y) else { return nil }
        let near = 1 - z / 3000, size = 0.35 + near * near * 3.2 + born * 1.1
        let alpha = min(1, 0.18 + near * 1.2) * (0.6 + 0.4 * sin(time * 1.3 + chance(i + 4000) * 6.28)) * (0.6 + born * 0.4)
        return Star(x: x, y: y, radius: size > 1.6 ? min(size, 2.4) * 0.55 : size, alpha: alpha, isWarm: chance(i + 5000) < 0.08)
    }

    /// 每 14 秒一格，格里随便哪一刻划过一颗流星，走 1.1 秒。
    public static func meteor(time: Double) -> (x: Double, y: Double, progress: Double)? {
        let slot = Int(time / 14), start = Double(slot) * 14 + 1 + chance(slot + 60000) * 11, k = (time - start) / 1.1
        return (0...1).contains(k) ? (0.3 + chance(slot + 61000) * 0.7, chance(slot + 62000) * 0.45, k) : nil
    }

    // MARK: 雷

    /// 20 秒一格，一格打一次。`level` 是整屏亮到几成；`bolt` 是这一次的编号，拿它画出同一道闪电。
    public static func strike(time: Double) -> (level: Double, bolt: Int)? {
        let slot = Int(time / 20), since = time - (Double(slot) * 20 + 4 + chance(slot + 70000) * 12)
        guard since >= 0, since < 0.6 else { return nil }
        // 六成是三连闪，其余两连。一秒不超过三下
        let beats = chance(slot + 71000) < 0.6 ? [0, 0.09 + chance(slot + 72000) * 0.06, 0.26 + chance(slot + 73000) * 0.1] : [0, 0.12]
        let level = beats.map { b in let d = since - b; return d < 0 || d >= 0.2 ? 0 : d < 0.03 ? 1 : 1 - (d - 0.03) / 0.17 }.max()!
        return level > 0 ? (level, slot) : nil
    }

    /// 一道闪电：主干和几根叉。坐标是屏幕上的点。
    public static func bolt(_ id: Int, width: Double, height: Double) -> [[(x: Double, y: Double)]] {
        var n = id &* 977 &+ 80000
        func next() -> Double { n += 1; return chance(n) }
        var x = width * (0.2 + next() * 0.65), y = 0.0, trunk = [(x: x, y: y)], forks: [[(x: Double, y: Double)]] = []
        while y < height * 0.92 {
            y += 14 + next() * 24; x += (next() - 0.5) * 34
            trunk.append((x, y))
            if next() < 0.3 {
                var fx = x, fy = y, fork = [(x: x, y: y)]
                for _ in 0..<4 { fx += (next() < 0.5 ? -1 : 1) * (10 + next() * 22); fy += 16 + next() * 22; fork.append((fx, fy)) }
                forks.append(fork)
            }
        }
        return [trunk] + forks
    }

    // MARK: 街景

    /// 城市的街是预先渲染好的图和循环片，在服务器上。作者的名字必须跟着出现。
    public enum Street {
        public enum Reading: Equatable, Sendable {
            case flat, own(URL), street
        }

        /// play-look._syncCityFrame and playrun/story/backdrop. Never borrow
        /// another chapter's artwork when this one has no picture.
        public static func reading(dice: Bool, chapter: URL?, topic: URL?) -> Reading {
            if dice { return .flat }
            if let own = chapter ?? topic { return .own(own) }
            return .street
        }

        public static let credit = "Littlest Tokyo · Glen Fox · CC BY 4.0"
        static let base = URL(string: "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/city/")!
        /// 每个时段三张，按章换。
        public static func still(_ palette: Palette, chapter: Int) -> URL { base.appendingPathComponent("city-\(palette.rawValue)-\((chapter % 3 + 3) % 3).jpg") }
        public static func loop(_ palette: Palette) -> URL { base.appendingPathComponent("city-\(palette.rawValue)-loop.mp4") }
        /// 盖在街上的两层：整屏、正中读字的一栏。
        public static func veil(_ palette: Palette) -> (all: Double, column: Double) {
            switch palette {
            case .white: (0.36, 0.30)
            case .yellow: (0.30, 0.28)
            case .standard: (0.20, 0.22)
            case .blue: (0.24, 0.24)
            case .red: (0.22, 0.24)
            }
        }
    }
}

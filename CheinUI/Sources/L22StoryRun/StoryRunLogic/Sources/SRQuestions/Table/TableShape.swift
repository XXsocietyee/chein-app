import Foundation
import SRCore
import SRSkins

// 证据表画出来的形状和颜色。照小程序 q-table/engine/draw.js：
// 纸本是手画格子的一张纸，末世是凿在石板上的表，星尘是印在相纸上的表，城市是一块屏幕。

/// 每套主题的用色：板子的底、字、标记、标记上的字、边框、冷光、错。
public struct QZTableInk: Equatable, Sendable {
    public var plate: RGBA, text: RGBA, head: RGBA, mark: RGBA, onMark: RGBA, rim: RGBA, wire: RGBA, wrong: RGBA
    /// 写在板子外面的规则。
    public var rule: RGBA
    public init(_ skin: Skin) {
        func light(_ c: RGBA) -> Double { c.r * 0.3 + c.g * 0.59 + c.b * 0.11 }
        let white = RGBA(0xffffff)
        text = skin.deep; head = skin.deep; rule = skin.deep; rim = skin.ground; wire = skin.deep
        switch skin.look {
        case .paper:
            plate = skin.isLight ? skin.ground.mixed(RGBA(0xfffdf4), 0.62) : skin.ground.mixed(white, 0.1)
            // 太深的色笔换成红的，和底太近换成金的
            mark = skin.isLight && light(skin.accent) < 0.2 ? RGBA(0xA8321F) : abs(light(skin.accent) - light(skin.ground)) < 0.16 ? skin.gold : skin.accent
            onMark = skin.deep; wrong = mark
        case .survival:
            plate = skin.isLight ? skin.ground.mixed(white, 0.26) : skin.ground.mixed(RGBA(0x8b9390), 0.2)
            // 和圆形句号同一种醒目的橙
            mark = QZChoiceDotPage.stop(skin); onMark = QZChoiceDotPage.of(skin, 0).ink; wrong = mark
        case .cyber:
            plate = RGBA(0x0a0c14); text = RGBA(0xdfe9f5); wire = RGBA(0x7fd4ff); rim = RGBA(0x2b303c); head = wire
            mark = skin.neon; onMark = white; wrong = mark; rule = skin.ink
        case .stardust:
            plate = RGBA(0x0f1113); text = RGBA(0xeef0ee); head = RGBA(0xb9bdb9); rim = RGBA(0xf1f0ea)
            mark = RGBA(0xf4f5f2); onMark = plate; wrong = RGBA(0xe5482d); rule = skin.ink
        }
    }
}

public enum QZTableShape {
    public static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = QZEase.clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
    /// 手画的那一点歪。
    static func rough(_ s: Double, _ a: Double) -> Double { QZOrderNoise.soft(s * 1.7 + a * 37, a * 91) - 0.5 }

    /// 板子的外形：纸是毛边，石头崩了角。相纸和屏幕是直的，回空的。
    public static func outline(_ look: Look, _ r: QZRect) -> [QZPoint] {
        guard look == .paper || look == .survival else { return [] }
        let k = look == .survival ? 5.0 : 3.4, s = look == .survival ? 13.0 : 5.0
        var out: [QZPoint] = []
        for i in stride(from: 0, through: r.width, by: s) { out.append(QZPoint(r.x + i, r.y + rough(i, 1) * k)) }
        for i in stride(from: 0, through: r.height, by: s) { out.append(QZPoint(r.x + r.width + rough(i, 2) * k, r.y + i)) }
        for i in stride(from: r.width, through: 0, by: -s) { out.append(QZPoint(r.x + i, r.y + r.height + rough(i, 3) * k)) }
        for i in stride(from: r.height, through: 0, by: -s) { out.append(QZPoint(r.x + rough(i, 4) * k, r.y + i)) }
        return out
    }
    /// 一条格线，`k` 画到哪。
    public static func ruled(_ look: Look, from x0: Double, to x1: Double, y: Double, _ k: Double) -> [QZPoint] {
        let end = QZEase.mix(x0, x1, k)
        guard look == .paper || look == .survival else { return [QZPoint(x0, y), QZPoint(end, y)] }
        return stride(from: x0, through: end, by: 9).map { QZPoint($0, y + rough($0, y) * (look == .paper ? 1.7 : 1.2)) }
    }
    /// 纸上用色笔圈的那一圈，`u` 圈到哪，最后多搭上一点。
    public static func ring(_ r: QZRect, _ u: Double) -> [QZPoint] {
        let cx = r.x + r.width / 2, cy = r.y + r.height / 2, last = Int((72 * u * 1.06).rounded(.down))
        guard last > 0 else { return [] }
        return (0...last).map { i in
            let n = Double(i), a = -2.6 + n / 72 * .pi * 2, q = cos(a), s = sin(a), e = 1 + rough(n * 6, 9) * 0.05 - n * 0.0002
            return QZPoint(cx + (q < 0 ? -1 : 1) * pow(abs(q), 0.34) * (r.width / 2 - 1) * e, cy + (s < 0 ? -1 : 1) * pow(abs(s), 0.5) * (r.height / 2 - 2) * e)
        }
    }
    /// 选中从手指那里往两边铺到哪。
    public static func spread(_ r: QZRect, from start: Double, _ u: Double) -> (left: Double, right: Double) {
        let far = u * max(start - r.x, r.x + r.width - start) + 2
        return (max(r.x, start - far), min(r.x + r.width, start + far))
    }
    /// 石头上刷的那一块漆。
    public static func paint(_ r: QZRect, left: Double, right: Double) -> [QZPoint] {
        guard right > left else { return [] }
        return stride(from: 0, through: right - left, by: 11).map { QZPoint(left + $0, r.y + 2 + rough($0, 5) * 4) }
            + stride(from: right - left, through: 0, by: -11).map { QZPoint(left + $0, r.y + r.height - 2 + rough($0, 6) * 4) }
    }
    /// 划掉的那一道，`k` 划到哪。`offset` 往下错开多少，`tilt` 斜多少。
    public static func gash(_ look: Look, _ r: QZRect, _ k: Double, direction: Double, offset: Double, tilt: Double) -> [QZPoint] {
        guard k > 0.01 else { return [] }
        let n = max(2, Int((k * 34).rounded(.up))), jag = look == .cyber ? 0 : look == .survival ? 5.0 : 3.0
        return (0...n).map { i in
            let u = k * Double(i) / Double(n), along = 8 + u * (r.width - 16)
            return QZPoint(direction < 0 ? r.x + r.width - along : r.x + along,
                           r.y + r.height / 2 + offset + (u - 0.5) * tilt * direction + (jag == 0 ? 0 : rough(u * 300, 7 + r.y * 0.01) * jag))
        }
    }
    /// 没对上的那条规则底下的线。
    public static func underline(_ look: Look, x: Double, y: Double, width: Double, seed: Int) -> [QZPoint] {
        stride(from: 0, through: max(0, width), by: 7).map { QZPoint(x + $0, y + (look == .cyber ? 0 : rough($0, Double(seed)) * 2.4)) }
    }

    /// 底纹那张图，256 见方，每点四个数（白或黑，乘好透明度）：纸的纤维、石头的麻面、相纸的银粒。
    public static let grain = 256
    public static func texture(_ look: Look) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: grain * grain * 4)
        for y in 0..<grain {
            for x in 0..<grain {
                let a = Double(x), b = Double(y), n = QZOrderNoise.white(a * 3, b * 3) - 0.5
                let v: Double, k: Double
                switch look {
                case .survival: v = (QZOrderNoise.soft(a * 2, b * 2) - 0.5) * 0.75 + n * 0.45; k = 105
                case .paper: v = (QZOrderNoise.soft(a * 2, b * 10) - 0.5) * 0.45 + n * 0.12; k = 78
                case .stardust, .cyber: v = n * 0.42; k = 70
                }
                let alpha = UInt8(min(255, abs(v) * k)), i = (y * grain + x) * 4, c: UInt8 = v > 0 ? alpha : 0
                out[i] = c; out[i + 1] = c; out[i + 2] = c; out[i + 3] = alpha
            }
        }
        return out
    }
}

/// 板子和每一行现在在哪。答对以后收成表头加那一行。
public struct QZTableBoxes: Equatable, Sendable {
    public var top: Double, height: Double, rows: [QZRect]
    /// 成品四周多带一点影子。
    public static let margin = 18.0
    public init(_ b: QZTableBoard) {
        let l = b.layout, u = b.win, all = l.headHeight + l.viewHeight, last = b.selected.map { l.rows[$0].height + 8 } ?? 0
        height = QZEase.mix(all, l.headHeight + last, u) + 6
        top = QZEase.mix(l.tableTop, l.tableTop + (all - l.headHeight - last) * 0.36, u)
        var y = top + l.headHeight - b.scroll * (1 - u)
        rows = l.rows.indices.map { i in
            let h = i == b.selected ? QZEase.mix(l.rows[i].height, last, u) : l.rows[i].height * (1 - u)
            defer { y += h }
            return QZRect(x: l.x, y: y, width: l.width, height: h)
        }
    }
    /// 成品在屏幕上的位置，连着影子。
    public func keepsake(width: Double) -> QZRect { QZRect(x: 0, y: top - Self.margin, width: width, height: height + Self.margin * 2 + 6) }
}

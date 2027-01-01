import Foundation

/// 朝向。x y z w，w 是实部，和网页同一种写法。
struct SRQuat: Equatable, Sendable {
    var x: Double, y: Double, z: Double, w: Double
    static let identity = SRQuat(x: 0, y: 0, z: 0, w: 1)

    init(x: Double, y: Double, z: Double, w: Double) { self.x = x; self.y = y; self.z = z; self.w = w }

    /// axis 要是单位长。
    init(axis: DGVec3, angle: Double) {
        let s = sin(angle / 2)
        self.init(x: axis.x * s, y: axis.y * s, z: axis.z * s, w: cos(angle / 2))
    }

    /// 三根互相垂直的轴拼成一个朝向：右、上、正面。
    init(right r: DGVec3, up u: DGVec3, normal n: DGVec3) {
        let t = r.x + u.y + n.z
        if t > 0 {
            let s = sqrt(t + 1) * 2
            self.init(x: (u.z - n.y) / s, y: (n.x - r.z) / s, z: (r.y - u.x) / s, w: s / 4)
        } else if r.x > u.y && r.x > n.z {
            let s = sqrt(1 + r.x - u.y - n.z) * 2
            self.init(x: s / 4, y: (u.x + r.y) / s, z: (n.x + r.z) / s, w: (u.z - n.y) / s)
        } else if u.y > n.z {
            let s = sqrt(1 + u.y - r.x - n.z) * 2
            self.init(x: (u.x + r.y) / s, y: s / 4, z: (n.y + u.z) / s, w: (n.x - r.z) / s)
        } else {
            let s = sqrt(1 + n.z - r.x - u.y) * 2
            self.init(x: (n.x + r.z) / s, y: (n.y + u.z) / s, z: s / 4, w: (r.y - u.x) / s)
        }
    }

    /// 把 u 转到 v 的最短一转，两个都是单位长。
    init(from u: DGVec3, to v: DGVec3) {
        let c = SRDieMath.cross(u, v), s = SRDieMath.length(c), d = SRDieMath.dot(u, v)
        if s < 1e-9 {
            self = d > 0 ? .identity : SRQuat(axis: DGVec3(1, 0, 0), angle: .pi)
        } else {
            self.init(axis: SRDieMath.unit(c), angle: atan2(s, d))
        }
    }

    static func * (a: SRQuat, b: SRQuat) -> SRQuat {
        SRQuat(x: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
               y: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
               z: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
               w: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z)
    }

    var inverse: SRQuat {
        let n = x * x + y * y + z * z + w * w
        guard n > 0 else { return .identity }
        return SRQuat(x: -x / n, y: -y / n, z: -z / n, w: w / n)
    }

    var normalized: SRQuat {
        let l = (x * x + y * y + z * z + w * w).squareRoot()
        guard l > 0 else { return .identity }
        return SRQuat(x: x / l, y: y / l, z: z / l, w: w / l)
    }

    func rotate(_ v: DGVec3) -> DGVec3 {
        let tx = 2 * (y * v.z - z * v.y), ty = 2 * (z * v.x - x * v.z), tz = 2 * (x * v.y - y * v.x)
        return DGVec3(v.x + w * tx + y * tz - z * ty, v.y + w * ty + z * tx - x * tz, v.z + w * tz + x * ty - y * tx)
    }

    func dot(_ o: SRQuat) -> Double { x * o.x + y * o.y + z * o.z + w * o.w }

    /// 两个朝向差多少弧度，0…π。
    func angle(to o: SRQuat) -> Double {
        // 角度很小时反余弦不准，用差的虚部算。
        let d = inverse * o, s = (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot()
        return 2 * atan2(s, abs(d.w))
    }

    /// 直着连过去再收回单位长，两头慢中间快：原地转身用它，和网页一样。
    func blend(to o: SRQuat, _ t: Double) -> SRQuat {
        let k = dot(o) < 0 ? -1.0 : 1.0
        return SRQuat(x: x + (o.x * k - x) * t, y: y + (o.y * k - y) * t, z: z + (o.z * k - z) * t, w: w + (o.w * k - w) * t).normalized
    }

    /// 球面插值，走近的那一边。
    func slerp(to o: SRQuat, _ t: Double) -> SRQuat {
        var b = o, c = dot(o)
        if c < 0 { b = SRQuat(x: -o.x, y: -o.y, z: -o.z, w: -o.w); c = -c }
        var p = 1 - t, q = t
        if c < 0.9995 {
            let a = acos(c), s = sin(a)
            p = sin((1 - t) * a) / s
            q = sin(t * a) / s
        }
        return SRQuat(x: x * p + b.x * q, y: y * p + b.y * q, z: z * p + b.z * q, w: w * p + b.w * q).normalized
    }
}

/// 只给骰子用的几个算式。不写成 DGVec3 的运算符，免得和同一个模块里别人的撞名。
enum SRDieMath {
    static func dot(_ a: DGVec3, _ b: DGVec3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
    static func cross(_ a: DGVec3, _ b: DGVec3) -> DGVec3 {
        DGVec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
    }
    static func length(_ a: DGVec3) -> Double { dot(a, a).squareRoot() }
    static func unit(_ a: DGVec3) -> DGVec3 {
        let l = length(a)
        return l > 0 ? DGVec3(a.x / l, a.y / l, a.z / l) : a
    }
    static func add(_ a: DGVec3, _ b: DGVec3, _ k: Double = 1) -> DGVec3 { DGVec3(a.x + b.x * k, a.y + b.y * k, a.z + b.z * k) }
    static func sub(_ a: DGVec3, _ b: DGVec3) -> DGVec3 { DGVec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    static func scale(_ a: DGVec3, _ k: Double) -> DGVec3 { DGVec3(a.x * k, a.y * k, a.z * k) }
    static func mix(_ a: DGVec3, _ b: DGVec3, _ t: Double) -> DGVec3 { DGVec3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t) }
    static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { v < lo ? lo : v > hi ? hi : v }
    static func ease(_ t: Double) -> Double { let u = clamp(t, 0, 1); return u * u * (3 - 2 * u) }
}

import Foundation

/// 一个面：几号、三个角（逆时针）、朝外的方向、数字的上方。
struct SRDieFace: Equatable, Sendable {
    var number: Int
    var corners: [Int]
    var normal: DGVec3
    var up: DGVec3
    /// 这一面自己的坐标架。
    var frame: SRQuat { SRQuat(right: SRDieMath.cross(up, normal), up: up, normal: normal) }
}

/// 二十面体本身：角、面、几号在哪。编号和网页 die.js 一模一样。
enum SRDieGeometry {
    /// 玩家那颗的大小（中心到角）。
    static let radius = 2.05
    /// 从人的高度看过去，视线抬高这么多弧度。
    static let gaze = 0.36
    /// 1～5 围着的那个角。
    static let cap = 0

    static let vertices: [DGVec3] = {
        let phi = (1 + 5.0.squareRoot()) / 2, l = (1 + phi * phi).squareRoot()
        var out: [DGVec3] = []
        for a in [1.0, -1.0] {
            for b in [phi, -phi] {
                out.append(DGVec3(0, a / l, b / l))
                out.append(DGVec3(a / l, b / l, 0))
                out.append(DGVec3(b / l, 0, a / l))
            }
        }
        return out
    }()

    static let faces: [SRDieFace] = build()
    /// 按点数取：下标 1…20，0 不用。
    static let byNumber: [SRDieFace] = {
        var out = [faces[0]]
        for n in 1...20 { out.append(faces.first { $0.number == n }!) }
        return out
    }()
    /// 中心到面有多远（角到中心是 1）。平放时中心就这么高。
    static let inner = SRDieMath.dot(vertices[faces[0].corners[0]], faces[0].normal)

    private static func build() -> [SRDieFace] {
        typealias M = SRDieMath
        let vx = vertices, phi = (1 + 5.0.squareRoot()) / 2, edge = 2 / (1 + phi * phi).squareRoot() + 1e-6
        func near(_ i: Int, _ j: Int) -> Bool { M.length(M.sub(vx[i], vx[j])) < edge }
        var o: [SRDieFace] = []
        for i in 0..<12 {
            for j in (i + 1)..<12 where near(i, j) {
                for k in (j + 1)..<12 where near(i, k) && near(j, k) {
                    let n = M.unit(M.add(M.add(vx[i], vx[j]), vx[k]))
                    let out = M.dot(M.cross(M.sub(vx[j], vx[i]), M.sub(vx[k], vx[i])), n) >= 0
                    o.append(SRDieFace(number: 0, corners: out ? [i, j, k] : [i, k, j], normal: n, up: n))
                }
            }
        }
        // 1～5 围着同一个角排开；对面两两相加是 21。
        let ax = M.unit(vx[cap]), e1 = M.unit(M.cross(ax, DGVec3(0.3, 0.5, 0.8))), e2 = M.cross(ax, e1)
        func turn(_ i: Int) -> Double { atan2(M.dot(o[i].normal, e2), M.dot(o[i].normal, e1)) }
        func opposite(_ i: Int) -> Int { o.firstIndex { M.dot($0.normal, o[i].normal) < -0.99 }! }
        let petals = o.indices.filter { o[$0].corners.contains(cap) }.sorted { turn($0) > turn($1) }
        for (i, f) in petals.enumerated() {
            let other = opposite(f)
            o[f].number = i + 1
            o[other].number = 20 - i
        }
        var lo = 6
        for i in o.indices where o[i].number == 0 {
            let other = opposite(i)
            o[i].number = lo % 2 == 1 ? lo : 21 - lo
            o[other].number = 21 - o[i].number
            lo += 1
        }
        let inr = M.dot(vx[o[0].corners[0]], o[0].normal)
        func toward(_ corner: Int, _ f: SRDieFace) -> DGVec3 { M.unit(M.add(vx[corner], f.normal, -inr)) }
        for i in o.indices { o[i].up = toward(o[i].corners[0], o[i]) }
        // 那朵花朝人时五个数都尽量正着，所以 1～5 的上方另外挑。
        let q = capRest(faces: o, azimuth: 0)
        for i in o.indices where o[i].number <= 5 {
            o[i].up = o[i].corners.map { toward($0, o[i]) }.max { q.rotate($0).y < q.rotate($1).y }!
        }
        return o
    }

    /// 平放在地上、第 face 面朝着玩家。azimuth：玩家在骰子的哪个方向（从 z 轴往 x 轴转）。
    /// 朝玩家的不是朝天那一面，是侧面一圈里法线离地 19.47 度的那几面，算点数就算它。
    static func rest(face: Int, azimuth: Double) -> SRQuat { rest(face: face, azimuth: azimuth, side: 1) }

    static func rest(face: Int, azimuth az: Double, side: Double) -> SRQuat {
        typealias M = SRDieMath
        let f = byNumber[min(20, max(1, face))]
        var best = SRQuat.identity, score = -9.0
        for d in faces where abs(M.dot(d.normal, f.normal) + 1 / 3.0) <= 0.02 {
            let q = SRQuat(from: d.normal, to: DGVec3(0, -1, 0)), n = q.rotate(f.normal)
            let full = SRQuat(axis: DGVec3(0, 1, 0), angle: az - atan2(n.x, n.z)) * q, u = full.rotate(f.up)
            let s = u.y + side * 0.1 * (u.x * cos(az) - u.z * sin(az))
            if s > score { score = s; best = full }
        }
        return best.normalized
    }

    /// 平放着、1～5 围成的那朵朝着玩家：满五颗幸运时用。
    static func restCap(azimuth: Double) -> SRQuat { capRest(faces: faces, azimuth: azimuth) }

    private static func capRest(faces: [SRDieFace], azimuth az: Double) -> SRQuat {
        typealias M = SRDieMath
        let tip = vertices[cap], one = faces.first { $0.number == 1 }!.normal
        var best = SRQuat.identity, score = -9.0
        for d in faces where abs(M.dot(d.normal, M.unit(tip)) + 0.188) <= 0.02 {
            let q = SRQuat(from: d.normal, to: DGVec3(0, -1, 0)), v = q.rotate(tip)
            let full = SRQuat(axis: DGVec3(0, 1, 0), angle: az - atan2(v.x, v.z)) * q, u = full.rotate(one)
            let s = u.y - 0.02 * (u.x * cos(az) - u.z * sin(az))
            if s > score { score = s; best = full }
        }
        return best.normalized
    }

    /// 现在这个朝向，哪一面正对着看的人；第二个是第二接近的。eye 是从骰子指向眼睛的方向。
    static func facing(_ q: SRQuat, eye: DGVec3) -> [Int] {
        let e = q.inverse.rotate(eye)
        var a = -Double.infinity, b = -Double.infinity, first = 0, second = 0
        for f in faces {
            let d = SRDieMath.dot(f.normal, e)
            if d > a { b = a; second = first; a = d; first = f.number } else if d > b { b = d; second = f.number }
        }
        return [first, second]
    }

    /// 站在 position 的骰子看镜头的方向。
    static func eye(from position: DGVec3, camera: DGCamera) -> DGVec3 {
        SRDieMath.unit(DGVec3(camera.pan - position.x, DGCamera.eye - position.y, -camera.push - position.z))
    }

    /// 最低的那个角比中心低多少（角到中心是 1）。
    static func drop(_ q: SRQuat) -> Double {
        var low = 0.0
        for v in vertices { low = Swift.min(low, q.rotate(v).y) }
        return -low
    }
}

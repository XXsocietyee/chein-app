import Foundation

/// 倒了棱的二十面体。面往里收一圈，中间补上棱和角；棱上的法线从这一面过渡到那一面，光走过去才像真的倒了角。
enum SRDieMesh {
    /// 每个顶点 10 个数：位置三、法线三、面上的坐标二、几号面（0 是棱和角）、离棱的中线多近。
    static let stride = 10

    static let vertices: [Float] = {
        typealias M = SRDieMath
        let vx = SRDieGeometry.vertices, fc = SRDieGeometry.faces, inr = SRDieGeometry.inner, inset = 0.09
        var out: [Float] = []
        func at(_ v: DGVec3, _ f: SRDieFace) -> DGVec3 { let m = M.scale(f.normal, inr); return M.add(m, M.sub(v, m), 1 - inset) }
        func put(_ p: DGVec3, _ n: DGVec3, _ number: Int, _ seam: Double) {
            var u = 9.0, v = 9.0
            if number > 0 { let f = SRDieGeometry.byNumber[number]; u = M.dot(p, M.cross(f.up, f.normal)); v = M.dot(p, f.up) }
            for x in [p.x, p.y, p.z, n.x, n.y, n.z, u, v, Double(number), seam] { out.append(Float(x)) }
        }
        typealias Corner = (p: DGVec3, n: DGVec3, seam: Double)
        func triangle(_ a: Corner, _ b: Corner, _ c: Corner, _ facing: DGVec3) {
            let flip = M.dot(M.cross(M.sub(b.p, a.p), M.sub(c.p, a.p)), facing) < 0
            for v in flip ? [a, c, b] : [a, b, c] { put(v.p, v.n, 0, v.seam) }
        }
        /// 棱的中线：两边的中点往外鼓一点。
        func ridge(_ v: DGVec3, _ a: SRDieFace, _ b: SRDieFace, _ n: DGVec3) -> DGVec3 {
            let m = M.mix(at(v, a), at(v, b), 0.5)
            return M.add(m, n, 0.22 * (M.dot(v, n) - M.dot(m, n)))
        }
        for f in fc { for i in f.corners { put(at(vx[i], f), f.normal, f.number, 0) } }
        for i in 0..<20 {
            for j in (i + 1)..<20 {
                let a = fc[i], b = fc[j], s = a.corners.filter(b.corners.contains)
                guard s.count == 2 else { continue }
                let n = M.unit(M.mix(a.normal, b.normal, 0.5)), m = s.map { ridge(vx[$0], a, b, n) }
                for f in [a, b] {
                    let k = s.map { at(vx[$0], f) }
                    triangle((k[0], f.normal, 0), (k[1], f.normal, 0), (m[1], n, 1), n)
                    triangle((k[0], f.normal, 0), (m[1], n, 1), (m[0], n, 1), n)
                }
            }
        }
        for (i, v) in vx.enumerated() {
            let around = fc.filter { $0.corners.contains(i) }, n = M.unit(v), tip = M.scale(v, 0.965)
            for x in around.indices {
                for y in around.indices where y > x && around[x].corners.filter(around[y].corners.contains).count == 2 {
                    let a = around[x], b = around[y], en = M.unit(M.mix(a.normal, b.normal, 0.5)), m = ridge(v, a, b, en)
                    for f in [a, b] { triangle((at(v, f), f.normal, 0), (m, en, 1), (tip, n, 0.9), n) }
                }
            }
        }
        return out
    }()

    static var count: Int { vertices.count / stride }
}

import Foundation

/// 一格：在地上哪里、在屏幕上哪里。height 不是零的立在空中，朝着人。
struct SRWinCell: Equatable, Sendable { var ground: DGGround, x: Double, y: Double, height = 0.0 }

/// 从你那颗的边到宠物那颗的边，一点一格，在屏幕上匀着排。两颗挨得近，路就往外绕，格子才数得清。
enum SRWinPath {
    /// 两格之间至少隔这么多点。格子少就隔得开，一眼数得清。
    static func spacing(_ need: Int) -> Double { need < 13 ? 12.5 : need < 19 ? 10 : 8.4 }

    /// petX：宠物站在屏幕哪一边，路往背着它的那边绕；绕出画面就换一边。
    static func make(from: (x: Double, y: Double, radius: Double), to: (x: Double, y: Double, radius: Double), need: Int, camera: DGCamera, petX: Double) -> [SRWinCell] {
        let a = ground(camera, x: from.x, y: from.y + from.radius * 0.8), b = ground(camera, x: to.x, y: to.y + to.radius * 0.8)
        let dx = b.x - a.x, dz = b.distance - a.distance, length = max(hypot(dx, dz), 0.001), side = (x: -dz / length, z: dx / length)
        let middle = camera.project(DGGround(distance: (a.distance + b.distance) / 2, x: (a.x + b.x) / 2)).x
        // side 朝右为正：宠物在右就往左绕。
        let away: Double = (side.x >= 0) == (petX >= middle) ? -1 : 1

        func line(_ bow: Double) -> [(cell: SRWinCell, length: Double)] {
            var out: [(cell: SRWinCell, length: Double)] = [], run = 0.0
            for i in 0...240 {
                let u = Double(i) / 240, w = sin(u * .pi) * bow
                let spot = DGGround(distance: max(camera.push + 1, a.distance + dz * u + side.z * w), x: a.x + dx * u + side.x * w)
                let p = camera.project(spot, height: 0.09)
                if hypot(p.x - from.x, p.y - from.y) < from.radius + 5 || hypot(p.x - to.x, p.y - to.y) < to.radius + 5 {
                    if out.count > 1, u > 0.5 { break }
                    out.removeAll(); run = 0; continue
                }
                if let last = out.last { run += hypot(p.x - last.cell.x, p.y - last.cell.y) }
                out.append((SRWinCell(ground: spot, x: p.x, y: p.y), run))
            }
            return out
        }
        func fit(_ direction: Double) -> (line: [(cell: SRWinCell, length: Double)], outside: Double) {
            var bow = length * 0.11, points = line(bow * direction), tries = 0
            while (points.last?.length ?? 0) < Double(need) * spacing(need), tries < 26 { bow += 0.45; tries += 1; points = line(bow * direction) }
            let low = camera.width * 0.06, high = camera.width * 0.94
            return (points, points.reduce(0) { max($0, low - $1.cell.x, $1.cell.x - high) })
        }
        var best = fit(away)
        if best.outside > 0 { let other = fit(-away); if other.outside < best.outside { best = other } }
        guard need > 0, let total = best.line.last?.length, best.line.count > 1 else { return [] }

        var cells: [SRWinCell] = [], h = 0
        for i in 0..<need {
            let at = (Double(i) + 0.5) / Double(need) * total
            while h < best.line.count - 2, best.line[h + 1].length < at { h += 1 }
            let p = best.line[h], q = best.line[h + 1], u = (at - p.length) / max(0.001, q.length - p.length)
            func mix(_ m: Double, _ n: Double) -> Double { m + (n - m) * u }
            cells.append(SRWinCell(ground: DGGround(distance: mix(p.cell.ground.distance, q.cell.ground.distance), x: mix(p.cell.ground.x, q.cell.ground.x)), x: mix(p.cell.x, q.cell.x), y: mix(p.cell.y, q.cell.y)))
        }
        return cells
    }

    /// 冲过去的那几格：从宠物那颗底下进去，从头顶上穿出来，接着往上走，和前面同一条线。
    /// step 是前面两格在屏幕上隔多远；petX 是宠物站在屏幕哪一边，往背着它的那边歪。
    static func past(_ count: Int, over die: DGGround, height: Double, size: Double, step: Double, camera: DGCamera, petX: Double) -> [SRWinCell] {
        let top = camera.project(die, height: height + size * 1.05).x, unit = max(9.5, step) / camera.scale(at: die.distance) * 1.12
        let lean = top > camera.width * 0.8 ? -0.35 : top < camera.width * 0.2 ? 0.35 : petX > camera.project(die).x ? -0.3 : 0.3
        return (0..<max(0, count)).map { i in
            let t = (Double(i) + 0.9) * unit, ground = DGGround(distance: die.distance, x: die.x + lean * t * (0.35 + t * 0.06)), up = height + size + t * (1 - 0.012 * t)
            let p = camera.project(ground, height: up)
            return SRWinCell(ground: ground, x: p.x, y: p.y, height: up)
        }
    }

    /// 屏幕上一点落在地上的哪里，算上镜头推拉。
    static func ground(_ camera: DGCamera, x: Double, y: Double) -> DGGround {
        let distance = camera.distance(atScreenY: y) + camera.push
        return DGGround(distance: distance, x: (x - camera.width / 2) / camera.scale(at: distance) + camera.pan)
    }
}

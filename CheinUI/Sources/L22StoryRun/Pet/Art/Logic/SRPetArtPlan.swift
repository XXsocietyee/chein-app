import Foundation

/// 地上那摊影子：左右、前后各伸出去多远，中间多深。
struct SRPetArtShadow: Equatable, Sendable {
    var width: Double, depth: Double, alpha: Double
    /// 立着的东西：照网页，宽是外形的 0.62，前后 3.6。
    static func standing(_ thing: SRPetArtThing, scale: Double) -> SRPetArtShadow { SRPetArtShadow(width: thing.width * scale * 0.62, depth: 3.6 * scale, alpha: 0.5) }
    /// 天上掉的：越近越大，看得出会落在哪。
    static func falling(height: Double) -> SRPetArtShadow { let k = min(1.2, max(0.3, 1.3 - height / 16)); return SRPetArtShadow(width: k * 1.2, depth: k * 0.5, alpha: 0.26) }
    /// 扔出去的球。
    static func ball(height: Double) -> SRPetArtShadow { let k = min(0.9, max(0.3, 0.9 - height / 12)); return SRPetArtShadow(width: k, depth: k, alpha: 0.4) }
    /// 网页 soft()：正中最深，三成半的地方还剩一半多，到边上没有。
    static let stops: [(at: Double, alpha: Double)] = [(0, 1), (0.35, 0.55), (1, 0)]
    /// 颜色照网页四种地。星尘里没有地，也就没有影子。
    static func color(_ look: DGLook) -> String? {
        switch look { case .paper: "#4a3110"; case .survival: "#2c4664"; case .cyber: "#000000"; case .stardust: nil }
    }
}

/// 台上的一样东西。大件的 height 是脚底离地多高，小东西是正中离地多高；scale 1 是网页里原来的大小。
struct SRPetArtItem: Equatable, Sendable {
    var code: String, spot: DGGround, height: Double, scale: Double
    /// 歪多少，顺时针为正；绕着竖轴转了多少，正面看是压扁再展开。大件绕脚底，小东西绕正中。
    var angle: Double, spin: Double
    var alpha: Double, bump: Double, shadow: SRPetArtShadow?
    var play: SRPetArtPlay, motion: SRPetArtMotion
    /// 纸上盖的第几个章，0 是没盖。
    var mark: Int
    /// 太空里没有地，立着的东西轻轻浮着。
    var floats: Bool

    init(_ code: String, at spot: DGGround, height: Double = 0, scale: Double = 1, angle: Double = 0, spin: Double = 0, alpha: Double = 1, bump: Double = 0,
         shadow: SRPetArtShadow? = nil, play: SRPetArtPlay = .init(), motion: SRPetArtMotion = .init(), mark: Int = 0, floats: Bool = false) {
        self.code = code; self.spot = spot; self.height = height; self.scale = scale; self.angle = angle; self.spin = spin; self.alpha = alpha; self.bump = bump
        self.shadow = shadow; self.play = play; self.motion = motion; self.mark = mark; self.floats = floats
    }
    /// 路尽头立着的那件：大小、影子都按表来。size 是在它本来的缩放上再缩多少。
    static func standing(_ name: String, at spot: DGGround, size: Double = 1, play: SRPetArtPlay = .init(), motion: SRPetArtMotion? = nil) -> SRPetArtItem? {
        let code = SRPetArtSource.thing(name)
        guard let thing = SRPetArtTable.thing(code) else { return nil }
        let z = thing.scale * size
        return SRPetArtItem(code, at: spot, scale: z, shadow: .standing(thing, scale: z), play: play, motion: motion ?? .settled(play), floats: true)
    }
}

/// 平移、旋转、拉伸合在一起。x' = a·x + c·y + tx，y' = b·x + d·y + ty，和 CGAffineTransform 一样。
struct SRPetArtMatrix: Equatable, Sendable {
    var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0
    func moved(_ x: Double, _ y: Double) -> SRPetArtMatrix { var m = self; m.tx = a * x + c * y + tx; m.ty = b * x + d * y + ty; return m }
    func scaled(_ x: Double, _ y: Double) -> SRPetArtMatrix { SRPetArtMatrix(a: a * x, b: b * x, c: c * y, d: d * y, tx: tx, ty: ty) }
    func turned(_ r: Double) -> SRPetArtMatrix {
        let s = sin(r), k = cos(r)
        return SRPetArtMatrix(a: a * k + c * s, b: b * k + d * s, c: c * k - a * s, d: d * k - b * s, tx: tx, ty: ty)
    }
    func at(_ x: Double, _ y: Double) -> (x: Double, y: Double) { (a * x + c * y + tx, b * x + d * y + ty) }
}

/// 一张图摆在哪：转轴落在 matrix 的原点，图宽 width 个点，转轴在图里的 pivot 处。高按图自己的宽高比来。
struct SRPetArtSheet: Equatable, Sendable {
    var file: String, matrix: SRPetArtMatrix, width: Double, pivotX: Double, pivotY: Double, alpha: Double
}

enum SRPetArtPlan {
    enum Half: Sendable { case behind, inFront }

    /// 谁先画：远的在前。宠物夹在中间，比它远的（一样远的也算）是后一层，比它近的是前一层。pet 给 nil 就不分，全在后一层。
    static func order(_ items: [SRPetArtItem], pet: Double?, half: Half) -> [Int] {
        items.indices.filter { i in
            let isBehind = pet.map { items[i].spot.distance >= $0 } ?? true
            return isBehind == (half == .behind)
        }.sorted { a, b in
            let p = items[a].spot.distance, q = items[b].spot.distance
            return p == q ? a < b : p > q
        }
    }

    /// 七十以外慢慢融进天色，走近了才清楚。
    static func haze(_ distance: Double) -> Double { 1 - min(0.8, max(0, (distance - 70) / 230)) }

    /// 星尘里浮多高。
    static func floating(_ item: SRPetArtItem, look: DGLook, time: Double, still: Bool) -> Double { item.floats && look == .stardust && !still ? sin(time / 1.5) * 0.4 : 0 }

    static func isDrawable(_ item: SRPetArtItem, _ camera: DGCamera) -> Bool {
        item.spot.distance - camera.push > 1 && item.spot.x.isFinite && item.height.isFinite && item.scale.isFinite && item.scale > 0 && item.angle.isFinite && item.alpha > 0.01
    }

    /// 一样东西拆成几张图，从下往上叠。hours 是今天过了几个小时，大钟走真的时间。
    static func sheets(_ item: SRPetArtItem, camera: DGCamera, look: DGLook, time: Double, hours: Double = 0, still: Bool = false) -> [SRPetArtSheet] {
        guard isDrawable(item, camera), let names = SRPetArtSource.names[item.code] else { return [] }
        let up = item.height + floating(item, look: look, time: time, still: still)
        let foot = camera.project(item.spot, height: up), k = foot.scale * item.scale, alpha = min(1, item.alpha) * haze(item.spot.distance)
        let bump = still ? 0 : item.bump
        var m = SRPetArtMatrix(tx: foot.x, ty: foot.y).scaled(1 + bump * 0.08, 1 - bump * 0.1)
        if let small = SRPetArtTable.small(item.code) {
            m = m.turned(item.angle).moved(0, -small.rise * k)
            // 正好侧过去时也留一条边，不会整块不见。
            if item.spin != 0 { let c = cos(item.spin); m = m.scaled(abs(c) < 0.12 ? (c < 0 ? -0.12 : 0.12) : c, 1) }
            return [SRPetArtSheet(file: names.base, matrix: m, width: small.height * small.ratio * k, pivotX: 0.5, pivotY: 0.5, alpha: alpha)]
        }
        guard let thing = SRPetArtTable.thing(item.code) else { return [] }
        let name = String(item.code.dropFirst(2)), picture = thing.picture
        let q = SRPetArtMove.Input(motion: item.motion, play: item.play, time: time, hours: hours, still: still, picture: picture), whole = SRPetArtMove.whole(name, q)
        m = m.scaled(whole.scale, whole.scale).turned(item.angle + whole.angle)
        // 换到底图的左上角，往下按图的宽高量。
        let w = picture.width * k, h = picture.height * k, left = picture.x * k - w / 2, top = -picture.y * k - h
        var out = [SRPetArtSheet(file: names.base, matrix: m.moved(left + w / 2, top + h / 2), width: w, pivotX: 0.5, pivotY: 0.5, alpha: alpha)]
        for (layer, file) in zip(thing.layers, names.layers) {
            for p in SRPetArtMove.poses(name, layer.name, q) {
                let at = m.moved(left + (layer.x + p.dx) * w, top + (layer.y + p.dy) * h).turned(p.angle).scaled(p.scaleX, p.scaleY)
                out.append(SRPetArtSheet(file: file, matrix: at, width: layer.width * w, pivotX: layer.pivotX, pivotY: layer.pivotY, alpha: alpha * p.alpha))
            }
        }
        return out
    }

    /// 影子在屏幕上的那一块。前后按镜头投，近的那半边长一点。
    static func shadow(_ item: SRPetArtItem, camera: DGCamera, look: DGLook) -> (x: Double, y: Double, halfWidth: Double, halfHeight: Double, alpha: Double)? {
        guard let s = item.shadow, SRPetArtShadow.color(look) != nil, isDrawable(item, camera) else { return nil }
        let d = item.spot.distance, room = max(0, d - camera.push - 1), depth = min(s.depth, room)
        let near = camera.project(DGGround(distance: d - depth, x: item.spot.x)), far = camera.project(DGGround(distance: d + s.depth, x: item.spot.x)), middle = camera.project(item.spot)
        return (middle.x, (near.y + far.y) / 2, max(2, s.width * middle.scale), max(1, (near.y - far.y) / 2), s.alpha * min(1, item.alpha) * haze(d))
    }
}

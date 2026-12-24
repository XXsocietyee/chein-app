import Foundation

/// 真材质的场景图：哪套外观哪种配色用哪几张、摆在哪、主光从哪来。换图、加图只改这一个文件。
/// 数和小程序 scene-pic/scene.js 一样。原图 1400×3100，按 390×867 的屏渲；地上的东西绕灭点放大还是同一块地，所以什么屏都只绕灭点缩放。
enum SRScenePictures {
    /// 换图用新名字（带指纹），不往旧的上面盖：手机里存着的图是按地址认的。地址只在这里写一次。
    static let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/finale-scene/v1/"
    static let bag = "story-run/scene/"

    // MARK: 清单

    /// 一种配色：四张图名字里的指纹。没有故事底的，故事页照旧画。
    /// top：掷骰那张天的平均色，顶栏的字要压多暗看它；floor：近处骰子脚下那块地的平均色，骰子照亮多少看它。
    struct Paint: Equatable, Sendable { var far: String, mid: String, near: String, story: String?, top: SRGroundRGB, floor: SRGroundRGB }
    /// 一层从原图第几行起、有多高、最多错开几点。
    struct Layer: Equatable, Sendable { var top: Double, height: Double, shift: Double }
    /// 影子往哪倒（x 往右，far 往远处），多长（几个身高），多实，多软（越小越软）。
    struct Sun: Equatable, Sendable { var x: Double, far: Double, long: Double, dark: Double, soft: Double }
    struct Look: Equatable, Sendable { var layers: [Layer], sun: Sun, wet: Double, paints: [DGPalette: Paint] }

    /// 末世的白是浅底深字，故事底那张还是暗的，正文会看不见：先不用，等浅的那张。
    private static let looks: [DGLook: Look] = [
        .survival: Look(
            layers: [Layer(top: 0, height: 1032, shift: 3), Layer(top: 800, height: 1358, shift: 7), Layer(top: 1845, height: 1255, shift: 12)],
            sun: Sun(x: -0.41, far: -0.91, long: 1.5, dark: 0.34, soft: 44), wet: 0.84,
            paints: [
                .standard: Paint(far: "f6fde27c", mid: "b89eb92d", near: "e0a4f1c4", story: "8729d745", top: .init(53, 58, 68), floor: .init(64, 66, 71)),
                .red: Paint(far: "8c315b83", mid: "af7dbe75", near: "fed97fb1", story: "93984e45", top: .init(69, 65, 75), floor: .init(81, 77, 81)),
                .yellow: Paint(far: "34d96964", mid: "538eb962", near: "b2c596a9", story: "1d437e95", top: .init(67, 78, 95), floor: .init(90, 87, 82)),
                .blue: Paint(far: "4265fb36", mid: "0f4f121d", near: "29fd435a", story: "a7ad8493", top: .init(63, 76, 94), floor: .init(76, 86, 100)),
                .white: Paint(far: "72618673", mid: "d32ed2df", near: "9c4bdc3a", story: nil, top: .init(103, 107, 110), floor: .init(103, 105, 108))
            ]),
        .cyber: Look(
            layers: [Layer(top: 0, height: 1010, shift: 4), Layer(top: 830, height: 1432, shift: 8), Layer(top: 2090, height: 1010, shift: 12)],
            sun: Sun(x: 0.87, far: 0.5, long: 0.73, dark: 0.42, soft: 64), wet: 0.95,
            paints: [
                .standard: Paint(far: "00bb79b8", mid: "9c838d2e", near: "84bb0a39", story: "66c7b40d", top: .init(14, 19, 27), floor: .init(36, 45, 49)),
                .red: Paint(far: "db5c1ca8", mid: "858e2355", near: "dbbfb644", story: "d753700c", top: .init(16, 19, 32), floor: .init(37, 37, 68)),
                .yellow: Paint(far: "cbd2816d", mid: "3a5cc1d7", near: "94dbcf12", story: "38caf16c", top: .init(38, 16, 18), floor: .init(69, 38, 38)),
                .blue: Paint(far: "60e28d56", mid: "0f0c7d24", near: "625181ef", story: "21c31e53", top: .init(19, 21, 24), floor: .init(39, 45, 55)),
                .white: Paint(far: "4dd4122a", mid: "f56e8dbb", near: "6c711c77", story: "e5f17109", top: .init(10, 23, 28), floor: .init(27, 45, 62))
            ]),
        .stardust: Look(
            layers: [Layer(top: 0, height: 897, shift: 4), Layer(top: 761, height: 999, shift: 8), Layer(top: 1500, height: 1600, shift: 12)],
            sun: Sun(x: 0.96, far: 0.28, long: 1.6, dark: 0.66, soft: 110), wet: 0,
            paints: [
                .standard: Paint(far: "c8d5212e", mid: "9ef76aa2", near: "e27931a7", story: "1b88094e", top: .init(24, 25, 27), floor: .init(52, 52, 52)),
                .red: Paint(far: "e536f1c0", mid: "f47a292b", near: "1c151515", story: "df655100", top: .init(39, 25, 27), floor: .init(64, 48, 50)),
                .yellow: Paint(far: "629008f1", mid: "a1c57499", near: "8fdc5271", story: "97478b6d", top: .init(37, 34, 23), floor: .init(63, 58, 46)),
                .blue: Paint(far: "818220e8", mid: "fa1e473d", near: "40e78675", story: "b8e4c489", top: .init(25, 32, 30), floor: .init(51, 59, 56)),
                .white: Paint(far: "97fe334d", mid: "e94302c7", near: "4bcbcbf8", story: "e7c0df47", top: .init(219, 222, 223), floor: .init(187, 187, 187))
            ]),
        .paper: Look(
            layers: [Layer(top: 0, height: 1045, shift: 3), Layer(top: 904, height: 1158, shift: 7), Layer(top: 1908, height: 1192, shift: 12)],
            sun: Sun(x: 0.97, far: -0.24, long: 1.5, dark: 0.42, soft: 60), wet: 0,
            paints: [
                .standard: Paint(far: "0eeef330", mid: "d107f679", near: "6518b434", story: "0c2cc073", top: .init(43, 38, 33), floor: .init(97, 82, 65)),
                .red: Paint(far: "3a4b764c", mid: "b999460e", near: "aedf2965", story: "c8aea7f1", top: .init(195, 187, 169), floor: .init(205, 194, 170)),
                .yellow: Paint(far: "c9027d60", mid: "4029de65", near: "cf1ffc48", story: "3f5a7474", top: .init(192, 174, 136), floor: .init(203, 180, 137)),
                .blue: Paint(far: "3889e396", mid: "6a90b14e", near: "4e7a74b9", story: "fc852bdd", top: .init(190, 160, 117), floor: .init(199, 165, 118)),
                .white: Paint(far: "f0acb125", mid: "09a971f6", near: "770b3ce7", story: "b471de9d", top: .init(195, 196, 196), floor: .init(205, 204, 200))
            ])
    ]

    // MARK: 问它要

    enum Part: String, CaseIterable, Sendable { case ground, story }

    /// 一套外观的一种配色，连同它的图。没有图的是 nil，照旧画。
    struct Scene: Equatable, Sendable {
        let look: DGLook, palette: DGPalette, layers: [Layer], sun: Sun, wet: Double, paint: Paint
        private func address(_ name: String, _ mark: String) -> String { "\(SRScenePictures.base)\(look.rawValue)-\(palette.rawValue)-\(name)-\(mark).webp" }
        /// ground 是远、中、近三张，按叠的先后；story 是压暗的那一张。
        func files(_ part: Part) -> [String] {
            switch part {
            case .ground: [address("far", paint.far), address("mid", paint.mid), address("near", paint.near)]
            case .story: paint.story.map { [address("story", $0)] } ?? []
            }
        }
        /// 包里的小图，没取到以前顶着；湿的地方在哪，没有湿地的是 nil。
        var small: String { "\(SRScenePictures.bag)\(look.rawValue)-\(palette.rawValue).png" }
        var puddles: String? { wet > 0 ? "\(SRScenePictures.bag)\(look.rawValue)-wet.webp" : nil }
        /// 远处那颗骰子往人这边反的那一大片是什么颜色；没有这一片的是 nil。
        var gold: SRGroundRGB? { look == .survival ? SRGroundRGB(205, 122, 44) : nil }
        /// 粗石砖上的倒影拉糊，不当镜子。
        var isSmeared: Bool { look == .cyber }
    }

    static func scene(_ look: DGLook, _ palette: DGPalette) -> Scene? {
        guard let set = looks[look], let paint = set.paints[palette] else { return nil }
        return Scene(look: look, palette: palette, layers: set.layers, sun: set.sun, wet: set.wet, paint: paint)
    }
    /// 故事页的底。
    static func story(_ look: DGLook, _ palette: DGPalette) -> Scene? { scene(look, palette).flatMap { $0.paint.story == nil ? nil : $0 } }
    /// 地面用哪一份。宠物模式那条路一套主题只有一种颜色，配色看这一局穿的是什么；发布者自己配的颜色没有图。
    static func scene(for tone: SRGroundTone, worn: (look: DGLook, palette: DGPalette)?) -> Scene? {
        guard tone.road != nil else { return tone.palette.flatMap { scene(tone.look, $0) } }
        return scene(tone.look, worn.flatMap { $0.look == tone.look ? $0.palette : nil } ?? .standard)
    }

    // MARK: 摆在哪

    static let width = 1400.0, height = 3100.0
    /// 渲图时一个页面点几个图像素、焦距、灭点在图上哪里、四边至少多出几点。
    static let grain = 3.1282, lens = 619.43, middle = 700.0, skyline = 787.4, edge = 14.0

    struct Box: Equatable, Sendable { var x: Double, y: Double, width: Double, height: Double }
    /// 一个图像素几点、图的左上角、灭点在屏上哪里。
    struct Fit: Equatable, Sendable { var zoom: Double, x: Double, y: Double, middle: Double, horizon: Double, screen: Double }

    static func fit(width w: Double, height h: Double, horizon: Double) -> Fit {
        let k = max(603 * max(0.72, h / 844) / lens, (w + edge * 2) * grain / width, (horizon + 10) * grain / skyline, (h - horizon + edge) * grain / (height - skyline)), z = k / grain
        return Fit(zoom: z, x: w / 2 - middle * z, y: horizon - skyline * z, middle: w / 2, horizon: horizon, screen: h)
    }
    static func whole(_ f: Fit) -> Box { Box(x: f.x, y: f.y, width: width * f.zoom, height: height * f.zoom) }
    static func boxes(_ layers: [Layer], _ f: Fit) -> [Box] { layers.map { Box(x: f.x, y: f.y + $0.top * f.zoom, width: width * f.zoom, height: $0.height * f.zoom) } }

    /// 镜头往前压 push、往旁边挪 pan（地面单位）时这一层错开多少：绕灭点放大 scale，再横着挪 x。
    static func drift(_ layer: Layer, _ f: Fit, push: Double, pan: Double) -> (scale: Double, x: Double) {
        (1 + layer.shift * min(1, max(0, push / 1.2)) / (f.screen - f.horizon), -layer.shift * min(1, max(-1, pan / 4)))
    }

    /// 这一刻每一层摆在哪、整张图（跟着中间那层）摆在哪。
    struct Place: Equatable, Sendable { var layers: [Box], whole: Box }
    /// 停稳时和小程序逐个数一样。进场时镜头在高处，地平线不在平常的地方：整张跟着地平线走，底下不够长就绕灭点放大到够。
    static func place(_ layers: [Layer], camera: DGCamera, still: Bool = false) -> Place {
        let rest = camera.line(0.1), f = fit(width: camera.width, height: camera.height, horizon: rest), low = camera.horizon - rest
        let below = (height - skyline) * f.zoom, room = max(1, (camera.height - camera.horizon + edge) / below)
        func moved(_ b: Box, _ layer: Layer) -> Box {
            let d = still ? (scale: 1.0, x: 0.0) : drift(layer, f, push: camera.push, pan: camera.pan), k = d.scale * room
            return Box(x: f.middle + (b.x - f.middle) * k + d.x, y: f.horizon + (b.y - f.horizon) * k + low, width: b.width * k, height: b.height * k)
        }
        return Place(layers: zip(boxes(layers, f), layers).map { moved($0, $1) }, whole: layers.count > 1 ? moved(whole(f), layers[1]) : whole(f))
    }
    /// 从一层摆在哪，倒推出整张图照这一层的错法该摆在哪。
    static func whole(from b: Box, _ layer: Layer) -> Box {
        let tall = b.height * height / layer.height
        return Box(x: b.x, y: b.y - tall * layer.top / height, width: b.width, height: tall)
    }
    /// 天不够高的时候倒过来接一段，看不出缝。
    static func cap(over b: Box) -> Box { Box(x: b.x, y: b.y - b.height + 1, width: b.width, height: b.height) }

    /// 近处骰子脚下那一摊光：把地照亮这么多倍，和网页一样（0.22 × 0.8 × 1.6）。
    static let glow = 0.2816

    // MARK: 取图

    /// 整张都到了没有：webp 头里写着自己多长。只看头，不解图。
    static func isWhole(_ data: Data) -> Bool {
        let head = [UInt8](data.prefix(12))
        guard head.count == 12, head[0...3].elementsEqual("RIFF".utf8), head[8...11].elementsEqual("WEBP".utf8) else { return false }
        return data.count >= 8 + (Int(head[4]) | Int(head[5]) << 8 | Int(head[6]) << 16 | Int(head[7]) << 24)
    }
}

/// 台上静了多久。解图、换图都要静够半秒，不赶在骰子滚着、镜头动着的时候。
struct SRSceneCalm: Equatable, Sendable {
    /// 台上几乎总有东西在动（它在喘气，骰子一明一暗），所以最多等 most 秒就换：换一次只是把解好的图贴上去。
    static let wait = 0.5, most = 1.5
    private var moved = -Double.infinity
    /// 进场还在走。
    var isEntering = false
    mutating func move(at now: Double) { moved = now }
    /// since：从什么时候开始等的。
    func isCalm(at now: Double, since: Double) -> Bool { now - since >= Self.most || !isEntering && now - moved >= Self.wait }
}

/// 哪几张解好的图还有人在用。没人用的才放，所以同时只留屏幕上那一套那一色。
struct SRSceneUse: Equatable, Sendable {
    struct Slot: Hashable, Sendable { var look: DGLook, palette: DGPalette, part: SRScenePictures.Part }
    private var held: [Slot: Int] = [:]
    var slots: Set<Slot> { Set(held.keys) }
    /// 返回 true：头一个来用的，要去取。
    mutating func hold(_ slot: Slot) -> Bool { held[slot, default: 0] += 1; return held[slot] == 1 }
    /// 返回 true：最后一个走了，可以放。
    mutating func drop(_ slot: Slot) -> Bool {
        guard let n = held[slot] else { return false }
        held[slot] = n > 1 ? n - 1 : nil
        return n == 1
    }
}

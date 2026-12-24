#if canImport(UIKit)
import Metal
import SRCore
import UIKit

/// 护照要用的图：画在后台一条线上，搬到显卡上；页只留眼前要看的几面，翻过去的就放掉。
/// 除了 art 和画图（只在 queue 上），别的都只在主线程上碰。
final class SRPassportStore: @unchecked Sendable {
    struct Face { var ink: MTLTexture; var stamped: MTLTexture?; var glow: MTLTexture?; var shine: MTLTexture? }
    struct Thing { var place: SRPassportThing, name: String, note: String, picture: CGImage, texture: MTLTexture }

    private(set) var faces: [Int: Face] = [:], count = 0
    private(set) var cover: MTLTexture?, desk: MTLTexture?, seal: MTLTexture?, things: [Thing] = []
    let blank: MTLTexture?

    private let kit: SRPassportKit, queue = DispatchQueue(label: "passport.pages", qos: .userInitiated)
    private var art: (any SRPassportArt)?, wanted: Set<Int> = [], loading: Set<Int> = []
    private var changed: () -> Void = {}

    init(kit: SRPassportKit) { self.kit = kit; blank = kit.blank() }

    var isReady: Bool { cover != nil && desk != nil && seal != nil }

    /// 先画第一眼要看的：桌面和封面；再是章和小东西。
    func start(_ content: SRPassportContent, look: Look, camera: SRPassportCamera, scale: CGFloat, changed: @escaping () -> Void) {
        self.changed = changed
        queue.async { [self] in
            let page = CGSize(width: camera.width, height: camera.height)
            let art = SRPassportArtFor.make(look, content: content, page: page, scale: scale)
            self.art = art
            let count = art.count
            let desk = kit.texture(art.desk(CGSize(width: camera.screen.width, height: camera.screen.height))), cover = kit.texture(art.cover())
            let seal = kit.texture(art.seal()), things = Self.things(content, art: art, camera: camera, scale: scale, kit: kit)
            DispatchQueue.main.async { [self] in
                self.count = count; self.desk = desk; self.cover = cover; self.seal = seal; self.things = things
                changed()
            }
        }
    }

    func has(_ ids: [Int]) -> Bool { ids.allSatisfy { faces[$0] != nil } }

    /// 眼前和马上要看的几面，先要的排前面。不在里面的当场放掉。
    func want(_ ids: [Int]) {
        wanted = Set(ids)
        faces = faces.filter { wanted.contains($0.key) }
        for id in ids where faces[id] == nil && !loading.contains(id) {
            loading.insert(id)
            queue.async { [self] in
                let face = autoreleasepool { () -> Face? in
                    guard let sheet = art?.sheet(id), let ink = kit.texture(sheet.ink) else { return nil }
                    return Face(ink: ink, stamped: sheet.stamped.flatMap(kit.texture), glow: sheet.glow.flatMap(kit.texture), shine: sheet.shine.flatMap(kit.texture))
                }
                DispatchQueue.main.async { [self] in
                    loading.remove(id)
                    guard wanted.contains(id) else { return }
                    // 搬不上去就用一张空的，不让整段停在这里等。
                    faces[id] = face ?? blank.map { Face(ink: $0) }
                    changed()
                }
            }
        }
    }

    /// 照片和贴纸贴在第一页，走过的站和收到的东西落在清点那两页，每样怎么画归那一套外观。
    private static func things(_ content: SRPassportContent, art: any SRPassportArt, camera: SRPassportCamera, scale: CGFloat, kit: SRPassportKit) -> [Thing] {
        let ratio = content.sticker.map { Double($0.width) / Double(max(1, $0.height)) }
        let all = SRPassportLayout.front(photos: min(2, content.stops.filter { $0.photo != nil }.count), stickerRatio: ratio, width: camera.width)
            + SRPassportLayout.tally(stops: content.stops.count, clues: content.clues, items: content.items.count, dice: content.dice.count, width: camera.width, height: camera.height)
        return all.compactMap { place in
            let size = CGSize(width: place.width, height: place.height), name: String, note: String, picture: CGImage?
            switch place.kind {
            case .photo(let i): name = ""; note = ""; picture = art.photo(i, size)
            case .stop(let i): name = content.stops[i].name; note = content.stops[i].day; picture = art.stop(i, size)
            case .item(let i): name = content.items[i].name; note = ""; picture = art.item(i, size)
            case .sticker: name = ""; note = ""; picture = content.sticker
            }
            guard let picture, let texture = kit.texture(picture) else { return nil }
            return Thing(place: place, name: name, note: note, picture: picture, texture: texture)
        }
    }
}
#endif

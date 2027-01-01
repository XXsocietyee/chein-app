import Foundation
import SRCore
import SRQuestions
import SRSkins

struct Fixtures: Decodable {
    struct Pose: Decodable { let width, height, x, scale: Double, clip: DGPetClip }
    struct Board: Decodable { let look: Look, palette: Palette, dot: Bool, mark: String, fill: String, background: String?, foreground: String? }
    struct City: Decodable { let palette: Palette, index: Int, still: URL, loop: URL }
    struct Scene: Decodable {
        let look: DGLook, palette: DGPalette, width: Double, height: Double, dz: Double, dx: Double
        let boxes: [[Double]], urls: [URL]
    }
    let scenes: [Scene]
    let pet: [Pose], boards: [Board], streets: [City]
}
let cases = try JSONDecoder().decode(Fixtures.self, from: FileHandle.standardInput.readDataToEndOfFile())
for p in cases.pet {
    let result = SRPetReach.fit(width: p.width, x: p.width * 0.4, height: p.height, clip: p.clip, stretch: 1.02, tilt: 0)
    precondition(abs(p.x - result.x) < 0.00001 && abs(p.scale - result.scale) < 0.00001)
}
func rgb(_ c: RGBA) -> String {
    String(format: "#%02x%02x%02x", Int((255*c.r).rounded()), Int((255*c.g).rounded()), Int((255*c.b).rounded()))
}
for b in cases.boards {
    let paint = QZBoardPaint(Skin.of(b.look, b.palette))
    if b.dot {
        let page = QZChoiceDotPage.of(Skin.of(b.look, b.palette), 0)
        precondition(rgb(page.ground) == b.background?.lowercased() && rgb(page.ink) == b.foreground?.lowercased())
    }
    precondition(b.dot == (b.look.choiceStyle == .dot))
    precondition(rgb(paint.mark) == b.mark.lowercased(), "\(b.look) \(b.palette) mark \(rgb(paint.mark)) vs \(b.mark)")
    precondition(rgb(paint.surface) == b.fill.lowercased(), "\(b.look) \(b.palette) fill \(rgb(paint.surface)) vs \(b.fill)")
}
for c in cases.streets {
    precondition(SkinScene.Street.still(c.palette, chapter: c.index) == c.still)
    precondition(SkinScene.Street.loop(c.palette) == c.loop)
}
for scene in cases.scenes {
    let picture = SRGroundPicture(look: scene.look, palette: scene.palette)
    precondition(picture.urls == scene.urls)
    var camera = DGCamera(width: scene.width, height: scene.height)
    camera.push = scene.dz
    camera.pan = scene.dx
    let boxes = picture.boxes(camera)
    precondition(boxes.count == 3 && scene.boxes.count == 3)
    for (a, b) in zip(boxes, scene.boxes) {
        precondition(zip([a.x, a.y, a.width, a.height], b).allSatisfy { abs($0 - $1) < 0.00001 })
    }
}
print("Matched \(cases.scenes.count) scenes, \(cases.pet.count) poses, \(cases.boards.count) boards and \(cases.streets.count) city frames")

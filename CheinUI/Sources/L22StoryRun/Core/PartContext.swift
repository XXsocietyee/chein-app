import SRCore
import SRSkins
import SwiftUI

/// 每一块界面都收同一份东西，和小程序组件的属性一一对应。
/// 界面不联网、不震动、不直接动宠物：全部走 `send`。
struct PartContext {
    var look: Look
    var palette: Palette
    var pet: Pet
    var run: RunState
    var reducedMotion: Bool
    var send: (PartEvent) -> Void

    var skin: Skin { .of(look, palette) }
}

extension Color {
    init(_ c: RGBA) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a) }
}

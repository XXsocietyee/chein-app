import SwiftUI

/// The icon-well fills of the 设置 / 关于 / 隐私 rows, sampled from the approved references (12-20 parity pairs):
/// the prototype draws them in the iOS Settings colours at fixed values, on the player side's dark surface.
/// Content colour for the 40 pt wells only — never a control tint (the app tint stays our accent token).
enum AccountWell {
    static let blue = Color(red: 0x00 / 255, green: 0x7A / 255, blue: 0xFF / 255)
    static let green = Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)
    static let orange = Color(red: 0xFF / 255, green: 0x95 / 255, blue: 0x00 / 255)
    static let indigo = Color(red: 0x58 / 255, green: 0x56 / 255, blue: 0xD6 / 255)
    static let pink = Color(red: 0xFF / 255, green: 0x2D / 255, blue: 0x55 / 255)
    static let purple = Color(red: 0xAF / 255, green: 0x52 / 255, blue: 0xDE / 255)
    static let red = Color(red: 0xFF / 255, green: 0x3B / 255, blue: 0x30 / 255)
    static let gray = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
    static let cyan = Color(red: 0x32 / 255, green: 0xAD / 255, blue: 0xE6 / 255)
}

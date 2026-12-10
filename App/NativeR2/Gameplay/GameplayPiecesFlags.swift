import Foundation

extension NativeR2Flags {
    /// cloud-1209 gameplay pieces (prototype `design/prototype-web` app.html): the prototype look palettes and look
    /// tokens (4 looks × 5 palettes + 圣诞), the opening (boot line, cloud descent, chapter cube), the per-look line
    /// entrance with the blended hero image, and the 圣诞 look for the 圣诞寻树 topics.
    /// Default OFF so Release keeps today's looks until the lead turns it on: `-nativeR2.gameplayPieces YES`
    /// (launch argument) or a stored `true` for the `nativeR2.gameplayPieces` user default.
    static var gameplayPieces: Bool { isEnabled("nativeR2.gameplayPieces", default: false) }
}

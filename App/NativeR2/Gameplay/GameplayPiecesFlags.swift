import Foundation

extension NativeR2Flags {
    /// cloud-1209 gameplay pieces (prototype `design/prototype-web` app.html): the opening (boot line, cloud descent,
    /// chapter cube) on the first reader open of a run, and the per-look line entrance with the blended hero image in
    /// the chapter reader. The palettes and the 圣诞 look are #151's `CYThemeLook` and are not behind this flag.
    /// Default OFF so Release keeps today's looks until the lead turns it on: `-nativeR2.gameplayPieces YES`
    /// (launch argument) or a stored `true` for the `nativeR2.gameplayPieces` user default.
    static var gameplayPieces: Bool { isEnabled("nativeR2.gameplayPieces", default: false) }
}

import Foundation

/// 选完就停住：七种题共用的几条规矩（业主 12-24）。
public enum QZStill {
    /// 落定要多久。到点就停死，不过头，不来回摆。
    public static let settle = 0.35
    /// 等多久没回话才开始一明一暗。
    public static let quiet = 0.6
    /// 自己示范最多几次；碰过就不再出。
    public static let demos = 2

    /// 点了一条却没往下做：停这么久示范一次怎么选。算在上面那两次里，手一碰就收。
    public static let puzzled = 2.0

    /// 落定走到几成。
    public static func land(_ t: Double) -> Double { QZEase.out(t / settle) }
    /// 等的时候暗下去几成：只变明暗，不挪、不缩放。
    public static func breath(_ waited: Double) -> Double { waited <= quiet ? 0 : 0.5 - 0.5 * cos((waited - quiet) * 3.2) }
    /// 弹簧的阻尼：阻尼比 0.95，过头不到千分之一。
    public static func damping(_ stiffness: Double) -> Double { 1.9 * stiffness.squareRoot() }
}

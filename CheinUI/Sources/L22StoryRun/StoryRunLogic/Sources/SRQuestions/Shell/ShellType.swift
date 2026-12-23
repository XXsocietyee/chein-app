import Foundation

/// 外壳三种字的字号和行高，照 proto/kit/core.css 的 .jn-q、.jn-m、.jn-r p。
/// 网页一行字的格子是「字号 × 行高」，字在格子正中，中文一个字正好一个字号宽；
/// iOS 的系统字行矮、字距是负的，差多少现量现补，不写死，换主题、换系统字号都对。
public struct QZShellType: Equatable, Sendable {
    public let size: Double, leading: Double
    public static let title = QZShellType(size: 20, leading: 1.62)
    /// 分类题太满时的题面（kinds/sorting/pet.css 的 .so-q、kind.js:163）。
    public static let tightTitle = QZShellType(size: 16.5, leading: 1.45)
    /// 句子和句子之间不到 16 点就算太满。
    public static func isTooFull(_ l: QZSortingLayout) -> Bool {
        guard let first = l.rows.first else { return false }
        return (first.top - l.start) / 0.35 < 16 - 1e-6
    }
    public static let message = QZShellType(size: 14.5, leading: 1.5)
    public static let reply = QZShellType(size: 16.5, leading: 1.72)
    public static let hint = QZShellType(size: 14, leading: 1)
    /// 回应一段和一段之间（.55em）。
    public static let replyGap: Double = 16.5 * 0.55

    /// 量字用的一行：都是方块字，每个字后面加 1 点字距。
    public static let probe = String(repeating: "国", count: 20)

    /// `scale`：系统字号放大了多少。
    public func line(_ scale: Double = 1) -> Double { size * leading * scale }
    /// 题面怎么断行，照网页的 text-wrap: pretty：先一行放满，最后一行不到三个字就从上一行借。
    /// 不交给系统断：它会为了不拆词提前换行，和网页差一个字。
    public func rows(_ text: String, width: Double, scale: Double = 1) -> [String] {
        let em = size * scale
        func measure(_ s: String) -> Double { s.reduce(0) { $0 + (QZMatchType.isWide($1) || !$1.isASCII ? em : em * 0.62) } }
        var rows = text.components(separatedBy: "\n").flatMap { QZText.wrap($0, width, measure) }
        guard rows.count > 1, !text.contains("\n") else { return rows }
        while rows[rows.count - 1].count < 3, rows[rows.count - 2].count > 4 {
            var take = 1
            // 借过来的头一个字不能是标点，留下的末一个字不能是左引号
            while take < rows[rows.count - 2].count - 1, QZText.neverFirst.contains(rows[rows.count - 2].suffix(take).first!) || QZText.neverLast.contains(rows[rows.count - 2].dropLast(take).last!) { take += 1 }
            let moved = rows[rows.count - 2].suffix(take); rows[rows.count - 1] = moved + rows[rows.count - 1]; rows[rows.count - 2].removeLast(take)
        }
        return rows
    }

    /// 行和行之间补多少；第一行上面、最后一行下面各补一半。`natural` 是这个字体自己一行多高，0 是还没量到。
    public func gap(natural: Double, scale: Double = 1) -> Double {
        max(0, line(scale) - (natural > 0 ? natural : size * scale * 1.2))
    }
    /// 字距补多少，补完一个字正好一个字号宽。`width` 是 `probe` 加了 1 点字距以后的宽，0 是还没量到。
    /// 系统有两种算法（在字体自己的字距上再加，或者顶掉它），这样算两种都对；所以要补 0 的时候也不能真的给 0。
    public func kerning(width: Double, scale: Double = 1) -> Double {
        guard width > 0 else { return 0 }
        let k = size * scale - (width / Double(QZShellType.probe.count) - 1), most = size * scale * 0.1
        return abs(k) < 0.001 ? 0.001 : min(most, max(-most, k))
    }
}

public extension QZShellLayout {
    /// 题面底边，题从这里起。照 core.js 的 y0 = ceil(题面上沿 + 高)。`box` 是题面整块的高，没有题面就是 0。
    /// 量出来的高会按像素取整，差一点点就当成整行，免得多进一位。
    func questionBottom(box: Double, scale: Double = 1, type: QZShellType = .title) -> Double {
        guard box > 0 else { return questionTop }
        let line = type.line(scale), rows = (box / line).rounded()
        let height = rows >= 1 && abs(box - rows * line) < 1 ? rows * line : box
        return (questionTop + min(questionMaxHeight, height) - 0.05).rounded(.up)
    }
}

import Foundation
import SRCore

/// 右上角不放按钮，所以这些都得在游玩菜单里找得到（`StoryEvent.openMenu` 打开的那一张）。
/// 集成的人照 `atHandover` 在 L19PlayMenu / L19Sheets 里逐项核对，全部有了才能放行。
public enum StoryMenuNeeds: String, CaseIterable, Sendable {
    case share, report, audio, pause

    public enum Handover: Equatable, Sendable {
        /// 菜单里现在没有，要补上。
        case add
        /// 菜单里已经有，核对真实开局时点了有用。
        case check
    }

    public var atHandover: Handover {
        switch self {
        case .share, .report: .add
        case .audio, .pause: .check
        }
    }

    /// 2026-12-23 查到的现状和要做的事。
    public var note: String {
        switch self {
        case .share: "L19Sheets 的 tools 里没有分享；现成的是另一张 L19Sheet.playShare，菜单里加一行打开它。"
        case .report: "tools 里没有举报。现成的 L19GameReportButton 只在 L19PlayResilience 的恢复页，L19ReportGame 只认三个城市游戏，不能说清是哪个主题；要加一行，并带上主题编号。用户做的主题必须能举报，缺了不能上线。"
        case .audio: "tools 里已有旁白开关（L19Copy.narration）；核对它管得到故事页的朗读。背景音乐按决定 #57 不放。"
        case .pause: "L19HoldRow 已有暂停和长按结束；核对真实开局时可用。"
        }
    }

    public static func missing(in present: Set<StoryMenuNeeds>) -> [StoryMenuNeeds] { allCases.filter { !present.contains($0) } }
}

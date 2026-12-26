import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Club roles (N2, owner review pending)
//
// `proto/pages/clubs-a/detail.js` `managePane`: the 现在要做 card follows the owner stage machine
// (`L08OwnerStage`), admins get 带好眼下这一场 with 现场名册与核销 when they hold events / activities.
// Kept as small structs so the owner can move or drop a piece without touching the club page.

/// The 现在要做 card: pulse dot, stage label, hint, the one-line timeline, then the stage's buttons.
struct L08StageCard: View {
    let stage: L08OwnerStage
    let owner: Bool
    /// Admin card: 现场名册与核销 when the preset holds events or activities.
    let rosterButton: Bool
    let offline: Bool
    let onPrimary: () -> Void
    let onSession: () -> Void
    let onRoster: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// 开一场: the text's width plus 18 pt on each side (`width:auto; padding:0 18px`), measured from the text.
    @State private var sessionWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: 6) {
                L08DtPulseDot()
                L08Text(copy: CheinCopy(zh: "现在要做", en: "To do now"), style: .caption, color: CheinPaper.ink2)
            }
            L08Text(copy: stage.label, style: .title3, weight: .bold)
            if let hint = stage.hint, stage != .publish {
                L08Text(copy: hint, style: .footnote, color: CheinPaper.ink2)
            }
            if let lead = stage.lead {
                L08StageLine(reached: lead)
            }
            buttons
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.35), CheinColor.accent.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: CheinRadius.continuous(CheinRadius.m)
        )
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .stroke(CheinPaper.ink.opacity(0.12), lineWidth: 0.5)
        }
        .animation(CheinMotion.push, value: stage.rawValue)
    }

    @ViewBuilder private var buttons: some View {
        let needsNetwork = CheinCopy(zh: "需要联网", en: "Needs a connection")
        if owner && stage.primary {
            // Side by side, the primary filling the rest; below each other at accessibility sizes.
            let stacked: Bool = typeSize.isAccessibilitySize
            let layout: AnyLayout = stacked
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            layout {
                CheinButton(stage.label.text(lang), enabled: !offline, disabledReason: offline ? needsNetwork.text(lang) : nil) {
                    onPrimary()
                }
                if stage.session {
                    let title: String = CheinCopy(zh: "开一场", en: "Host one").text(lang)
                    CheinButton(title, kind: .secondary, enabled: !offline, disabledReason: needsNetwork.text(lang)) {
                        onSession()
                    }
                    .frame(width: stacked || sessionWidth == 0 ? nil : sessionWidth)
                    .background(alignment: .leading) {
                        Text(title)
                            .font(.chein(.body, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 18)
                            .hidden()
                            .background(GeometryReader { (proxy: GeometryProxy) in
                                Color.clear.preference(key: L08StageButtonWidth.self, value: proxy.size.width)
                            })
                    }
                    .onPreferenceChange(L08StageButtonWidth.self) { (width: CGFloat) in sessionWidth = ceil(width) }
                }
            }
        } else if owner && stage == .loading {
            // 读取管理进度… — the primary shows but stays disabled until the stage is known.
            CheinButton(stage.label.text(lang), enabled: false) {}
        } else if !owner && rosterButton {
            CheinButton(CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption").text(lang), kind: .secondary) {
                onRoster()
            }
        }
    }
}

/// The measured width of a button's text with its side padding (L08StageCard 开一场).
private struct L08StageButtonWidth: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// `cy-timeline` as one line: 发布主题 → 邀请商家 → 等待商家回应 → 商家已接受, reached steps in full ink.
struct L08StageLine: View {
    let reached: Int
    @Environment(\.cheinLang) private var lang

    private static let steps: [CheinCopy] = [
        CheinCopy(zh: "发布主题", en: "Publish theme"),
        CheinCopy(zh: "邀请商家", en: "Invite merchants"),
        CheinCopy(zh: "等待商家回应", en: "Waiting for the merchant"),
        CheinCopy(zh: "商家已接受", en: "Merchant accepted")
    ]

    var body: some View {
        Self.steps.enumerated().reduce(Text(verbatim: "")) { (line: Text, item: (offset: Int, element: CheinCopy)) -> Text in
            let piece = Text(verbatim: (item.offset > 0 ? " → " : "") + item.element.text(lang))
                .foregroundColor(item.offset <= reached ? CheinPaper.ink : CheinPaper.ink3)
            return line + piece
        }
        .font(.chein(.caption))
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, CheinRadius.xs / 2)
    }
}

/// Sheet 选择场次 (`data-ca="director"`): a game topic with several sessions; each opens `club-director` or its
/// 本场名册 (`club-event-ops`), as the page decides.
/// `sessions` nil: the review host's two sample rows. Live: the server's rows, or 还没有场次 / 场次加载失败 · 重试.
struct L08DirectorPick: View {
    var sessions: CheinLoad<[L08DirectorSession]>? = nil
    var onRetry: (() -> Void)? = nil
    /// 重试 is reading: shows it and takes no second tap.
    var busy = false
    /// Some theme could not be read: its sessions are missing from the list (部分场次加载失败 with 重试).
    var partlyFailed = false
    var onClose: (() -> Void)? = nil
    let onPick: (_ activityID: String, _ state: String) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "选择场次", en: "Choose a session"), style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
                .padding(.horizontal, onClose == nil ? 0 : CheinHit.minimum + CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .leading) {
                    if let onClose { CheinGlassClose(action: onClose) }
                }
            switch sessions {
            case .none:
                L08Group {
                    CheinRow(
                        CheinCopy(zh: "今天 14:00 · 已开始", en: "Today 14:00 · Started").text(lang),
                        subtitle: CheinCopy(zh: "12 人在场", en: "12 people on site").text(lang)
                    ) {
                        onPick("s1", "live")
                    }
                    CheinRow(
                        CheinCopy(zh: "12月20日 19:30 · 未开始", en: "Dec 20 19:30 · Not started").text(lang),
                        subtitle: CheinCopy(zh: "还没有人到场", en: "No one has arrived yet").text(lang)
                    ) {
                        onPick("s2", "not-started")
                    }
                }
            case .loaded(let rows)?:
                L08Group {
                    ForEach(rows) { row in
                        let line = L08DirectorEntry.subtitle(row)
                        CheinRow(row.title, subtitle: line.map { lang == .en ? $0.en : $0.zh }) {
                            onPick(String(row.id), "normal")
                        }
                    }
                }
                if partlyFailed, let onRetry {
                    HStack(spacing: CheinRadius.xs) {
                        L08Text(copy: CheinCopy(zh: "部分场次加载失败", en: "Some sessions couldn't load"), style: .footnote,
                                color: CheinPaper.ink2)
                        Spacer(minLength: CheinRadius.xs)
                        if busy { ProgressView() }
                        CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang), kind: .secondary, enabled: !busy, haptic: .light) { onRetry() }
                            .fixedSize()
                    }
                    .padding(.leading, CheinSpace.side)
                }
            case .empty?:
                L08Text(copy: CheinCopy(zh: "还没有可管理的活动场次", en: "No sessions to manage yet"), style: .body, color: CheinPaper.ink2)
                    .frame(maxWidth: .infinity)
            case .loading?:
                ProgressView()
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            case .failed?:
                L08Text(copy: CheinCopy(zh: "场次加载失败", en: "Couldn't load the sessions"), style: .body, color: CheinPaper.ink2)
                    .frame(maxWidth: .infinity)
                if let onRetry {
                    HStack(spacing: CheinRadius.xs) {
                        CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang), kind: .secondary, enabled: !busy, haptic: .light) { onRetry() }
                        if busy { ProgressView() }
                    }
                }
            }
        }
    }
}

/// Sheet 发布主题 (`sheets.publish`): the mini-program's mode choice, then `publish-topic` with this club locked.
struct L08PublishModes: View {
    let clubName: CheinCopy
    let onPick: (_ mode: String) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "发布主题", en: "Publish theme"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "城市定向 · 顺序探索", en: "City Orienteering · Ordered exploration").text(lang)) { onPick("1") }
                CheinRow(CheinCopy(zh: "自由探索 · 全点开放", en: "Free Explore · all stops open").text(lang)) { onPick("2") }
            }
            L08Foot(copy: CheinCopy(zh: "发布后归属「\(clubName.zh)」", en: "Published under “\(clubName.en)”"))
        }
    }
}

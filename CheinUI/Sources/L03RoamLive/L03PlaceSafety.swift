import SwiftUI
import CheinDesign
import CheinRoute

// poi-detail · 玩家评价: report and block on another player's review (std-poi-parts-1224). The same words and the same
// provider as posts, comments and profiles (`CheinSafety.data`, L01PostFeed / L06Messages): ⋯ opens the system menu
// 屏蔽 / 举报, 举报 opens the HTML `report-reasons` sheet (zz-social.js), 屏蔽 asks first. The report goes to
// `api/comment/report` (`CheinReportTarget.review`), the target the old review card reported; the block goes to the
// same block call as everywhere, and the author's reviews disappear through `CheinBlocked`.

enum L03ReviewAction: Equatable, Sendable {
    case block, report
}

enum L03ReviewSafetyRule {
    /// The report always names its review: a review without a server id has no 举报.
    static func target(_ review: L03LiveReview) -> CheinReportTarget? {
        guard let id = Int(review.id), id > 0 else { return nil }
        return .review(id: id)
    }

    /// The ⋯ menu of one review: nothing on the player's own review; 屏蔽 only with a real author id.
    static func actions(_ review: L03LiveReview, viewerID: Int?) -> [L03ReviewAction] {
        if let viewerID, let author = review.memberID, author == viewerID { return [] }
        var actions: [L03ReviewAction] = []
        if let author = review.memberID, author > 0 { actions.append(.block) }
        if target(review) != nil { actions.append(.report) }
        return actions
    }

    /// A blocked author's review is not shown.
    static func hidden(_ review: L03LiveReview, blocked: Set<Int>) -> Bool {
        guard let author = review.memberID, author > 0 else { return false }
        return blocked.contains(author)
    }

    /// The line after a report: the thanks only when the server accepted it.
    static func reportReply(_ result: CheinSafetyResult) -> CheinCopy {
        switch result {
        case .done: return L03SafetyCopy.reportSent
        case .unconfirmed:
            return CheinCopy(zh: CheinSafety.reportUnconfirmedTitle.zh, en: CheinSafety.reportUnconfirmedTitle.en)
        default:
            let text = CheinSafety.failureText(result)
            return CheinCopy(zh: text.zh, en: text.en)
        }
    }

    /// The sheet closes when the server accepted the report, or when its answer is unknown (it may have arrived, so it
    /// is never sent twice); a refusal keeps the sheet open with the reason the player picked.
    static func reportCloses(_ result: CheinSafetyResult) -> Bool {
        switch result {
        case .done, .unconfirmed: return true
        case .signedOut, .failed: return false
        }
    }

    /// The line after a block: 已屏蔽 only when the server accepted it.
    static func blockReply(_ result: CheinSafetyResult) -> CheinCopy {
        guard result != .done else { return L03SafetyCopy.blocked }
        let text = CheinSafety.failureText(result)
        return CheinCopy(zh: text.zh, en: text.en)
    }
}

/// A sentence the server sent (it writes Chinese only): an English page keeps the page's own line.
enum L03ServerLine {
    static func shown(_ message: String?, _ lang: CheinLang) -> String? {
        guard let message = message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty else { return nil }
        guard lang == .en else { return message }
        let han = message.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        return han ? nil : message
    }

    static func shown(_ message: String?, _ lang: CheinLang, own: CheinCopy) -> String {
        shown(message, lang) ?? own.text(lang)
    }

    /// The page's own line for a refusal without a readable reason.
    static var refused: CheinCopy {
        let text = CheinSafety.failureText(.failed(message: nil))
        return CheinCopy(zh: text.zh, en: text.en)
    }
}

/// The one text of a team report: the reason, then the note, at most 200 characters (`TeamReportRules.reasonLimit`).
enum L03TeamReport {
    static let limit = 200

    static func text(_ reason: String, note: String) -> String {
        let whole: String = note.isEmpty ? reason : reason + "：" + note
        return String(whole.prefix(limit))
    }
}

/// Words of posts and comments (L01PostFeed, L06Messages PostViews and PeopleKit), kept word for word.
enum L03SafetyCopy {
    static let block = CheinCopy(zh: "屏蔽", en: "Block")
    static let report = CheinCopy(zh: "举报", en: "Report")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let blockMessage = CheinCopy(zh: "屏蔽后不再显示 TA 的帖文和评论，TA 也不能给你发消息。", en: "You won't see their posts or comments, and they can't message you.")
    static let blocked = CheinCopy(zh: "已屏蔽，不再显示 TA 的内容", en: "Blocked. Their posts are hidden.")
    static let reportSent = CheinCopy(zh: "已提交举报，处理结果会通知你", en: "Report submitted. We'll notify you of the result.")
    /// `report-reasons`: 举报 + what, 24 小时内处理.
    static let reportTitle = CheinCopy(zh: "举报评价", en: "Report review")
    static let reportLead = CheinCopy(zh: "24 小时内处理", en: "Handled within 24 hours")
    static let submit = CheinCopy(zh: "提交举报", en: "Submit report")
    static let pickFirst = CheinCopy(zh: "先选择一个原因", en: "Pick a reason first")
    static let note = CheinCopy(zh: "补充说明（选填）", en: "Additional details (optional)")
    static let noteLabel = CheinCopy(zh: "补充说明", en: "Additional notes")
    static let player = CheinCopy(zh: "玩家", en: "Player")

    static func blockTitle(_ name: String) -> CheinCopy {
        CheinCopy(zh: "屏蔽 \(name)？", en: "Block \(name)?")
    }

    /// zz-social.js REASONS, in the HTML order (the same list as L06PeopleReportSheet).
    static let reasons: [(title: CheinCopy, detail: CheinCopy)] = [
        (CheinCopy(zh: "垃圾广告或引流", en: "Spam ads or lead generation"), CheinCopy(zh: "推广、刷屏、诱导加群", en: "Promotion, spam, luring people into groups")),
        (CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"), CheinCopy(zh: "侮辱、威胁、骚扰", en: "Insults, threats, harassment")),
        (CheinCopy(zh: "色情或低俗", en: "Sexual or vulgar content"), CheinCopy(zh: "不适合公开展示的内容", en: "Content not suitable for public display")),
        (CheinCopy(zh: "诈骗或虚假信息", en: "Scam or misinformation"), CheinCopy(zh: "假活动、假票、索要钱款", en: "Fake events, fake tickets, asking for money")),
        (CheinCopy(zh: "危险行为", en: "Dangerous behavior"), CheinCopy(zh: "鼓励危险路线或违规进入场所", en: "Encouraging dangerous routes or trespassing")),
        (CheinCopy(zh: "侵犯版权或隐私", en: "Copyright or privacy violation"), CheinCopy(zh: "盗用照片、泄露他人信息", en: "Stolen photos, leaking others' info")),
        (CheinCopy(zh: "其他", en: "Other"), CheinCopy(zh: "写下具体原因", en: "Describe the reason"))
    ]
}

/// ⋯ on another player's review: the system menu 屏蔽 / 举报 (`.r4-more`, 44 pt).
struct L03ReviewMore: View {
    let review: L03LiveReview
    let actions: [L03ReviewAction]
    let onBlock: () -> Void
    let onReport: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Menu {
            if actions.contains(.block) {
                Button(action: onBlock) {
                    Label(L03SafetyCopy.block.text(lang), systemImage: "hand.raised")
                }
            }
            if actions.contains(.report) {
                Button(role: .destructive, action: onReport) {
                    Label(L03SafetyCopy.report.text(lang), systemImage: "exclamationmark.triangle")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L03SafetyCopy.more.text(lang)))
        .accessibilityHint(Text((review.name ?? L03SafetyCopy.player.text(lang))))
    }
}

/// The report sheet of the approved HTML (`report-reasons`): 举报评价 · 24 小时内处理, one reason, an optional note,
/// 提交举报 (disabled until a reason is picked). It closes and thanks only after the server accepted the report; a
/// refusal stays in the sheet with the reason kept. Hosted by the page's sheet stack (`L03SheetHost`, tall).
@MainActor
struct L03ReviewReportSheet: View {
    let title: CheinCopy
    /// Sends the picked reason and the note.
    let send: @MainActor (String, String) async -> CheinSafetyResult
    /// Closes the sheet; the line is the page's notice after it (the thanks, or nil when the player closed it).
    let finished: (CheinCopy?) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var pick: Int?
    @State private var note = ""
    @State private var busy = false
    @State private var failure: CheinCopy?
    @State private var pickTicks = 0
    @State private var failTicks = 0

    /// 举报评价 through the kit's safety provider.
    init(target: CheinReportTarget, finished: @escaping (CheinCopy?) -> Void) {
        title = L03SafetyCopy.reportTitle
        send = { reason, note in
            guard let safety = CheinSafety.data else { return .failed(message: nil) }
            return await safety.report(target, reason: reason, note: note)
        }
        self.finished = finished
    }

    /// 举报队伍 through the page's own data; the server takes one text.
    init(teamID: String, data: L03RoamLiveData, finished: @escaping (CheinCopy?) -> Void) {
        title = L03Text.reportTeam
        send = { reason, note in
            await data.reportTeam(id: teamID, reason: L03TeamReport.text(reason, note: note))
        }
        self.finished = finished
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(L03SafetyCopy.reportLead.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                L03R4Group {
                    ForEach(Array(L03SafetyCopy.reasons.enumerated()), id: \.offset) { index, reason in
                        Button {
                            pick = index
                            failure = nil
                            pickTicks += 1
                        } label: {
                            L03R4Row(title: reason.title.text(lang), subtitle: reason.detail.text(lang), chevron: false,
                                     divider: index > 0, checked: pick == index)
                        }
                        .buttonStyle(L03R4RowStyle())
                        .accessibilityAddTraits(pick == index ? .isSelected : [])
                        .disabled(busy)
                    }
                }
                TextField(L03SafetyCopy.note.text(lang), text: $note, axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(2...5)
                    .padding(CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                    .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(Text(L03SafetyCopy.noteLabel.text(lang)))
                    .onChange(of: note) { _, next in
                        if next.count > 200 { note = String(next.prefix(200)) }
                    }
                if let failure {
                    Text(failure.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                }
                VStack(spacing: CheinRadius.xs) {
                    // The reason is the centred line below, as in the HTML; the button draws none of its own.
                    CheinButton(L03SafetyCopy.submit.text(lang), enabled: pick != nil && !busy, haptic: .light) { submit() }
                    if pick == nil {
                        Text(L03SafetyCopy.pickFirst.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .l03SheetBody(title.text(lang)) { finished(nil) }
        .cheinHaptic(.selection, trigger: pickTicks)
        .cheinHaptic(.warning, trigger: failTicks)
    }

    private func submit() {
        guard !busy, let index = pick, L03SafetyCopy.reasons.indices.contains(index) else { return }
        busy = true
        let reason = L03SafetyCopy.reasons[index].title.zh
        let detail = note.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { @MainActor in
            let result = await send(reason, detail)
            busy = false
            if L03ReviewSafetyRule.reportCloses(result) {
                finished(L03ReviewSafetyRule.reportReply(result))
            } else {
                failure = L03ReviewSafetyRule.reportReply(result)
                failTicks += 1
            }
        }
    }
}

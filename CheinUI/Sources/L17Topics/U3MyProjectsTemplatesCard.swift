import SwiftUI
import CheinDesign

// MARK: - my-projects › 模板 (u3): cards
//
// Mini-program `.mp-card` for the 模板 tab: cover | tag · 广场 word · status word on the right / bold title /
// 引用 · 分钟 / 审核意见, then a hairline and the ops row (outlined capsules, 删除 in red).

/// Sizes taken from the mini-program (rpx × 402 / 750), scaled with Dynamic Type.
private enum U3MyProjectsTemplatesMetric {
    /// `.mp-cover` 176 rpx.
    static let cover: CGFloat = 94
    /// `.mp-card` radius-xl.
    static let cardRadius: CGFloat = CheinRadius.card
}

struct U3MyProjectsTemplatesCard: View {
    let row: U3MyProjectsTemplatesRow
    /// The op whose write is running on this card, if any.
    var busy: U3MyProjectsTemplatesOp?
    let open: () -> Void
    let act: (U3MyProjectsTemplatesOp) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var cover = U3MyProjectsTemplatesMetric.cover

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: open) { header }
                .buttonStyle(L17PressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
            if !row.ops.isEmpty {
                Divider()
                    .overlay(CheinColor.separator)
                opsRow
            }
        }
        .padding(.horizontal, CheinRadius.m)
        .padding(.top, CheinRadius.m)
        .padding(.bottom, row.ops.isEmpty ? CheinRadius.m : 0)
        .background(CheinColor.surface, in: CheinRadius.continuous(U3MyProjectsTemplatesMetric.cardRadius))
        .contextMenu {
            // Imported games open their own menu on tap (the visible way in), so they add no context menu.
            if row.kind != .imported {
                Button { open() } label: { Label(L17Copy("查看", "View").text(lang), systemImage: "doc.text") }
            }
            ForEach(row.ops) { op in
                Button(role: op.destructive ? .destructive : nil) { act(op) } label: {
                    Label(op.title.text(lang), systemImage: op.symbol)
                }
            }
        }
    }

    private var layout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
    }

    private var header: some View {
        layout {
            L17Mark(symbol: row.symbol, picture: row.cover)
                .frame(width: cover, height: cover)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if row.kind == .topicTemplate {
                    title
                    U3MyProjectsTemplatesTag(title: L17Copy("主题模板", "Topic template"))
                } else {
                    headLine
                    title
                    if let meta = row.kind == .imported ? row.note : row.meta {
                        Text(meta.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .monospacedDigit()
                    }
                    if let reason = row.reason {
                        Text(L17Copy("个人审核：\(reason.zh)", "Review: \(reason.en)").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    if let reason = row.marketReason {
                        Text(L17Copy("广场：\(reason.zh)", "Square: \(reason.en)").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var title: some View {
        Text(row.title.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
    }

    /// `.mp-head`: type tag, 广场 word, then the short status on the right (white for 通过, grey otherwise; the word
    /// itself carries the meaning, colour never alone).
    private var headLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CheinRadius.xs) { headParts }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) { headParts }
        }
    }

    @ViewBuilder
    private var headParts: some View {
        U3MyProjectsTemplatesTag(title: row.kind == .imported ? L17Copy("导入游戏", "Imported game") : L17Copy("节点玩法", "Node game"))
        if let market = row.market {
            Text(market.word.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        Spacer(minLength: 0)
        Text(row.personal.word.text(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(row.personal == .approved ? CheinColor.textPrimary : CheinColor.textSecondary)
            .fixedSize()
        if row.kind == .imported {
            Image(systemName: "ellipsis")
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
        }
    }

    /// `.mp-ops`: right-aligned capsules; they wrap onto more lines at large text sizes.
    private var opsRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CheinRadius.xs) {
                Spacer(minLength: 0)
                ForEach(row.ops) { opButton($0) }
            }
            L17ProjFlow(spacing: CheinRadius.xs) {
                ForEach(row.ops) { opButton($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CheinRadius.xs / 2)
    }

    private func opButton(_ op: U3MyProjectsTemplatesOp) -> some View {
        Button { act(op) } label: {
            U3MyProjectsTemplatesOpFace(title: op.title, destructive: op.destructive, busy: busy == op)
        }
        .buttonStyle(L17PressStyle())
        .disabled(busy != nil)
        .accessibilityLabel(Text(accessibility(op).text(lang)))
    }

    private func accessibility(_ op: U3MyProjectsTemplatesOp) -> CheinCopy {
        switch op {
        case .submit: L17Copy("提交广场审核", "Submit to the square for review")
        case .audit: L17Copy("查看\(row.title.zh)的审核记录", "Review history of \(row.title.en)")
        case .delete: L17Copy("删除\(row.title.zh)", "Delete \(row.title.en)")
        default: op.title
        }
    }
}

/// `.mp-type`: small label on the raised fill.
struct U3MyProjectsTemplatesTag: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(title.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.xs)
            .padding(.vertical, 2)
            .background(CheinColor.raised, in: Capsule())
            .fixedSize()
    }
}

/// `.mp-op`: outlined capsule, 44 pt tall; 删除 is red text on a red hairline.
struct U3MyProjectsTemplatesOpFace: View {
    let title: CheinCopy
    var destructive: Bool = false
    var busy: Bool = false
    @Environment(\.cheinLang) private var lang

    private var tone: Color { destructive ? CheinColor.destructive : CheinColor.textPrimary }

    var body: some View {
        HStack(spacing: CheinRadius.xs / 2) {
            Text(title.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(tone)
            if busy {
                ProgressView()
                    .controlSize(.mini)
                    .tint(tone)
            }
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .frame(minHeight: CheinHit.minimum)
        .overlay(Capsule().strokeBorder(destructive ? CheinColor.destructive.opacity(0.4) : CheinColor.separator, lineWidth: 1))
        .opacity(busy ? 0.6 : 1)
        .contentShape(Capsule())
    }
}

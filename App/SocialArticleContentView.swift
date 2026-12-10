import SwiftUI

/// Native selectable text only. The projection contains no URLs or executable markup.
/// The column follows the how-to-play rich text the player reads (`scene-how-to-play-detail` parseHtml):
/// h1 / h2 / h3, paragraphs, lists, and the empty sentence `social.guide.noContent`.
struct SocialArticleContentView: View {
    let article: SocialArticleContent
    init(contents: String) { article = SocialArticleContent(contents) }

    var body: some View {
        Group {
            if article.blocks.isEmpty {
                ContentUnavailableView("social.guide.noContent", systemImage: "doc.text")
            } else {
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                    if article.isLimited { limitedNote }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            if article.blocks.isEmpty, article.isLimited { limitedNote }
        }
    }

    /// One rich-text column. Consecutive list items stay one list, the way `ul` / `ol` wrap their `li`s.
    private var rows: [Row] {
        var built: [Row] = []
        for (index, block) in article.blocks.enumerated() {
            if case .listItem = block.kind, let last = built.indices.last, built[last].isList {
                built[last].pieces.append(Piece(index: index, block: block))
            } else {
                built.append(Row(anchor: index, pieces: [Piece(index: index, block: block)]))
            }
        }
        return built
    }

    @ViewBuilder private func rowView(_ row: Row) -> some View {
        if row.isList {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                ForEach(row.pieces) { piece in
                    listItem(piece.block, index: piece.index)
                }
            }
        } else if let piece = row.pieces.first {
            blockView(piece.block)
                .padding(.top, row.isHeading && row.anchor > 0 ? CYSpacing.xs : 0)
                .modifier(BlockChrome(index: piece.index))
        }
    }

    @ViewBuilder private func blockView(_ block: SocialArticleContent.Block) -> some View {
        switch block.kind {
        case .paragraph:
            prose(block, style: .body, weight: .regular).foregroundStyle(CYColor.textPrimary)
        case .heading(let level):
            prose(block, style: headingStyle(level), weight: .bold)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
        case .listItem:
            EmptyView()
        case .quote:
            quote(block)
        }
    }

    /// `parseHtml` sizes: h1 36rpx bold, h2 34rpx bold, h3 32rpx bold. h4 and below stay bold body.
    private func headingStyle(_ level: Int) -> CYTextStyle {
        switch level {
        case 1: return .sectionTitle
        case 2, 3: return .cardTitle
        default: return .body
        }
    }

    /// Marker gutter is the 40rpx list inset; each nested list adds another inset.
    @ViewBuilder private func listItem(_ block: SocialArticleContent.Block, index: Int) -> some View {
        if case .listItem(let marker, let depth) = block.kind {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: marker)
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .frame(minWidth: CYSpacing.xl, alignment: .leading)
                    .fixedSize(horizontal: true, vertical: false)
                prose(block, style: .body, weight: .regular).foregroundStyle(CYColor.textPrimary)
            }
            .padding(.leading, CGFloat(min(depth, 4)) * CYSpacing.xl)
            .accessibilityElement(children: .combine)
            .modifier(BlockChrome(index: index))
        }
    }

    /// Block quote: left rule, inset, secondary reading text. Colors stay on the player tokens.
    private func quote(_ block: SocialArticleContent.Block) -> some View {
        prose(block, style: .body, weight: .regular)
            .foregroundStyle(CYColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYSpacing.md)
            .background(alignment: .leading) {
                Rectangle()
                    .fill(CYColor.borderStrong)
                    .frame(width: CYSpacing.xs)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            .background(CYColor.bgSurfaceSubtle)
    }

    private func prose(_ block: SocialArticleContent.Block, style: CYTextStyle, weight: Font.Weight) -> some View {
        reading(block, style: style, weight: weight).modifier(ArticleReadingLeading())
    }

    /// Fonts live on each run so bold and italic survive the reading face.
    private func reading(_ block: SocialArticleContent.Block, style: CYTextStyle, weight: Font.Weight) -> Text {
        block.runs.reduce(Text(verbatim: "")) { result, run in
            var span: Text = Text(verbatim: run.text).cyText(style, weight: run.bold ? .bold : weight)
            if run.italic { span = span.italic() }
            return result + span
        }
    }

    private var limitedNote: some View {
        Label("social.article.limited", systemImage: "scissors")
            .cyText(.bodyCompact)
            .foregroundStyle(CYColor.textSecondary)
            .accessibilityIdentifier("social.article.limited")
    }
}

private struct Row: Identifiable {
    let anchor: Int
    var pieces: [Piece]
    var id: Int { anchor }
    var isList: Bool {
        guard let kind = pieces.first?.block.kind else { return false }
        if case .listItem = kind { return true }
        return false
    }
    var isHeading: Bool {
        guard let kind = pieces.first?.block.kind else { return false }
        if case .heading = kind { return true }
        return false
    }
}

private struct Piece: Identifiable {
    let index: Int
    let block: SocialArticleContent.Block
    var id: Int { index }
}

/// Same selectable block id the article tests already look up.
private struct BlockChrome: ViewModifier {
    let index: Int
    func body(content: Content) -> some View {
        content
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("social.article.block.\(index)")
    }
}

/// `.html-content` line height is the reading leading (1.6). Applied without replacing run fonts.
private struct ArticleReadingLeading: ViewModifier {
    @ScaledMetric private var size: CGFloat
    init() {
        let spec = CYTextStyle.body.spec
        _size = ScaledMetric(wrappedValue: spec.size, relativeTo: spec.relativeTo)
    }
    func body(content: Content) -> some View {
        content.lineSpacing(CYTextStyle.body.spec.lineSpacing(at: size))
    }
}

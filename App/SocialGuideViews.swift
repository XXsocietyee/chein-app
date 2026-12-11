import SwiftUI

private struct SocialInformationSceneSheetKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The list page hosts 玩法详情 in `cy-scene-sheet` (`settings-how-to-play-detail`). The standalone page is `infomationdetail`.
    var socialInformationSceneSheet: Bool {
        get { self[SocialInformationSceneSheetKey.self] }
        set { self[SocialInformationSceneSheetKey.self] = newValue }
    }
}

private enum SocialGuideCopy {
    static func sentence(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "ProfileCurrentReview"))
    }
    /// Scene `scene-how-to-play-detail`: a non-200 body says 服务暂时不可用，请稍后重试; a transport failure says 网络异常，请重试.
    static func sceneDetail(_ error: Error) -> Error {
        if error is CancellationError { return error }
        if let api = error as? APIError {
            switch api {
            case .unauthorized, .notConfigured: return error
            case .httpStatus: return SocialAccountFailure.rejected(code: 0, message: sentence("guideXcx.sceneNetwork"))
            default: return error
            }
        }
        if error is URLError { return SocialAccountFailure.rejected(code: 0, message: sentence("guideXcx.sceneNetwork")) }
        if error is SocialAccountFailure { return SocialAccountFailure.rejected(code: 0, message: sentence("guideXcx.sceneUnavailable")) }
        return error
    }
}

@MainActor struct SocialPlayGuideView: View {
    let reader: any SocialAccountReading
    var onOpenDestination: ((SocialGuideDestination) -> Void)? = nil
    var templateReader: (any DiscoveryReading)? = nil
    var informationDestination: ((SocialInformation) -> AnyView)? = nil
    /// R7-PC-D2-4: MP infomation.wxml:78-83 hosts 玩法详情 as an in-page sheet that closes back to this list.
    @State private var openedDoc: SocialInformation?
    var body: some View {
        // pp8 (MP infomation.wxml): one scroll page on the Liquid canvas, top to bottom 城瘾玩法 → the three mode
        // rows → 现成玩法 → 玩法文档. Not a lazy List: the docs read sits below the fold and a lazy row never ran its
        // refresh (ProfileGuideListReader.refresh bumps the revision; the docs SocialReadScreen re-reads on it).
        ScrollView {
            // vf 12-11 (MP infomation.wxss .gl-sec margin 64rpx 0 24rpx): 64 rpx between blocks, 24 rpx title → content.
            VStack(alignment: .leading, spacing: CYDS.Space.x8) {
                // Mini-program order: the three mode cards right under 城瘾玩法 (no hero line, no section title).
                // vf 12-11 (MP .gl-modes / .gl-mode): three separate cards, 24 rpx apart — not one grouped card.
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(SocialGuideMode.allCases) { mode in
                        SocialGuideVFModeCard(mode: mode, onOpen: onOpenDestination)
                    }
                }
                SocialGuideTemplateSection(reader: templateReader)
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("guideXcx.docs")
                        .cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    // mp-states r3 (MP infomation wxml:63): a failed docs read is 玩法文档加载失败 · 重试.
                    SocialReadScreen(reader: reader, requestKey: "information-list", failureTitle: "guideXcx.docsFailed", load: {
                        // infomation.js successStatusAbnormal: HTTP status other than 200 paints 玩法文档暂时不可用，请稍后重试 under 玩法文档加载失败.
                        do { return try await reader.informationList() }
                        catch let error as APIError {
                            if case .httpStatus = error {
                                throw SocialAccountFailure.rejected(code: 0, message: SocialGuideCopy.sentence("guideXcx.docsUnavailable"))
                            }
                            throw error
                        }
                    }) { decoded in
                        // PlayGuideInformationListPage keeps only usable rows; an all-unusable list is the empty phase.
                        let rows = decoded.filter(\.isUsable)
                        if rows.isEmpty {
                            // MP cy-empty kind="empty" 暂无玩法说明 (no action).
                            CYLiquidEmptyState(systemImage: "tray", title: "guideXcx.docsEmpty", titleIdentifier: "social.guide.docsEmpty")
                        } else {
                            // MP `gl-docs`: one card of cy-cell rows (title + description, arrow). No thumbnail.
                            // vf 12-11: the card is --cy-bg-card + 1 rpx --cy-border-card, radius-md, no inner padding.
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(rows) { row in
                                    let title = row.title.trimmingCharacters(in: .whitespacesAndNewlines)
                                    CYGroupedRow(verbatim: title.isEmpty ? "—" : row.title, subtitle: row.summary) { openedDoc = row }
                                        .accessibilityIdentifier("social.information.\(row.id)")
                                }
                            }
                            .modifier(SocialGuideVFCardSurface())
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            // vf 12-11: cy-page-title margin-bottom space-2 above the modes; .gl-bottom-pad space-6 at the end.
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x8)
        }
        // vf 12-11 (MP infomation.wxss page/.info-shell): flat --cy-bg-page, no ambient glow.
        .socialLiquidCanvas()
        // PC-D-2-3 · vf 12-11: MP cy-page-title 城瘾玩法 is the large left title (58 rpx), not a small bar title.
        .cyLargePageTitle("social.guide.title")
        .accessibilityIdentifier("social.guide")
        .cySheet(item: $openedDoc) { row in
            NavigationStack {
                Group {
                    if let informationDestination { informationDestination(row) }
                    else { AnyView(SocialInformationView(id: row.id, reader: reader)) }
                }
                .environment(\.socialInformationSceneSheet, true)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        // v3 §7: no hand-drawn ✕ in a sheet; the bar carries the word 关闭 (VoiceOver keeps 关闭玩法详情).
                        Button { openedDoc = nil } label: { Text("action.close") }
                            .accessibilityLabel(Text("guideXcx.closeDetail", tableName: "ProfileCurrentReview"))
                            .accessibilityIdentifier("social.information.close")
                    }
                }
            }
            .cySheet()
        }
    }
}
/// vf 12-11 (MP infomation.wxml .gl-mode): icon circle (72 rpx, --cy-bg-elevated, 1 rpx --cy-border-line) + mode name
/// (card-title 700) on the left, the short primary 去看看 on the right, in one row of a separate card.
private struct SocialGuideVFModeCard: View {
    let mode: SocialGuideMode
    var onOpen: ((SocialGuideDestination) -> Void)?
    @State private var tap = 0
    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: mode.xcxIcon)
                    .cyText(.sheetTitle, weight: .regular)
                    .foregroundStyle(CYColor.textPrimary)
                    .frame(width: VFTP.rpx(72), height: VFTP.rpx(72))
                    .background(CYColor.bgElevated, in: Circle())
                    .overlay(Circle().strokeBorder(CYColor.borderStrong, lineWidth: VFTP.rpx(1)))
                    .accessibilityHidden(true)
                Text(mode.titleKey)
                    .cyText(.cardTitle, weight: .bold)
                    .foregroundStyle(CYColor.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onOpen {
                Button {
                    tap += 1; onOpen(mode.destination)
                } label: {
                    Text("guideXcx.go")
                }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .cyHaptic(.selection, trigger: tap)
                .accessibilityLabel(Text(mode.titleKey))
                .accessibilityIdentifier("social.guide.\(mode.rawValue)")
            }
        }
        .padding(.vertical, CYDS.Space.x3)
        .padding(.horizontal, CYDS.Space.x4)
        .modifier(SocialGuideVFCardSurface())
        .themeDomain(.player)
    }
}

/// vf 12-11 (MP infomation.wxss .gl-mode / .gl-docs): --cy-bg-card fill, 1 rpx --cy-border-card, --cy-radius-md.
private struct SocialGuideVFCardSurface: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYColor.bgSurface, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(CYColor.borderSubtle, lineWidth: VFTP.rpx(1)))
    }
}

@MainActor struct SocialInformationView: View {
    let id: Int
    let reader: any SocialAccountReading
    @Environment(\.dismiss) private var dismiss
    @Environment(\.socialInformationSceneSheet) private var inSceneSheet
    /// R7-PC-D3-1 (MP infomationdetail.js setNavigationBarTitle): the standalone page bar shows the article title.
    /// The list sheet keeps the scene title 玩法详情.
    @State private var articleTitle: String?
    var body: some View {
        List {
            // Mini-program missing-param shell: 链接已失效 with one 返回.
            if id <= 0 {
                ContentUnavailableView {
                    Label("mp.common.linkExpired", systemImage: "info.circle")
                } actions: { CYStateActions {
                    Button("action.back") { dismiss() }.buttonStyle(.cy(.secondary))
                } }.listRowBackground(Color.clear)
            }
            else {
                // The scene sheet says 玩法说明加载失败. The standalone page (infomationdetail.wxml) says 加载失败.
                SocialReadScreen(reader: reader, requestKey: "information-\(id)", failureTitle: inSceneSheet ? "guideXcx.detailFailed" : "mp.common.loadFailed", load: {
                    let scene = inSceneSheet
                    do { return try await reader.information(id: id) }
                    catch { if scene { throw SocialGuideCopy.sceneDetail(error) } else { throw error } }
                }) { row in
                    // subpackageA/pages/infomationdetail: removed, mismatched, or blank documents never render as an article.
                    let page = InformationDetailPageModel(readCapabilityPresent: true, path: InformationDetailPageModel.contractPath,
                                                          requestedID: id, outcome: .article(row))
                    switch page.phase {
                    case .ready(let article):
                        // Scene empty contents: 这篇玩法说明暂时没有内容 · 返回, with no article title in the body.
                        // The standalone page keeps the title and an empty rich-text body, and does not paint that sentence.
                        if page.bodyKey != nil, inSceneSheet {
                            ContentUnavailableView(LocalizedStringKey(InformationDetailPageModel.Copy.noContent), systemImage: "doc.text").listRowBackground(Color.clear)
                            CYStateActions { Button("action.back") { dismiss() }.buttonStyle(.cy(.secondary)) }
                        } else {
                            SocialInformationCover(id: article.id, title: article.title, created: page.createTimeDisplay)
                                .onAppear { articleTitle = article.title }
                            if let contents = article.contents, page.bodyKey == nil {
                                // R9-PC-D3-1 (MP infomationdetail.js:116-125 rich-text keeps <img> and <a> in place): text, images
                                // and links render in document order. Without media the whole body is one text block, as before.
                                let segments = SocialArticleMediaBlocks.segments(contents)
                                if segments.contains(where: \.isMedia) {
                                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                                        switch segment {
                                        case .html(let part):
                                            if !SocialArticleContent(part).blocks.isEmpty { SocialArticleContentView(contents: part) }
                                        case .media(let block):
                                            SocialArticleRichBlocksView(blocks: [block])
                                                .accessibilityIdentifier("social.article.media")
                                        }
                                    }
                                } else {
                                    SocialArticleContentView(contents: contents)
                                }
                            }
                        }
                    case .empty(.removed):
                        // R7-PC-D3-4 (MP infomationdetail.wxml:21-23): the removed state leads back to the list.
                        ContentUnavailableView {
                            Label(LocalizedStringKey(InformationDetailPageModel.Copy.removed), systemImage: "doc")
                        } actions: { CYStateActions {
                            Button("guideXcx.backToList") { dismiss() }.buttonStyle(.cy(.secondary))
                        } }
                            .accessibilityIdentifier(page.accessibilityIdentifier ?? "").listRowBackground(Color.clear)
                    case .empty(.incompleteLink):
                        // mp-states r3 (MP cy-empty kind="missing-param" 链接已失效 · cta 返回).
                        ContentUnavailableView {
                            Label(LocalizedStringKey(InformationDetailPageModel.Copy.incompleteLink), systemImage: "link")
                        } actions: { CYStateActions {
                            Button("action.back") { dismiss() }.buttonStyle(.cy(.secondary))
                        } }
                            .accessibilityIdentifier(page.accessibilityIdentifier ?? "").listRowBackground(Color.clear)
                    case .unknown:
                        // scene-how-to-play-detail: a 200 body with no contents is empty, including a blank title.
                        // It paints 这篇玩法说明暂时没有内容 and 返回. No article title, and no em dash.
                        if inSceneSheet, SocialText.nonempty(row.contents) == nil {
                            ContentUnavailableView(LocalizedStringKey(InformationDetailPageModel.Copy.noContent), systemImage: "doc.text").listRowBackground(Color.clear)
                            CYStateActions { Button("action.back") { dismiss() }.buttonStyle(.cy(.secondary)) }
                        } else if SocialText.nonempty(row.contents) == nil, row.id == id {
                            // Standalone page: the title line and an empty body. Not the empty sentence, and not an em dash.
                            SocialInformationCover(id: row.id, title: row.title, created: SocialText.nonempty(row.createTime))
                                .onAppear { articleTitle = row.title }
                        } else {
                            // A mismatched row that still has contents is not this empty body. A missing id is 链接已失效 above.
                            ContentUnavailableView {
                                Label { Text("informationDetail.state.unknown", tableName: "ProfileCurrentReview") } icon: { Image(systemName: "questionmark.folder") }
                            } actions: { CYStateActions {
                                Button("action.back") { dismiss() }.buttonStyle(.cy(.secondary))
                            } }
                                .accessibilityIdentifier(page.accessibilityIdentifier ?? "").listRowBackground(Color.clear)
                        }
                    case .loading, .error, nil:
                        EmptyView()
                    }
                }
                // vf 12-11 (MP infomationdetail.wxss .container): every state and the article lie flat on the page —
                // no row cards, no row separators (the modifiers reach each row the read screen yields).
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        // vf 12-11 (MP infomationdetail.wxss page/.container): flat --cy-bg-page, no ambient glow.
        .socialLiquidCanvas()
        .modifier(SocialInformationTitle(articleTitle: inSceneSheet ? nil : articleTitle))
        .toolbar {
            if id > 0, !inSceneSheet { ToolbarItem(placement: .topBarTrailing) { informationShare } }
        }
        .themeDomain(.player)
        .tint(CYDomainPalette(.player).brand)
        .accessibilityIdentifier("social.information.detail")
    }

    /// infomationdetail.js onShareAppMessage: the card title is the article title, or 文章详情 when that title is empty.
    private var shareSubject: Text {
        let title = articleTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if title.isEmpty { return Text("guideXcx.shareFallback", tableName: "ProfileCurrentReview") }
        return Text(verbatim: title)
    }

    /// Parsed information path shares its URL. Otherwise the mini-program path text. Both nil hides the key.
    @ViewBuilder private var informationShare: some View {
        if let url = PublicContentShareLink.information(id: id) {
            ShareLink(item: url, subject: shareSubject) { Label("activity.share", systemImage: "square.and.arrow.up") }
                .accessibilityIdentifier("social.information.share")
        } else if let copy = PublicContentShareLink.informationCopyText(id: id), !copy.isEmpty {
            ShareLink(item: copy, subject: shareSubject) { Label("activity.share", systemImage: "square.and.arrow.up") }
                .accessibilityIdentifier("social.information.share")
        }
    }
}

/// Decorative generated art for information articles (no remote image in the contract): tonal gradient keyed by id.
struct SocialInformationArt: View {
    let id: Int
    var large = false
    var body: some View {
        // A thumbnail placeholder in the system fill, like a document thumbnail in Files.
        RoundedRectangle(cornerRadius: large ? 12 : 8, style: .continuous)
            .fill(.quaternary)
            .overlay(alignment: large ? .topTrailing : .center) {
                Image(systemName: abs(id) % 2 == 0 ? "text.book.closed" : "doc.text")
                    .font(large ? .largeTitle.weight(.thin) : .title3.weight(.light))
                    .foregroundStyle(.secondary)
                    .padding(large ? 16 : 0)
            }
            .accessibilityHidden(true)
    }
}

/// Article header as in `infomationdetail`: title, create time, a hairline, the tutorial disclaimer, a hairline.
struct SocialInformationCover: View {
    let id: Int
    let title: String
    let created: String?
    var body: some View {
        // vf 12-11 (MP infomationdetail.wxss): .detail-title section-title bold primary, 20 rpx to .detail-meta;
        // .detail-meta carries the create time (label, --cy-text-secondary), 20 rpx padding, a 1 rpx --cy-border-line
        // underline and 32 rpx to the content. .detail-content starts 48 rpx under the page title.
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, VFTP.rpx(20))
            if let created {
                Text(verbatim: created).cyText(.label, monospacedDigit: true).foregroundStyle(CYColor.textTertiary)
                    .accessibilityIdentifier("social.information.createTime")
            }
            Divider().overlay(CYColor.borderStrong)
                .padding(.top, VFTP.rpx(20))
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CYDS.Space.x6)
        .padding(.bottom, CYDS.Space.x4)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        // R7-PC-D3-5 MP-first: infomationdetail.wxml:30-41 is title + createTime, then the content; no disclaimer row.
    }
}

/// R7-PC-D3-1: 玩法详情 while loading, then the article's own title (inline).
private struct SocialInformationTitle: ViewModifier {
    let articleTitle: String?
    func body(content: Content) -> some View {
        if let articleTitle, !articleTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            content.cyPageTitle(verbatim: articleTitle)
        } else {
            content.cyPageTitle("guideXcx.detailTitle")
        }
    }
}

/// R7-PC-D3-2: `<img src>` and `<a href>` from a CMS article, https only, capped. Text stays with `SocialArticleContent`.
enum SocialArticleMediaBlocks {
    static let maximumBlocks = 24
    /// R9-PC-D3-1: one article split at each kept https `<img>` / `<a>`, in document order.
    enum Segment { case html(String), media(SocialArticleRichBlock)
        var isMedia: Bool { if case .media = self { return true } else { return false } }
    }
    static func segments(_ html: String) -> [Segment] {
        guard html.utf16.count <= 65_536 else { return [.html(html)] }
        let pattern = #"<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["'][^>]*>|<a\b[^>]*?\bhref\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [.html(html)] }
        let ns = html as NSString
        var out: [Segment] = []
        var cursor = 0
        var kept = 0
        for match in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            if kept >= maximumBlocks { break }
            func group(_ index: Int) -> String? {
                let range = match.range(at: index)
                return range.location == NSNotFound ? nil : ns.substring(with: range)
            }
            let block: SocialArticleRichBlock?
            if let src = group(1).flatMap(secureURL) {
                block = .image(id: "img-\(kept)", url: src)
            } else if let href = group(2).flatMap(secureURL) {
                let label = (group(3) ?? "").replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                block = .link(id: "a-\(kept)", title: label.isEmpty ? href : String(label.prefix(120)), url: href)
            } else { block = nil }
            guard let block else { continue }
            if match.range.location > cursor {
                out.append(.html(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))))
            }
            out.append(.media(block))
            cursor = match.range.location + match.range.length
            kept += 1
        }
        if cursor < ns.length { out.append(.html(ns.substring(from: cursor))) }
        return out
    }
    static func extract(_ html: String) -> [SocialArticleRichBlock] {
        guard html.utf16.count <= 65_536 else { return [] }
        let pattern = #"<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["'][^>]*>|<a\b[^>]*?\bhref\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        let ns = html as NSString
        var blocks: [SocialArticleRichBlock] = []
        for match in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            if blocks.count >= maximumBlocks { break }
            func group(_ index: Int) -> String? {
                let range = match.range(at: index)
                return range.location == NSNotFound ? nil : ns.substring(with: range)
            }
            if let src = group(1).flatMap(secureURL) {
                blocks.append(.image(id: "img-\(blocks.count)", url: src))
            } else if let href = group(2).flatMap(secureURL) {
                let label = (group(3) ?? "").replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                blocks.append(.link(id: "a-\(blocks.count)", title: label.isEmpty ? href : String(label.prefix(120)), url: href))
            }
        }
        return blocks
    }
    private static func secureURL(_ raw: String) -> String? {
        let value = raw.replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.utf8.count <= 2_048, let url = URL(string: value), url.scheme?.lowercased() == "https", url.host != nil else { return nil }
        return value
    }
}

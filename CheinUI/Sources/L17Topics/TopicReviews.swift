import CheinDesign
import CheinRoute
import Foundation
import PhotosUI
import SwiftUI

// ui-2 · 12-26: 评价 on a live `topic-detail`. The sample section and 评价路线 sheet in Topics.swift are the approved
// look; this file draws the same controls with the server's reviews. The app answers through `L17TopicReviewsData`
// (App/CheinDataL17TopicsLive.swift): `api/comment/list` pages, `api/comment/add` through the app's review writer,
// photos through the app's picture upload, 举报评价 through `CheinSafety` (`.review`, `api/comment/report`).

// MARK: - what the app hands over

/// One review of a theme. `commentID` is the server id 举报评价 needs; a row without one offers no report.
public struct L17LiveReview: Sendable, Equatable, Identifiable {
    public let id: String
    public let commentID: Int?
    public let author: String
    /// The server's date text, as sent.
    public let when: String
    /// 0 when the server sent no score.
    public let rating: Int
    public let verified: Bool
    public let text: String
    public let spoiler: Bool
    public let photos: [String]

    public init(id: String, commentID: Int?, author: String, when: String, rating: Int, verified: Bool, text: String,
                spoiler: Bool, photos: [String]) {
        self.id = id
        self.commentID = commentID
        self.author = author
        self.when = when
        self.rating = rating
        self.verified = verified
        self.text = text
        self.spoiler = spoiler
        self.photos = photos
    }
}

/// One page of `api/comment/list`. `more`: the page was full, so a next page may follow.
public struct L17LiveReviewPage: Sendable, Equatable {
    public let reviews: [L17LiveReview]
    public let more: Bool

    public init(reviews: [L17LiveReview], more: Bool) {
        self.reviews = reviews
        self.more = more
    }
}

/// The score and count of the theme's last read; nil parts were not sent.
public struct L17LiveReviewSummary: Sendable, Equatable {
    public let average: Double?
    public let count: Int?

    public init(average: Double?, count: Int?) {
        self.average = average
        self.count = count
    }
}

/// The answer to 发布评价. Only `posted` is the server's yes.
public enum L17ReviewWriteResult: Sendable, Equatable {
    case posted
    case signIn
    /// The server said no, with its sentence ("" when it gave none); nil: the app did not send it.
    case refused(reason: String?)
    /// The request may have reached the server: the list is read again.
    case unconfirmed
    /// This account already posted a review here.
    case already
    case unavailable
}

public enum L17ReviewPhotoResult: Sendable, Equatable {
    case uploaded(url: String)
    case signIn
    case failed
}

@MainActor public protocol L17TopicReviewsData: AnyObject {
    /// The review list route is offered on this host (false in the US build).
    var l17ReviewsOpen: Bool { get }
    /// 写评价 is offered: the route is offered and the app's review writer is switched on.
    func l17ReviewWriteOpen(topicID: Int) -> Bool
    /// Photos can be added (the upload route and uploader exist).
    var l17ReviewPhotosOpen: Bool { get }
    func l17ReviewSummary(topicID: Int) -> L17LiveReviewSummary?
    /// `page` counts from 1.
    func l17Reviews(topicID: Int, page: Int) async -> CheinLoad<L17LiveReviewPage>
    func l17PostReview(topicID: Int, rating: Int, text: String, photos: [String]) async -> L17ReviewWriteResult
    func l17UploadReviewPhoto(_ data: Data) async -> L17ReviewPhotoResult
}

// MARK: - rules

enum L17ReviewRules {
    /// The server's text limit (`ContextualReviewDraft.maximumContents`, UTF-16 units).
    static let maximumText = 300
    static let maximumPhotos = 9
    /// Rows drawn before 全部 is tapped (the sample shows two).
    static let collapsed = 2

    @MainActor static var provider: (any L17TopicReviewsData)? {
        guard let provider = L17Live.provider else { return nil }
        return provider as? any L17TopicReviewsData
    }

    /// 12 条评价 · 1 review · 12 reviews.
    static func count(_ value: Int) -> CheinCopy {
        CheinCopy(zh: "\(value) 条评价", en: value == 1 ? "1 review" : "\(value) reviews")
    }

    /// 全部 12 条 · All 12; without a count, 全部评价.
    static func showAll(_ value: Int?) -> CheinCopy {
        guard let value, value > 0 else { return CheinCopy(zh: "全部评价", en: "All reviews") }
        return CheinCopy(zh: "全部 \(value) 条", en: "All \(value)")
    }

    /// A next page adds only rows not shown yet, in the server's order.
    static func merge(_ shown: [L17LiveReview], _ next: [L17LiveReview]) -> [L17LiveReview] {
        var known: Set<String> = Set(shown.map(\.id))
        var out: [L17LiveReview] = shown
        for review in next where !known.contains(review.id) {
            known.insert(review.id)
            out.append(review)
        }
        return out
    }

    /// A page that adds nothing new ends the list instead of asking for ever.
    static func hasMore(page: L17LiveReviewPage, added: Int) -> Bool { page.more && added > 0 }

    /// Whole characters up to the limit, never half a pair.
    static func clipped(_ text: String) -> String {
        var out = ""
        for character in text {
            if out.utf16.count + String(character).utf16.count > maximumText { break }
            out.append(character)
        }
        return out
    }

    static func ready(stars: Int, text: String, uploading: Bool) -> Bool {
        (1...5).contains(stars) && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && text.utf16.count <= maximumText && !uploading
    }

    /// Closing asks first once something was typed, rated or added.
    static func asksBeforeClose(stars: Int, text: String, photos: Int) -> Bool {
        stars > 0 || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || photos > 0
    }

    /// Our own line for every answer but `posted`; nil keeps the sheet quiet.
    static func line(_ result: L17ReviewWriteResult) -> CheinCopy? {
        switch result {
        case .posted: return nil
        case .signIn: return CheinCopy(zh: "请先登录", en: "Sign in first")
        case .refused(let reason): return refusal(reason)
        case .unconfirmed: return CheinCopy(zh: "暂时无法确认是否发布。可再次发布，不会重复", en: "Not confirmed yet. You can post again; it won't appear twice.")
        case .already: return CheinCopy(zh: "你已评价过这条路线", en: "You've already reviewed this route")
        case .unavailable: return CheinCopy(zh: "暂时无法发布评价", en: "Reviews can't be posted right now")
        }
    }

    /// 发布评价 refused: the Chinese page shows the server's short sentence, the English page its own line, never a code.
    static func refusal(_ reason: String?) -> CheinCopy {
        guard let reason else { return CheinCopy(zh: "评价没有发布，请稍后再试", en: "Your review wasn't posted. Try again later.") }
        let sentence: String = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower: String = sentence.lowercased()
        let chinese: Bool = sentence.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }
        let shown: Bool = chinese && sentence.count <= 80 && !lower.contains("exception") && !lower.contains("error")
        return CheinCopy(zh: shown ? sentence : "评价未通过，请修改后再发布", en: "Your review wasn't accepted. Edit it and post again.")
    }

    /// The sample's report reasons, as the label sent with `.review`.
    static func reportReason(_ pick: String) -> String? {
        switch pick {
        case "tdt-review-spam": return "垃圾广告"
        case "tdt-review-false": return "不实内容"
        case "tdt-review-abuse": return "辱骂攻击"
        case "tdt-review-other": return "其他原因"
        default: return nil
        }
    }

    static func reportLine(_ result: CheinSafetyResult) -> CheinCopy {
        switch result {
        case .done: return CheinCopy(zh: "举报已提交，我们会尽快处理", en: "Report submitted. We'll handle it soon")
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Sign in first")
        case .failed: return CheinCopy(zh: "没有提交成功，请稍后再试", en: "That didn't go through. Try again later.")
        case .unconfirmed: return CheinCopy(zh: "暂时无法确认结果", en: "Result not confirmed")
        }
    }

    /// The sample's 举报评价 menu, the same ids `handleMenu` already knows.
    static func reportMenu(_ review: L17LiveReview) -> L17Menu {
        L17Menu(id: "tdt-review-\(review.id)", title: L17Copy("举报评价", "Report this review"), items: [
            L17MenuItem(id: "tdt-review-spam", title: L17Copy("垃圾广告", "Spam")),
            L17MenuItem(id: "tdt-review-false", title: L17Copy("不实内容", "False content")),
            L17MenuItem(id: "tdt-review-abuse", title: L17Copy("辱骂攻击", "Abuse")),
            L17MenuItem(id: "tdt-review-other", title: L17Copy("其他原因", "Another reason"))
        ])
    }
}

// MARK: - store

/// The reviews of one theme for one account, owned by its page. A late answer of another theme or account is dropped.
@MainActor final class L17ReviewStore: ObservableObject {
    enum Phase: Equatable { case idle, loading, loaded, empty, failed }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var reviews: [L17LiveReview] = []
    @Published private(set) var more = false
    @Published private(set) var readsMore = false
    @Published private(set) var moreFailed = false
    @Published var expanded = false
    @Published var revealed: Set<String> = []
    /// The review the open 举报评价 menu is about.
    var reportingID: Int?
    @Published private(set) var reporting = false
    private var key = ""
    private var page = 0
    private var turn = 0

    func clear() {
        turn += 1
        phase = .idle
        reviews = []
        more = false
        readsMore = false
        moreFailed = false
        expanded = false
        revealed = []
        reportingID = nil
        page = 0
    }

    /// The first page again. A failed read over shown rows keeps them.
    func read(topicID: Int, account: String?, from data: any L17TopicReviewsData) async {
        let next = "\(account ?? "-")|\(topicID)"
        if next != key { clear() }
        key = next
        turn += 1
        let mine = turn
        if reviews.isEmpty { phase = .loading }
        readsMore = false
        let answer: CheinLoad<L17LiveReviewPage> = await data.l17Reviews(topicID: topicID, page: 1)
        guard mine == turn, key == next else { return }
        switch answer {
        case .loaded(let value):
            reviews = L17ReviewRules.merge([], value.reviews)
            more = value.more && !value.reviews.isEmpty
            page = 1
            moreFailed = false
            phase = reviews.isEmpty ? .empty : .loaded
        case .empty:
            reviews = []
            more = false
            phase = .empty
        case .failed, .loading:
            if reviews.isEmpty { phase = .failed }
        }
    }

    func readMore(topicID: Int, from data: any L17TopicReviewsData) async {
        guard more, !readsMore, phase == .loaded else { return }
        let mine = turn
        let held = key
        readsMore = true
        moreFailed = false
        let answer: CheinLoad<L17LiveReviewPage> = await data.l17Reviews(topicID: topicID, page: page + 1)
        guard mine == turn, held == key else { return }
        readsMore = false
        switch answer {
        case .loaded(let value):
            let before: Int = reviews.count
            reviews = L17ReviewRules.merge(reviews, value.reviews)
            more = L17ReviewRules.hasMore(page: value, added: reviews.count - before)
            page += 1
        case .empty: more = false
        case .failed, .loading: moreFailed = true
        }
    }

    /// One report at a time; the answer of another account or theme is dropped.
    func report(reason: String) async -> CheinSafetyResult? {
        guard let id = reportingID, !reporting, let safety = CheinSafety.data else { return nil }
        let held = key
        reporting = true
        let result: CheinSafetyResult = await safety.report(.review(id: id), reason: reason, note: "")
        reporting = false
        guard held == key else { return nil }
        reportingID = nil
        return result
    }
}

// MARK: - section

/// The live 评价 section: the sample header (score, stars, count, 写评价) over the `.r2a-rv` rows, with loading,
/// empty and failed rows of its own.
struct L17TopicReviewsSection: View {
    @ObservedObject var store: L17ReviewStore
    let topicID: Int
    let data: any L17TopicReviewsData
    let account: String?
    let signedOut: Bool
    let onWrite: () -> Void
    let onSignIn: () -> Void
    let onReport: (L17LiveReview) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var summary: L17LiveReviewSummary? { data.l17ReviewSummary(topicID: topicID) }
    private var total: Int? { summary?.count ?? (store.phase == .empty ? 0 : nil) }
    private var writes: Bool { data.l17ReviewWriteOpen(topicID: topicID) }
    private var reports: Bool { CheinSafety.data != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(L17Copy("评价", "Reviews").text(lang)) {
                if store.phase == .loaded && (store.reviews.count > L17ReviewRules.collapsed || store.more) {
                    Button(action: toggle) {
                        Text((store.expanded ? L17Copy("收起", "Show less") : L17ReviewRules.showAll(total)).text(lang))
                            .foregroundStyle(CheinPaper.accent)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            header
            list
        }
        .task(id: "\(account ?? "-")|\(topicID)") {
            await store.read(topicID: topicID, account: account, from: data)
        }
    }

    private func toggle() {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { store.expanded.toggle() }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            if let average = summary?.average, average > 0 {
                Text(String(format: "%.1f", average))
                    .font(.cheinFigure(44, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
            }
            VStack(alignment: .leading, spacing: 4) {
                if let average = summary?.average, average > 0 {
                    CheinPaperStars(Int(average.rounded()), size: 12)
                }
                if let total {
                    Text((total == 0 ? L17Copy("还没有评价", "No reviews yet") : L17ReviewRules.count(total)).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if writes {
                Button(action: { signedOut ? onSignIn() : onWrite() }) {
                    Text(L17Copy("写评价", "Write a review").text(lang))
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
            }
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.bottom, 14)
    }

    @ViewBuilder private var list: some View {
        switch store.phase {
        case .idle, .loading:
            CheinPaperList {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .accessibilityLabel(Text(L17Copy("正在加载评价", "Loading reviews").text(lang)))
            }
        case .empty:
            CheinPaperList {
                Text(L17Copy("还没有人评价过这条路线", "No one has reviewed this route yet").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                    .padding(.horizontal, 16)
            }
        case .failed:
            CheinPaperList {
                HStack(spacing: 8) {
                    Text(L17Copy("评价没能加载", "Couldn't load reviews").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(action: { Task { await store.read(topicID: topicID, account: account, from: data) } }) {
                        Text(L17Copy("重试", "Try again").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.accent)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 60)
            }
        case .loaded:
            loadedList
        }
    }

    private var loadedList: some View {
        let shown: [L17LiveReview] = store.expanded ? store.reviews : Array(store.reviews.prefix(L17ReviewRules.collapsed))
        return CheinPaperList {
            ForEach(Array(shown.enumerated()), id: \.element.id) { offset, review in
                L17LiveReviewRow(review: review, revealed: store.revealed.contains(review.id), reports: reports && review.commentID != nil,
                                 onReveal: { reveal(review) }, onReport: { onReport(review) })
                    .overlay(alignment: .top) { if offset > 0 { CheinPaperHairline() } }
                    .transition(.l17TdInsert)
            }
            if store.expanded && (store.more || store.readsMore) {
                CheinPaperHairline()
                moreRow
            }
        }
    }

    private var moreRow: some View {
        Button(action: { Task { await store.readMore(topicID: topicID, from: data) } }) {
            Text(moreTitle.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(store.moreFailed ? CheinPaper.danger : CheinPaper.accent)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .disabled(store.readsMore)
    }

    private var moreTitle: CheinCopy {
        if store.readsMore { return L17Copy("加载中…", "Loading…") }
        if store.moreFailed { return L17Copy("没能加载，轻点重试", "Couldn't load. Tap to try again") }
        return L17Copy("更多评价", "More reviews")
    }

    private func reveal(_ review: L17LiveReview) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { _ = store.revealed.insert(review.id) }
    }
}

/// The sample `.r2a-rv` row with a server review; photos show once a spoiler is read.
private struct L17LiveReviewRow: View {
    let review: L17LiveReview
    let revealed: Bool
    let reports: Bool
    let onReveal: () -> Void
    let onReport: () -> Void

    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var photoSide: CGFloat = 64

    private var author: String {
        review.author.isEmpty ? L17Copy("城瘾玩家", "Player").text(lang) : review.author
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(author)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                if review.verified {
                    CheinPaperDot(L17Copy("已实走", "Walked it").text(lang), color: CheinPaper.ink2, style: .caption)
                }
                if review.rating > 0 {
                    CheinPaperStars(review.rating, size: 10)
                        .accessibilityLabel(Text(L17Copy("\(review.rating) 星", review.rating == 1 ? "1 star" : "\(review.rating) stars").text(lang)))
                }
                Spacer(minLength: 4)
                Text(review.when)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .accessibilityElement(children: .combine)
            if review.spoiler && !revealed {
                Button(action: onReveal) {
                    Text(review.text)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .blur(radius: 6)
                        .overlay {
                            Text(L17Copy("含剧透 · 轻点查看", "Spoiler · tap to read").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("含剧透评价，轻点查看", "Review with spoilers. Tap to read it").text(lang)))
            } else {
                if !review.text.isEmpty {
                    Text(review.text)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !review.photos.isEmpty { photos }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            if reports {
                Button(role: .destructive, action: onReport) {
                    Label(L17Copy("举报评价", "Report this review").text(lang), systemImage: "flag")
                }
            }
        }
        .accessibilityActions {
            if reports {
                Button(L17Copy("举报评价", "Report this review").text(lang), action: onReport)
            }
        }
    }

    private var photos: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(review.photos.prefix(L17ReviewRules.maximumPhotos).enumerated()), id: \.offset) { _, url in
                    L17TdArt(symbol: "photo", style: .title3, picture: url)
                        .frame(width: photoSide, height: photoSide)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("\(review.photos.count) 张评价图片", review.photos.count == 1 ? "1 review photo" : "\(review.photos.count) review photos").text(lang)))
    }
}

// MARK: - 评价路线 (live)

/// What the page opens the live sheet with: the theme and the account it was opened for.
struct L17ReviewComposeRequest: Identifiable, Equatable {
    let topicID: Int
    let account: String?
    var id: String { "\(account ?? "-")|\(topicID)" }
}

/// One picked photo: uploading until the server sends its address.
private struct L17ReviewPhoto: Identifiable, Equatable {
    let id = UUID()
    var url: String?
}

/// The sample 评价路线 sheet (stars, text, photos, 发布评价) writing through the app. One send at a time; a refusal
/// keeps what was typed; closing with something typed asks first.
struct L17ReviewComposeSheet: View {
    let request: L17ReviewComposeRequest
    let data: any L17TopicReviewsData
    /// The server said yes: the page shows its notice and reads the list again.
    let onPosted: () -> Void
    /// The answer was lost: the page reads the list again.
    let onUnconfirmed: () -> Void
    let onSignIn: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stars = 0
    @State private var text = ""
    @State private var photos: [L17ReviewPhoto] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var busy = false
    @State private var line: CheinCopy?
    @State private var lineIsError = false
    @State private var photoFailed = false
    @State private var asksClose = false
    @State private var starTaps = 0
    @State private var failTicks = 0

    private var uploading: Bool { photos.contains { $0.url == nil } }
    private var ready: Bool { L17ReviewRules.ready(stars: stars, text: text, uploading: uploading) }
    private var dirty: Bool { L17ReviewRules.asksBeforeClose(stars: stars, text: text, photos: photos.count) }
    private var missing: CheinCopy {
        if stars == 0 { return L17Copy("请先评分", "Pick a rating first") }
        if uploading { return L17Copy("图片上传中", "Photos are uploading") }
        return L17Copy("请输入您的评价内容...", "Write your review...")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L17SheetHeader(title: L17Copy("评价路线", "Rate this route"), isComplete: ready && !busy, missing: missing, onConfirm: submit, onClose: close)
                starRow
                TextField(L17Copy("请输入您的评价内容...", "Write your review...").text(lang), text: $text, axis: .vertical)
                    .lineLimit(4...8)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(CheinRadius.s + 2)
                    .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityLabel(Text(L17Copy("评价内容", "Review text").text(lang)))
                    .onChange(of: text) { _, value in
                        if value.utf16.count > L17ReviewRules.maximumText { text = L17ReviewRules.clipped(value) }
                    }
                    .disabled(busy)
                Text("\(text.utf16.count)/\(L17ReviewRules.maximumText)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(Text(L17Copy("已输入 \(text.utf16.count) 字，最多 \(L17ReviewRules.maximumText) 字", "\(text.utf16.count) of \(L17ReviewRules.maximumText) characters").text(lang)))
                if data.l17ReviewPhotosOpen { photoGrid }
                if photoFailed {
                    L17Text(L17Copy("有图片没有上传成功", "A photo didn't upload"), style: .footnote, color: CheinPaper.danger)
                }
                if let line {
                    L17Text(line, style: .footnote, color: lineIsError ? CheinPaper.danger : CheinColor.textSecondary)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                L17TdBusyPill(title: L17Copy("发布评价", "Post review"), isComplete: ready, busy: busy, action: submit)
            }
            .padding(L17Metric.inset)
        }
        .scrollDismissesKeyboard(.interactively)
        .interactiveDismissDisabled(busy || dirty)
        // The kit's list (QA-564), not a direct confirmation dialog.
        .cheinActions(L17Copy("放弃这条评价？", "Discard this review?").text(lang), isPresented: $asksClose,
                      actions: [CheinPopupAction(L17Copy("放弃", "Discard").text(lang), role: .destructive) { dismiss() }],
                      cancel: L17Copy("继续编辑", "Keep editing").text(lang))
        .onChange(of: picked) { _, items in ingest(items) }
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.error, trigger: failTicks)
    }

    private var starRow: some View {
        HStack(spacing: CheinRadius.s - 2) {
            ForEach(1...5, id: \.self) { star in
                Button(action: {
                    starTaps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { stars = star }
                }) {
                    L17Icon(name: star <= stars ? "star.fill" : "star", style: .largeTitle,
                            color: star <= stars ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.25))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17TdSquishStyle())
                .accessibilityLabel(Text(L17Copy("评 \(star) 星", star == 1 ? "Rate 1 star" : "Rate \(star) stars").text(lang)))
                .accessibilityAddTraits(star == stars ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .disabled(busy)
    }

    private var photoGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: L17Metric.tight), count: 3), spacing: L17Metric.tight) {
            ForEach(Array(photos.enumerated()), id: \.element.id) { offset, photo in
                L17TdArt(symbol: "photo", style: .title2, picture: photo.url)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { if photo.url == nil { ProgressView() } }
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    .overlay(alignment: .topTrailing) {
                        if photo.url != nil {
                            Button(action: { remove(photo) }) {
                                L17Icon(name: "trash", style: .caption, color: CheinColor.textPrimary)
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                    .background(CheinColor.ground.opacity(0.6), in: Circle())
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(L17PressStyle())
                            .accessibilityLabel(Text(L17Copy("删除第\(offset + 1)张图片", "Delete photo \(offset + 1)").text(lang)))
                            .disabled(busy)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(photo.url == nil ? L17Copy("图片上传中", "Photo uploading").text(lang) : L17Copy("第\(offset + 1)张图片", "Photo \(offset + 1)").text(lang)))
                    .transition(.l17TdInsert)
            }
            if photos.count < L17ReviewRules.maximumPhotos {
                PhotosPicker(selection: $picked, maxSelectionCount: max(1, L17ReviewRules.maximumPhotos - photos.count), matching: .images) {
                    VStack(spacing: 4) {
                        L17Icon(name: "camera", style: .title3, color: CheinColor.textSecondary)
                        L17Text(L17Copy("添加图片", "Add a photo"), style: .caption, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .aspectRatio(1, contentMode: .fit)
                    .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(L17PressStyle())
                .disabled(busy || uploading)
            }
        }
        .padding(.vertical, L17Metric.tight)
    }

    private func close() {
        guard !busy else { return }
        if dirty { asksClose = true } else { dismiss() }
    }

    private func remove(_ photo: L17ReviewPhoto) {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { photos.removeAll { $0.id == photo.id } }
    }

    /// Each picked photo uploads in turn; a failed one leaves the grid and says so.
    private func ingest(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, !uploading else { picked = []; return }
        let batch: [PhotosPickerItem] = Array(items.prefix(max(0, L17ReviewRules.maximumPhotos - photos.count)))
        picked = []
        photoFailed = false
        let slots: [L17ReviewPhoto] = batch.map { _ in L17ReviewPhoto(url: nil) }
        photos += slots
        Task { @MainActor in
            for (item, slot) in zip(batch, slots) {
                let raw: Data? = try? await item.loadTransferable(type: Data.self)
                var result: L17ReviewPhotoResult = .failed
                if let raw { result = await data.l17UploadReviewPhoto(raw) }
                guard let index = photos.firstIndex(where: { $0.id == slot.id }) else { continue }
                if case .uploaded(let url) = result {
                    photos[index].url = url
                } else {
                    photos.remove(at: index)
                    photoFailed = true
                }
            }
        }
    }

    private func submit() {
        guard !busy else { return }
        guard ready else {
            line = missing
            lineIsError = false
            return
        }
        busy = true
        line = nil
        let body: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let urls: [String] = photos.compactMap(\.url)
        let score: Int = stars
        Task { @MainActor in
            let result: L17ReviewWriteResult = await data.l17PostReview(topicID: request.topicID, rating: score, text: body, photos: urls)
            busy = false
            switch result {
            case .posted:
                onPosted()
                dismiss()
            case .signIn:
                line = L17ReviewRules.line(result)
                lineIsError = true
                failTicks += 1
                onSignIn()
            case .unconfirmed:
                line = L17ReviewRules.line(result)
                lineIsError = false
                onUnconfirmed()
            case .refused, .already, .unavailable:
                line = L17ReviewRules.line(result)
                lineIsError = true
                failTicks += 1
            }
        }
    }
}

// MARK: - page hook

/// What `L17TopicDetail` attaches: the live 评价路线 sheet for its theme and account.
struct L17TopicReviewSheets: ViewModifier {
    @Binding var request: L17ReviewComposeRequest?
    let account: String?
    let onPosted: () -> Void
    let onUnconfirmed: () -> Void
    let onSignIn: () -> Void

    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .sheet(item: $request) { request in
                if let data = L17ReviewRules.provider {
                    L17ReviewComposeSheet(request: request, data: data, onPosted: onPosted, onUnconfirmed: onUnconfirmed, onSignIn: onSignIn)
                        .environment(\.cheinLang, lang)
                        .background(CheinPaper.ground.ignoresSafeArea())
                }
            }
            // Another account closes the sheet: its typed review is not sent as the new account.
            .onChange(of: account) { _, next in
                if let open = request, open.account != next { request = nil }
            }
    }
}
